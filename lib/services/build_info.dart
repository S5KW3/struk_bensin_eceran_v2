import 'package:package_info_plus/package_info_plus.dart';

/// Informasi build yang ditampilkan di footer layar Pengaturan.
class BuildInfo {
  const BuildInfo({
    required this.version,
    required this.buildNumber,
    required this.commit,
    required this.date,
  });

  final String version;
  final String buildNumber;
  final String commit;
  final String date;

  static const BuildInfo fallback = BuildInfo(
    version: 'unknown',
    buildNumber: '-',
    commit: '',
    date: '',
  );

  static Future<BuildInfo> load() async {
    final packageInfo = await PackageInfo.fromPlatform();
    return BuildInfo(
      version: packageInfo.version,
      buildNumber: packageInfo.buildNumber,
      commit: const String.fromEnvironment('BUILD_COMMIT'),
      date: const String.fromEnvironment('BUILD_DATE'),
    );
  }

  String get label {
    final trimmedCommit = commit.trim();
    final sha = trimmedCommit.isEmpty
        ? 'dev'
        : trimmedCommit.length <= 7
            ? trimmedCommit
            : trimmedCommit.substring(0, 7);
    final trimmedDate = date.trim();
    final safeDate = trimmedDate.isEmpty ? 'local' : trimmedDate;
    return 'v$version ($buildNumber) · $sha · $safeDate';
  }
}
