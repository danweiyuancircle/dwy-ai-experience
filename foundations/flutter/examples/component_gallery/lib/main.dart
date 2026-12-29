import 'package:dwy_design/dwy_design.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'catalog.dart';
import 'tools.dart';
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

/// Shared navigation and appearance for scenes, UI examples and tool demos.
class EPlayground extends StatefulWidget {
  const EPlayground({super.key});
  @override
  State<EPlayground> createState() => _EPlaygroundState();
}

class _EPlaygroundState extends State<EPlayground> {
  Brightness? _brightness;
  @override
  Widget build(BuildContext context) => EApp(
    title: 'Flutter Playground',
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
          label: '工具',
          icon: CupertinoIcons.wrench,
          builder: (_) => const ETools(),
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
