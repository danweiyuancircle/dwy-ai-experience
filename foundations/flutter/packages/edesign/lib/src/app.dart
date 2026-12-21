// The upstream renderer reads the SDK Cupertino theme and localization delegates.
// ignore: deprecated_member_use
import 'package:foundations/flutter/cupertino.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Shared mobile host. Leave [brightness] null to follow system appearance.
class EApp extends StatelessWidget {
  const EApp({
    super.key,
    required this.home,
    this.brightness,
    this.locale,
    this.title = '',
    this.supportedLocales = const [Locale('zh'), Locale('en')],
  });
  final Widget home;
  final Brightness? brightness;
  final Locale? locale;
  final String title;
  final List<Locale> supportedLocales;

  /// Warm the renderer before runApp to avoid placeholder glass on first paint.
  static Future<void> initialize() async {
    WidgetsFlutterBinding.ensureInitialized();
    await LiquidGlassWidgets.initialize();
  }

  /// Open a page on the nearest stack, retaining the current tab.
  static Future<T?> push<T>(BuildContext context, WidgetBuilder builder) =>
      Navigator.of(context).push<T>(CupertinoPageRoute<T>(builder: builder));

  @override
  Widget build(BuildContext context) => CupertinoApp(
    title: title,
    debugShowCheckedModeBanner: false,
    home: home,
    locale: locale,
    supportedLocales: supportedLocales,
    // The SDK host and the renderer look up the same localization type.
    // ignore: deprecated_member_use
    localizationsDelegates: GlobalCupertinoLocalizations.delegates,
    theme: CupertinoThemeData(brightness: brightness),
    builder: (context, child) => LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      child: child!,
    ),
  );
}
