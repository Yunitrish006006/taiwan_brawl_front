import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:provider/provider.dart';
import 'package:taiwan_brawl/config/app_configuration.dart';
import 'package:taiwan_brawl/widgets/ad_banner_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('requests the available width and reloads after resizing', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    instanceManager = AdInstanceManager('plugins.flutter.io/google_mobile_ads');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(instanceManager.channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(instanceManager.channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    Widget app(double width) => Provider<AppConfiguration>.value(
      value: AppConfiguration.environment,
      child: MaterialApp(
        home: Center(
          child: SizedBox(width: width, child: const AdBannerWidget()),
        ),
      ),
    );

    await tester.pumpWidget(app(360));
    await tester.pump();
    var loads = calls.where((call) => call.method == 'loadBannerAd').toList();
    expect(loads, hasLength(1));
    expect((loads.single.arguments['size'] as AdSize).width, 360);

    await tester.pumpWidget(app(420));
    await tester.pump();
    await tester.pump();
    loads = calls.where((call) => call.method == 'loadBannerAd').toList();
    expect(loads, hasLength(2));
    expect((loads.last.arguments['size'] as AdSize).width, 420);
    expect(calls.where((call) => call.method == 'disposeAd'), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(calls.where((call) => call.method == 'disposeAd'), hasLength(2));
  });
}
