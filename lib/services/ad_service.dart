import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Centralized AdMob service for CricBeat (Android & iOS).
///
/// AdMob App ID (configured in AndroidManifest.xml):
/// `ca-app-pub-3048767030984334~3213360697`
///
/// Replace the test Ad Unit IDs below with your real AdMob Ad Unit IDs
/// (`ca-app-pub-3048767030984334/...`) once you create Ad Units in AdMob.
class AdService {
  AdService._();

  static bool _initialized = false;
  static InterstitialAd? _interstitialAd;
  static DateTime? _lastInterstitialShownAt;

  /// Google's official test Banner Ad Unit IDs (safe during development & pre-release).
  /// Replace with your production Banner Ad Unit ID from AdMob -> Ad units.
  static const String _androidBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _iosBannerAdUnitId =
      'ca-app-pub-3940256099942544/2934735716';

  /// Google's official test Interstitial Ad Unit IDs.
  /// Replace with your production Interstitial Ad Unit ID from AdMob -> Ad units.
  static const String _androidInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _iosInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/4411468910';

  /// True only on Android and iOS (false on Web, macOS, Windows, Linux).
  static bool get isMobileSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static String get bannerAdUnitId {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _iosBannerAdUnitId;
    }
    return _androidBannerAdUnitId;
  }

  static String get interstitialAdUnitId {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _iosInterstitialAdUnitId;
    }
    return _androidInterstitialAdUnitId;
  }

  /// Initializes the Google Mobile Ads SDK safely on mobile platforms.
  static Future<void> initialize() async {
    if (!isMobileSupported || _initialized) return;
    try {
      await MobileAds.instance.initialize();
      _initialized = true;
      loadInterstitial();
    } catch (e) {
      debugPrint('AdMob initialization skipped: $e');
    }
  }

  /// Preloads an interstitial ad for natural transitions (e.g. after match save).
  static void loadInterstitial() {
    if (!isMobileSupported || !_initialized || _interstitialAd != null) return;
    try {
      InterstitialAd.load(
        adUnitId: interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
          },
          onAdFailedToLoad: (error) {
            debugPrint('InterstitialAd failed to load: ${error.message}');
            _interstitialAd = null;
          },
        ),
      );
    } catch (e) {
      debugPrint('InterstitialAd load error: $e');
    }
  }

  /// Shows an interstitial ad if loaded and outside the 3-minute cooldown.
  static void showInterstitialIfReady() {
    if (!isMobileSupported || _interstitialAd == null) return;
    final now = DateTime.now();
    if (_lastInterstitialShownAt != null &&
        now.difference(_lastInterstitialShownAt!) < const Duration(minutes: 3)) {
      return;
    }
    final ad = _interstitialAd;
    _interstitialAd = null;
    if (ad == null) return;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        loadInterstitial();
      },
    );
    _lastInterstitialShownAt = now;
    ad.show();
  }
}
