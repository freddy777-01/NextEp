import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'backup_models.dart';

/// Encodes and decodes NextEp's custom `.nextep` binary container format.
///
/// Binary layout:
/// - Bytes 0..3 : Magic `"NXEP"` (`0x4E 0x58 0x45 0x50`)
/// - Byte  4    : Container format version (`0x01`)
/// - Byte  5    : Flags (`0x00` = gzipped JSON, `0x01` = PBKDF2 + AES-256-GCM encrypted gzipped JSON)
/// - Plaintext  : `[6..end]` = GZip(UTF-8 JSON)
/// - Encrypted  : `[6..21]` 16-byte salt | `[22..33]` 12-byte nonce | `[34..49]` 16-byte GCM MAC | `[50..end]` ciphertext
class NextEpBackupCodec {
  const NextEpBackupCodec({this.pbkdf2Iterations = 120000});

  static const List<int> magicBytes = [0x4E, 0x58, 0x45, 0x50]; // "NXEP"
  static const int currentFormatVersion = 1;
  static const int flagPlainGzip = 0x00;
  static const int flagEncryptedAesGcm = 0x01;
  static const int _headerLength = 6;
  static const int _saltLength = 16;
  static const int _nonceLength = 12;
  static const int _macLength = 16;

  final int pbkdf2Iterations;

  static final _cipher = AesGcm.with256bits();

  /// Inspects container magic bytes, format version, and encryption flag without decrypting.
  NextEpContainerHeader inspectHeader(Uint8List bytes) {
    if (bytes.length < _headerLength) {
      throw const BackupException(
        'File is too short to be a valid .nextep backup.',
      );
    }
    for (var i = 0; i < magicBytes.length; i++) {
      if (bytes[i] != magicBytes[i]) {
        throw const BackupException(
          'Unrecognized file format. Please select a valid .nextep backup file.',
        );
      }
    }
    final version = bytes[4];
    if (version < 1 || version > currentFormatVersion) {
      throw BackupException(
        'Unsupported .nextep container version ($version). Update NextEp to restore.',
      );
    }
    final flags = bytes[5];
    if (flags != flagPlainGzip && flags != flagEncryptedAesGcm) {
      throw BackupException('Unsupported .nextep container flags ($flags).');
    }
    return NextEpContainerHeader(
      formatVersion: version,
      isEncrypted: flags == flagEncryptedAesGcm,
    );
  }

  /// Packs [payload] into a `.nextep` binary container.
  /// If [passphrase] is non-empty, applies zero-knowledge PBKDF2-HMAC-SHA256 + AES-256-GCM encryption.
  Future<Uint8List> encode(
    NextEpBackupPayload payload, {
    String? passphrase,
  }) async {
    final jsonBytes = utf8.encode(jsonEncode(payload.toJson()));
    final compressed = Uint8List.fromList(gzip.encode(jsonBytes));
    final trimmedPass = passphrase?.trim() ?? '';

    if (trimmedPass.isEmpty) {
      final out = BytesBuilder(copy: false)
        ..add(magicBytes)
        ..addByte(currentFormatVersion)
        ..addByte(flagPlainGzip)
        ..add(compressed);
      return out.takeBytes();
    }

    final salt = _randomBytes(_saltLength);
    final nonce = _randomBytes(_nonceLength);
    final key = await _deriveKey(passphrase: trimmedPass, salt: salt);
    final secretBox = await _cipher.encrypt(
      compressed,
      secretKey: key,
      nonce: nonce,
    );

    final out = BytesBuilder(copy: false)
      ..add(magicBytes)
      ..addByte(currentFormatVersion)
      ..addByte(flagEncryptedAesGcm)
      ..add(salt)
      ..add(secretBox.nonce)
      ..add(secretBox.mac.bytes)
      ..add(secretBox.cipherText);
    return out.takeBytes();
  }

  /// Unpacks and validates a `.nextep` binary container into a [NextEpBackupPayload].
  Future<NextEpBackupPayload> decode(
    Uint8List bytes, {
    String? passphrase,
  }) async {
    final header = inspectHeader(bytes);
    late final List<int> compressed;

    if (!header.isEncrypted) {
      compressed = bytes.sublist(_headerLength);
    } else {
      final trimmedPass = passphrase?.trim() ?? '';
      if (trimmedPass.isEmpty) {
        throw const BackupException(
          'This .nextep backup is encrypted. Enter your passphrase to decrypt it.',
          isInvalidPassphrase: true,
        );
      }

      const minEncryptedLength =
          _headerLength + _saltLength + _nonceLength + _macLength + 1;
      if (bytes.length < minEncryptedLength) {
        throw const BackupException('Encrypted .nextep backup is truncated.');
      }

      var offset = _headerLength;
      final salt = bytes.sublist(offset, offset + _saltLength);
      offset += _saltLength;
      final nonce = bytes.sublist(offset, offset + _nonceLength);
      offset += _nonceLength;
      final macBytes = bytes.sublist(offset, offset + _macLength);
      offset += _macLength;
      final cipherText = bytes.sublist(offset);

      try {
        final key = await _deriveKey(passphrase: trimmedPass, salt: salt);
        compressed = await _cipher.decrypt(
          SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
          secretKey: key,
        );
      } on SecretBoxAuthenticationError {
        throw const BackupException(
          'Incorrect passphrase or corrupted .nextep backup file.',
          isInvalidPassphrase: true,
        );
      } catch (e) {
        throw BackupException('Could not decrypt backup: $e');
      }
    }

    try {
      final jsonString = utf8.decode(gzip.decode(compressed));
      final decoded = jsonDecode(jsonString);
      if (decoded is! Map) {
        throw const BackupException('Backup payload is malformed.');
      }
      return NextEpBackupPayload.fromJson(Map<String, dynamic>.from(decoded));
    } on BackupException {
      rethrow;
    } catch (e) {
      throw BackupException('Backup file appears corrupted: $e');
    }
  }

  Future<SecretKey> _deriveKey({
    required String passphrase,
    required List<int> salt,
  }) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: pbkdf2Iterations,
      bits: 256,
    );
    return pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );
  }

  static Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => rng.nextInt(256)),
    );
  }
}
