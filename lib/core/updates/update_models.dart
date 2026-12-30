/// Semantic version parsed from pubspec or GitHub release tags (e.g. `v1.2.3`).
class SemanticVersion implements Comparable<SemanticVersion> {
  const SemanticVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.preRelease,
  });

  final int major;
  final int minor;
  final int patch;
  final String? preRelease;

  static SemanticVersion? tryParse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final withoutBuild = cleaned.split('+').first;
    final dashIdx = withoutBuild.indexOf('-');
    final core = dashIdx == -1 ? withoutBuild : withoutBuild.substring(0, dashIdx);
    final pre = dashIdx == -1 ? null : withoutBuild.substring(dashIdx + 1);

    final parts = core.split('.');
    if (parts.isEmpty || parts.length > 3) return null;

    final major = int.tryParse(parts[0]);
    final minor = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    final patch = parts.length > 2 ? int.tryParse(parts[2]) : 0;
    if (major == null || minor == null || patch == null) return null;

    return SemanticVersion(
      major: major,
      minor: minor,
      patch: patch,
      preRelease: (pre != null && pre.isNotEmpty) ? pre : null,
    );
  }

  @override
  int compareTo(SemanticVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    // Stable release > pre-release with same core version.
    if (preRelease == null && other.preRelease == null) return 0;
    if (preRelease == null) return 1;
    if (other.preRelease == null) return -1;
    return preRelease!.compareTo(other.preRelease!);
  }

  bool operator >(SemanticVersion other) => compareTo(other) > 0;
  bool operator <(SemanticVersion other) => compareTo(other) < 0;

  @override
  String toString() =>
      preRelease == null ? '$major.$minor.$patch' : '$major.$minor.$patch-$preRelease';

  @override
  bool operator ==(Object other) =>
      other is SemanticVersion &&
      major == other.major &&
      minor == other.minor &&
      patch == other.patch &&
      preRelease == other.preRelease;

  @override
  int get hashCode => Object.hash(major, minor, patch, preRelease);
}

class GitHubReleaseAsset {
  const GitHubReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
    this.contentType,
  });

  factory GitHubReleaseAsset.fromJson(Map<String, dynamic> json) {
    return GitHubReleaseAsset(
      name: json['name'] as String? ?? '',
      downloadUrl: json['browser_download_url'] as String? ?? '',
      sizeBytes: (json['size'] as num?)?.toInt() ?? 0,
      contentType: json['content_type'] as String?,
    );
  }

  final String name;
  final String downloadUrl;
  final int sizeBytes;
  final String? contentType;
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.tagName,
    required this.version,
    required this.releaseName,
    required this.releaseNotes,
    required this.htmlUrl,
    required this.publishedAt,
    required this.apkAsset,
    this.sha256Asset,
  });

  final String tagName;
  final SemanticVersion version;
  final String releaseName;
  final String releaseNotes;
  final String htmlUrl;
  final DateTime? publishedAt;
  final GitHubReleaseAsset? apkAsset;
  final GitHubReleaseAsset? sha256Asset;

  String get formattedApkSize {
    final bytes = apkAsset?.sizeBytes ?? 0;
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class UpdaterCapabilities {
  const UpdaterCapabilities({
    required this.supported,
    required this.channel,
    required this.canRequestPackageInstalls,
    required this.supportedAbis,
  });

  const UpdaterCapabilities.unsupported({this.channel = 'store'})
      : supported = false,
        canRequestPackageInstalls = false,
        supportedAbis = const [];

  final bool supported;
  final String channel;
  final bool canRequestPackageInstalls;
  final List<String> supportedAbis;
}

enum UpdateStage {
  idle,
  checking,
  downloading,
  verifying,
  installing,
  needsPermission,
}

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;

  @override
  String toString() => message;
}
