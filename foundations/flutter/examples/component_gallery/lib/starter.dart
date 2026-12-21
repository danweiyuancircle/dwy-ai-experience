import 'package:dwy_design/dwy_design.dart';
import 'package:foundations/flutter/widgets.dart';

Future<void> main() async {
  await EApp.initialize();
  runApp(const EStarterApp());
}

/// Minimal mobile assembly. Only assembly knows about both features.
class EStarterApp extends StatefulWidget {
  const EStarterApp({super.key});
  @override
  State<EStarterApp> createState() => _EStarterAppState();
}

class _EStarterAppState extends State<EStarterApp> {
  bool _showHints = true;
  @override
  Widget build(BuildContext context) => EApp(
    title: '我的应用',
    home: ETabScaffold(
      tabs: [
        ETab(
          label: '首页',
          icon: CupertinoIcons.house,
          builder: (_) => _EHome(showHints: _showHints),
        ),
        ETab(
          label: '设置',
          icon: CupertinoIcons.gear,
          builder: (_) => _ESettings(
            showHints: _showHints,
            onChanged: (value) => setState(() => _showHints = value),
          ),
        ),
      ],
    ),
  );
}

class _EHome extends StatelessWidget {
  const _EHome({required this.showHints});
  final bool showHints;
  @override
  Widget build(BuildContext context) => EScaffold(
    title: '首页',
    maxContentWidth: 680,
    body: ListView(
      children: [
        ESettingsGroup(
          children: [
            ESettingsTile(
              title: '欢迎使用',
              subtitle: showHints ? '点按查看详情' : null,
              trailing: const Icon(CupertinoIcons.chevron_right),
              onTap: () => EApp.push<void>(
                context,
                (_) => const EScaffold(
                  title: '详情',
                  body: SafeArea(child: Center(child: Text('在设置中可以切换首页提示。'))),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ESettings extends StatelessWidget {
  const _ESettings({required this.showHints, required this.onChanged});
  final bool showHints;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => EScaffold(
    title: '设置',
    maxContentWidth: 680,
    body: ListView(
      children: [
        ESettingsGroup(
          children: [
            ESettingsTile(
              title: '显示首页提示',
              trailing: ESwitch(
                value: showHints,
                semanticLabel: '显示首页提示',
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
