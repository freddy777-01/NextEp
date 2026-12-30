import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/backup/backup_models.dart';
import 'package:nextep/core/backup/nextep_backup_codec.dart';
import 'package:nextep/core/database/tables/shows_table.dart';

void main() {
  // Use lower PBKDF2 iteration count in unit tests so tests stay fast while exercising real AES-256-GCM.
  const codec = NextEpBackupCodec(pbkdf2Iterations: 1000);

  final samplePayload = NextEpBackupPayload(
    schemaVersion: kBackupSchemaVersion,
    exportedAt: DateTime.utc(2026, 12, 30, 22, 0),
    appVersion: '1.0.0',
    shows: [
      BackupShowRecord(
        source: MediaSource.tmdb,
        externalId: '569094',
        mediaType: MediaType.movie,
        title: 'Spider-Man: Across the Spider-Verse',
        isFavorite: true,
        genreIds: '16,28,12',
        status: ShowStatus.completed,
        releaseDate: DateTime.utc(2023, 6, 2),
      ),
    ],
    episodes: [
      BackupEpisodeRecord(
        source: MediaSource.tmdb,
        showExternalId: '1396',
        seasonNumber: 1,
        episodeNumber: 1,
        title: 'Pilot',
        watched: true,
        watchedAt: DateTime.utc(2026, 12, 29, 18),
      ),
    ],
    preferences: const {
      'themeMode': 'dark',
      'favoriteGenres': ['scifi', 'action'],
    },
  );

  group('NextEpBackupCodec', () {
    test('round-trips plaintext .nextep container with NXEP header', () async {
      final bytes = await codec.encode(samplePayload);
      expect(bytes.sublist(0, 4), NextEpBackupCodec.magicBytes);

      final header = codec.inspectHeader(bytes);
      expect(header.formatVersion, 1);
      expect(header.isEncrypted, isFalse);

      final decoded = await codec.decode(bytes);
      expect(decoded.shows.single.title, 'Spider-Man: Across the Spider-Verse');
      expect(decoded.shows.single.isFavorite, isTrue);
      expect(decoded.episodes.single.watched, isTrue);
      expect(decoded.preferences['themeMode'], 'dark');
    });

    test('round-trips AES-256-GCM encrypted .nextep and rejects wrong passphrase',
        () async {
      final bytes = await codec.encode(
        samplePayload,
        passphrase: 'my-secret-passphrase',
      );

      final header = codec.inspectHeader(bytes);
      expect(header.isEncrypted, isTrue);

      // Missing passphrase throws isInvalidPassphrase
      await expectLater(
        () => codec.decode(bytes),
        throwsA(
          isA<BackupException>().having(
            (e) => e.isInvalidPassphrase,
            'isInvalidPassphrase',
            isTrue,
          ),
        ),
      );

      // Wrong passphrase fails GCM authentication cleanly
      await expectLater(
        () => codec.decode(bytes, passphrase: 'wrong-passphrase'),
        throwsA(
          isA<BackupException>().having(
            (e) => e.isInvalidPassphrase,
            'isInvalidPassphrase',
            isTrue,
          ),
        ),
      );

      // Correct passphrase decrypts losslessly
      final decoded = await codec.decode(
        bytes,
        passphrase: 'my-secret-passphrase',
      );
      expect(decoded.shows.single.externalId, '569094');
      expect(decoded.episodes.single.title, 'Pilot');
    });

    test('rejects invalid non-.nextep files', () {
      expect(
        () => codec.inspectHeader(Uint8List.fromList([1, 2, 3, 4, 5, 6])),
        throwsA(isA<BackupException>()),
      );
    });
  });
}
