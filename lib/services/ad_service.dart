import 'dart:io';
import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../utils/constants.dart';

class AdService {
  static final AdService _instance = AdService._internal();
  factory AdService() => _instance;
  AdService._internal();

  BannerAd? _bannerAd;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;
  bool _isInitialized = false;
  bool _isPremium = false;
  int _actionCount = 0;

  bool get isBannerAdLoaded => _bannerAd != null;
  BannerAd? get bannerAd => _bannerAd;
  bool get isRewardedAdLoaded => _rewardedAd != null;

  Future<void> init() async {
    if (_isInitialized) return;
    // Request ATT on iOS before initializing ads
    if (Platform.isIOS) {
      await Future.delayed(const Duration(seconds: 1));
      await AppTrackingTransparency.requestTrackingAuthorization();
    }
    await MobileAds.instance.initialize();
    _isInitialized = true;
    if (!_isPremium) {
      await loadBannerAd();
      await loadInterstitialAd();
      await loadRewardedAd();
    }
  }

  void setPremium(bool value) {
    _isPremium = value;
    if (_isPremium) {
      _bannerAd?.dispose();
      _bannerAd = null;
      _interstitialAd?.dispose();
      _interstitialAd = null;
      _rewardedAd?.dispose();
      _rewardedAd = null;
    }
  }

  String get _bannerAdUnitId {
    if (kDebugMode) {
      return Platform.isAndroid
          ? AppConstants.testBannerAdUnitIdAndroid
          : AppConstants.testBannerAdUnitIdIOS;
    }
    return Platform.isAndroid
        ? AppConstants.bannerAdUnitIdAndroid
        : AppConstants.bannerAdUnitIdIOS;
  }

  String get _interstitialAdUnitId {
    if (kDebugMode) {
      return Platform.isAndroid
          ? AppConstants.testInterstitialAdUnitIdAndroid
          : AppConstants.testInterstitialAdUnitIdIOS;
    }
    return Platform.isAndroid
        ? AppConstants.interstitialAdUnitIdAndroid
        : AppConstants.interstitialAdUnitIdIOS;
  }

  String get _rewardedAdUnitId {
    if (kDebugMode) {
      return Platform.isAndroid
          ? AppConstants.testRewardedAdUnitIdAndroid
          : AppConstants.testRewardedAdUnitIdIOS;
    }
    return Platform.isAndroid
        ? AppConstants.rewardedAdUnitIdAndroid
        : AppConstants.rewardedAdUnitIdIOS;
  }

  Future<void> loadBannerAd() async {
    if (_isPremium) return;

    _bannerAd = BannerAd(
      adUnitId: _bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) => debugPrint('Banner ad loaded'),
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner ad failed: $error');
          ad.dispose();
          _bannerAd = null;
        },
      ),
    );
    await _bannerAd?.load();
  }

  Future<void> loadInterstitialAd() async {
    if (_isPremium) return;

    await InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          debugPrint('Interstitial ad loaded');
        },
        onAdFailedToLoad: (error) {
          debugPrint('Interstitial ad failed: $error');
          _interstitialAd = null;
        },
      ),
    );
  }

  Future<void> loadRewardedAd() async {
    if (_isPremium) return;

    await RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          debugPrint('Rewarded ad loaded');
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad failed: $error');
          _rewardedAd = null;
        },
      ),
    );
  }

  void incrementActionCount() {
    if (_isPremium) return;
    _actionCount++;
    if (_actionCount >= 5) {
      showInterstitialAd();
      _actionCount = 0;
    }
  }

  Future<void> showInterstitialAd() async {
    if (_isPremium || _interstitialAd == null) return;

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadInterstitialAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        loadInterstitialAd();
      },
    );
    await _interstitialAd!.show();
    _interstitialAd = null;
  }

  Future<bool> showRewardedAd({
    required void Function(AdWithoutView ad, RewardItem reward)
    onUserEarnedReward,
  }) async {
    if (_rewardedAd == null) {
      debugPrint('Rewarded ad not loaded yet');
      await loadRewardedAd();
      return false;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadRewardedAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Rewarded ad failed to show: $error');
        ad.dispose();
        loadRewardedAd();
      },
    );
    await _rewardedAd!.show(onUserEarnedReward: onUserEarnedReward);
    _rewardedAd = null;
    return true;
  }

  void dispose() {
    _bannerAd?.dispose();
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
  }
}
