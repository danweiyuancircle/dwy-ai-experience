import 'package:dwy_design/dwy_design.dart';
import 'package:foundations/flutter/foundation.dart';
import 'package:foundations/flutter/services.dart';
import 'package:foundations/flutter/widgets.dart';

import 'catalog.dart';
import 'trips.dart';

Future<void> main() async {
  await EApp.initialize();
  if (kIsWeb) {
    // Register CJK on the actual Cupertino families before CanvasKit requests fallbacks.
    final font = rootBundle.load('assets/fonts/DroidSansFallback.ttf');
    for (final family in [
      'CupertinoSystemText',
      'CupertinoSystemDisplay',
      'Roboto',
    ]) {
      await (FontLoader(family)..addFont(font)).load();
    }
  }
  runApp(const EPlayground());
}

/// Interactive examples keep their data in memory; relaunch to reset.
class EPlayground extends StatefulWidget {
  const EPlayground({super.key});
  @override
  State<EPlayground> createState() => _EPlaygroundState();
}

class _EPlaygroundState extends State<EPlayground> {
  Brightness? _brightness;
  @override
  Widget build(BuildContext context) => EApp(
    title: 'Glass Playground',
    brightness: _brightness,
    locale: const Locale('zh'),
    home: ETabScaffold(
      tabs: [
        ETab(
          label: '场景',
          icon: CupertinoIcons.map,
          builder: (_) => const ETrips(),
        ),
        ETab(
          label: '组件',
          icon: CupertinoIcons.square_grid_2x2,
          builder: (_) => const ECatalog(),
        ),
        ETab(
          label: '外观',
          icon: CupertinoIcons.circle_lefthalf_fill,
          builder: (_) => EAppearance(
            value: _brightness,
            onChanged: (value) => setState(() => _brightness = value),
          ),
        ),
      ],
    ),
  );
}
