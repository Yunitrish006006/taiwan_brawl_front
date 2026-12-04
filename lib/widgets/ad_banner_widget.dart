import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';

import '../config/app_configuration.dart';

/// Inline adaptive banner sized to the width available in its parent.
class AdBannerWidget extends StatefulWidget {
  const AdBannerWidget({super.key});

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _ad;
  AdSize? _loadedSize;
  int? _requestedWidth;
  Orientation? _requestedOrientation;
  int _generation = 0;

  void _scheduleLoad(int width, Orientation orientation) {
    if (width <= 0 ||
        (_requestedWidth == width && _requestedOrientation == orientation)) {
      return;
    }
    _requestedWidth = width;
    _requestedOrientation = orientation;
    final generation = ++_generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == _generation) _loadAd(width, generation);
    });
  }

  void _loadAd(int width, int generation) {
    final previous = _ad;
    setState(() {
      _ad = null;
      _loadedSize = null;
    });
    // Detach the previous platform view before disposing its ad.
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
    final configuration = Provider.of<AppConfiguration>(context, listen: false);
    final ad = BannerAd(
      adUnitId: defaultTargetPlatform == TargetPlatform.android
          ? configuration.androidBannerAdUnitId
          : configuration.iosBannerAdUnitId,
      size: AdSize.getInlineAdaptiveBannerAdSize(width, 120),
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) async {
          final banner = loadedAd as BannerAd;
          AdSize? size;
          try {
            size = await banner.getPlatformAdSize();
          } catch (error) {
            debugPrint('Unable to read banner size: $error');
          }
          if (!mounted ||
              generation != _generation ||
              !identical(_ad, banner)) {
            return;
          }
          if (size == null || size.width <= 0 || size.height <= 0) {
            setState(() => _ad = null);
            banner.dispose();
            return;
          }
          setState(() => _loadedSize = size);
        },
        onAdFailedToLoad: (failedAd, _) {
          if (mounted && identical(_ad, failedAd)) {
            setState(() {
              _ad = null;
              _loadedSize = null;
            });
          }
          failedAd.dispose();
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  @override
  void dispose() {
    _generation++;
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return const SizedBox.shrink();
    }
    final orientation = MediaQuery.orientationOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth.isFinite) {
          _scheduleLoad(constraints.maxWidth.floor(), orientation);
        }
        final ad = _ad;
        final size = _loadedSize;
        if (ad == null || size == null) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: size.width.toDouble(),
            height: size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        );
      },
    );
  }
}
