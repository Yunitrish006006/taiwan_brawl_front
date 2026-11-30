import 'package:flutter/material.dart';
import 'package:user_ui_settings/user_ui_settings.dart';

/// Loads the game's entry point when the player opens its route.
class DeferredGameModulePage extends StatefulWidget {
  const DeferredGameModulePage({
    super.key,
    required this.loadLibrary,
    required this.builder,
    this.onDemand = false,
  });

  final Future<void> Function() loadLibrary;
  final WidgetBuilder builder;
  final bool onDemand;

  @override
  State<DeferredGameModulePage> createState() => _DeferredGameModulePageState();
}

class _DeferredGameModulePageState extends State<DeferredGameModulePage> {
  late Future<void> _loading = Future.sync(widget.loadLibrary);

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        return widget.builder(context);
      }
      if (!widget.onDemand) {
        return Scaffold(
          body: Center(
            child: snapshot.hasError
                ? const Text('Failed to load page')
                : const CircularProgressIndicator(),
          ),
        );
      }
      final settings = GameUiSettingsScope.maybeOf(context);
      String t(String key) => settings?.text(key) ?? key;
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: snapshot.hasError
                  ? [
                      Text(
                        t(
                          'Could not open the game. Check your connection and try again.',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => setState(() {
                          _loading = Future.sync(widget.loadLibrary);
                        }),
                        child: Text(t('Try again')),
                      ),
                    ]
                  : [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(t('Loading game…')),
                    ],
            ),
          ),
        ),
      );
    },
  );
}
