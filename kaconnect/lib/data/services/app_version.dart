/// App version metadata and SemVer comparison helpers for in-app updates.
///
/// Keep [currentVersion] and [currentBuild] aligned with `version:` in `pubspec.yaml`
/// whenever building a new Android release APK.
class AppVersionConfig {
  const AppVersionConfig._();

  static const String currentVersion = '1.0.9';
  static const int currentBuild = 10;

  /// Highlights shown automatically once after an instant OTA update restarts.
  /// Update these bullets before running `shorebird patch`.
  static const List<String> whatsNewHighlights = [
    'AI-Powered Online Sumbong Triage: uploaded incident photos are now analyzed automatically by NVIDIA Vision AI to assess urgency, refine routing, and dispatch instant SMS & email alerts to the right Barangay team.',
    'Smart #WalangPasok & Calamba Holiday Watch: real-time AI verification for Calamba/Laguna class suspensions plus automatic National & Laguna/Calamba holiday alerts.',
    'Faster Duty Alerts & Cleaner Notifications: upgraded emergency SMS and email alerts with urgency tags, field action guidance, and instant Shorebird over-the-air updates.',
  ];

  static String get displayLabel => 'v$currentVersion';

  /// Compares two semantic version strings (e.g. "1.0.10" vs "1.0.2").
  /// Returns positive if [a] > [b], negative if [a] < [b], or 0 if equal.
  static int compareSemVer(String a, String b) {
    final partsA = _parseSegments(a);
    final partsB = _parseSegments(b);
    final maxLen = partsA.length > partsB.length ? partsA.length : partsB.length;

    for (var i = 0; i < maxLen; i++) {
      final segA = i < partsA.length ? partsA[i] : 0;
      final segB = i < partsB.length ? partsB[i] : 0;
      if (segA != segB) {
        return segA.compareTo(segB);
      }
    }
    return 0;
  }

  static bool isUpdateAvailable({
    required String latestVersion,
    required int latestBuild,
    String currentVersion = AppVersionConfig.currentVersion,
    int currentBuild = AppVersionConfig.currentBuild,
  }) {
    final cmp = compareSemVer(latestVersion, currentVersion);
    if (cmp > 0) return true;
    if (cmp == 0 && latestBuild > currentBuild) return true;
    return false;
  }

  static bool isUpdateRequired({
    required String minSupportedVersion,
    String currentVersion = AppVersionConfig.currentVersion,
  }) {
    return compareSemVer(minSupportedVersion, currentVersion) > 0;
  }

  static List<int> _parseSegments(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    cleaned = cleaned.split('+').first.split('-').first;
    if (cleaned.isEmpty) return const [0, 0, 0];

    return cleaned
        .split('.')
        .map((segment) => int.tryParse(segment.trim()) ?? 0)
        .toList(growable: false);
  }
}
