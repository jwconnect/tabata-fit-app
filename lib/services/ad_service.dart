import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// 광고 서비스 - 배너 광고 관리
class AdService {
  static final AdService _instance = AdService._internal();
  factory AdService() => _instance;
  AdService._internal();

  Future<void>? _initFuture;

  // 실제 광고 ID
  static String get bannerAdUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-4329174073402479/8003276075'; // Android 배너
    } else if (Platform.isIOS) {
      return 'ca-app-pub-4329174073402479/3780125887'; // iOS 배너
    }
    throw UnsupportedError('Unsupported platform');
  }

  // 큰 배너용 (MEDIUM_RECTANGLE 300x250)
  static String get largeBannerAdUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-4329174073402479/8003276075'; // Android 배너
    } else if (Platform.isIOS) {
      return 'ca-app-pub-4329174073402479/3780125887'; // iOS 배너
    }
    throw UnsupportedError('Unsupported platform');
  }

  /// 여러 위젯이 동시에 불러도 실제 초기화는 한 번만 하고,
  /// 호출자는 모두 같은 Future 를 기다린다. 초기화가 끝나기 전에
  /// BannerAd.load() 를 부르면 "Ad for adId already exists" 로 실패한다.
  Future<void> init() => _initFuture ??= _initOnce();

  Future<void> _initOnce() async {
    await MobileAds.instance.initialize();
    debugPrint('AdMob 초기화 완료');
  }

  /// 작은 배너 광고 생성 (320x50)
  BannerAd createSmallBanner({
    required void Function(Ad) onAdLoaded,
    required void Function(Ad, LoadAdError) onAdFailedToLoad,
  }) {
    return BannerAd(
      adUnitId: bannerAdUnitId,
      size: AdSize.banner, // 320x50
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: onAdLoaded,
        onAdFailedToLoad: onAdFailedToLoad,
        onAdOpened: (ad) => debugPrint('배너 광고 열림'),
        onAdClosed: (ad) => debugPrint('배너 광고 닫힘'),
      ),
    );
  }

  /// 큰 배너 광고 생성 (300x250)
  BannerAd createLargeBanner({
    required void Function(Ad) onAdLoaded,
    required void Function(Ad, LoadAdError) onAdFailedToLoad,
  }) {
    return BannerAd(
      adUnitId: largeBannerAdUnitId,
      size: AdSize.mediumRectangle, // 300x250
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: onAdLoaded,
        onAdFailedToLoad: onAdFailedToLoad,
        onAdOpened: (ad) => debugPrint('큰 배너 광고 열림'),
        onAdClosed: (ad) => debugPrint('큰 배너 광고 닫힘'),
      ),
    );
  }

  /// 적응형 배너 (화면 너비에 맞춤)
  Future<BannerAd> createAdaptiveBanner({
    required double width,
    required void Function(Ad) onAdLoaded,
    required void Function(Ad, LoadAdError) onAdFailedToLoad,
  }) async {
    // google_mobile_ads 9 에서 getCurrentOrientationAnchoredAdaptiveBannerAdSize
    // 가 deprecated 됐다. 시그니처는 같고, 새 쪽은 방향에 따라 높이가 바뀌지 않는다.
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(
      width.truncate(),
    );

    return BannerAd(
      adUnitId: bannerAdUnitId,
      size: size ?? AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: onAdLoaded,
        onAdFailedToLoad: onAdFailedToLoad,
      ),
    );
  }
}
