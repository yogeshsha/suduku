import 'package:url_launcher/url_launcher.dart';

/// Play Store package id configured in `android/app/build.gradle.kts`.
const String cubbyStorePackageId = 'com.yogesh.suduko';

final Uri cubbyPlayStoreUri = Uri.parse(
  'market://details?id=$cubbyStorePackageId',
);
final Uri cubbyPlayStoreWebUri = Uri.parse(
  'https://play.google.com/store/apps/details?id=$cubbyStorePackageId',
);

/// Opens the Play Store listing for Cubby. Tries the native Play Store app
/// (`market://`) first and falls back to the web listing when no store app is
/// available (for example on an emulator without Play Store).
Future<bool> openPlayStoreRating() async {
  for (final uri in [cubbyPlayStoreUri, cubbyPlayStoreWebUri]) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {
      // Try the next fallback URI.
    }
  }
  return false;
}
