// SDK route and tab primitives match the renderer's navigation context.
// ignore: deprecated_member_use
import 'package:foundations/flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// A labeled icon action with the upstream glass hit target and semantics.
class EBarAction extends StatelessWidget {
  const EBarAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => GlassIconButton(
    icon: Icon(icon),
    semanticLabel: label,
    onPressed: onPressed,
  );
}

/// Keep action ordering under caller control while inheriting glass toolbar styling.
class EToolbar extends StatelessWidget {
  const EToolbar({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) =>
      GlassToolbar(height: 60, children: children);
}

/// A page with glass chrome. ListView reads the safe padding automatically.
/// Use SafeArea for manually positioned content.
class EScaffold extends StatelessWidget {
  const EScaffold({
    super.key,
    required this.body,
    this.title,
    this.leading,
    this.actions = const [],
    this.background,
    this.toolbar,
    this.maxContentWidth = double.infinity,
  });
  final Widget body;
  final String? title;
  final Widget? leading;
  final List<Widget> actions;
  final Widget? background;
  final EToolbar? toolbar;

  /// Limits readable forms and lists without narrowing the page background.
  final double maxContentWidth;
  @override
  Widget build(BuildContext context) {
    final back = Navigator.canPop(context);
    final bar = title != null || leading != null || actions.isNotEmpty || back
        ? GlassAppBar(
            title: title == null
                ? null
                : Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis),
            leading:
                leading ??
                (back
                    ? EBarAction(
                        icon: CupertinoIcons.back,
                        label: CupertinoLocalizations.of(context)
                            .backButtonLabel,
                        onPressed: () => Navigator.maybePop(context),
                      )
                    : null),
            actions: actions,
          )
        : null;
    final data = MediaQuery.of(context);
    return GlassScaffold(
      appBar: bar,
      background: background,
      bottomBar: toolbar,
      backgroundColor: background == null
          ? CupertinoDynamicColor.resolve(
              CupertinoColors.systemGroupedBackground,
              context,
            )
          : null,
      statusBarStyle: GlassStatusBarStyle.auto,
      body: MediaQuery(
        data: data.copyWith(
          padding: data.padding.copyWith(
            top: data.padding.top + (bar?.preferredSize.height ?? 0),
            bottom: data.padding.bottom + (toolbar == null ? 0 : 60),
          ),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxContentWidth),
            child: body,
          ),
        ),
      ),
    );
  }
}

/// Tab labels and order must stay stable for the lifetime of an ETabScaffold.
class ETab {
  const ETab({required this.label, required this.icon, required this.builder});
  final String label;
  final IconData icon;
  final WidgetBuilder builder;
}

/// A tab item for callers that own the selected index and page state.
class ETabBarItem {
  const ETabBarItem({required this.label, required this.icon});
  final String label;
  final IconData icon;
}

/// A controlled bottom glass tab bar backed by [GlassTabBar].
class ETabBar extends StatelessWidget implements PreferredSizeWidget {
  const ETabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
  }) : assert(tabs.length >= 2),
       assert(selectedIndex >= 0 && selectedIndex < tabs.length);

  final List<ETabBarItem> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;

  List<GlassTab> get _glassTabs => [
    for (final tab in tabs) GlassTab(icon: Icon(tab.icon), label: tab.label),
  ];

  @override
  Size get preferredSize => GlassTabBar.bottom(
    tabs: _glassTabs,
    selectedIndex: selectedIndex,
    onTabSelected: onTabSelected,
  ).preferredSize;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return GlassTabBar.bottom(
      horizontalPadding: ((width - 520) / 2).clamp(21.0, double.infinity),
      selectedIndex: selectedIndex,
      onTabSelected: onTabSelected,
      tabs: _glassTabs,
    );
  }
}

/// A persistent navigator per tab. Select the active tab again to pop to its root.
class ETabScaffold extends StatefulWidget {
  const ETabScaffold({super.key, required this.tabs})
    : assert(tabs.length >= 2);
  final List<ETab> tabs;
  @override
  State<ETabScaffold> createState() => _ETabScaffoldState();
}

class _ETabScaffoldState extends State<ETabScaffold> {
  int _index = 0;
  late final _keys = List.generate(
    widget.tabs.length,
    (_) => GlobalKey<NavigatorState>(),
  );
  @override
  Widget build(BuildContext context) {
    final data = MediaQuery.of(context);
    final bar = data.viewInsets.bottom > 0
        ? null
        : GlassTabBar.bottom(
            horizontalPadding: ((data.size.width - 520) / 2).clamp(
              21.0,
              double.infinity,
            ),
            tabs: [
              for (final tab in widget.tabs)
                GlassTab(icon: Icon(tab.icon), label: tab.label),
            ],
            selectedIndex: _index,
            onTabSelected: (i) {
              if (i == _index) {
                _keys[i].currentState?.popUntil((r) => r.isFirst);
                return;
              }
              FocusManager.instance.primaryFocus?.unfocus();
              setState(() => _index = i);
            },
          );
    return GlassScaffold(
      bottomBar: bar,
      resizeToAvoidBottomInset: false,
      body: MediaQuery(
        data: data.copyWith(
          padding: data.padding.copyWith(
            bottom: data.padding.bottom + (bar?.preferredSize.height ?? 0),
          ),
        ),
        child: IndexedStack(
          index: _index,
          children: [
            for (int i = 0; i < widget.tabs.length; i++)
              TickerMode(
                enabled: i == _index,
                child: CupertinoTabView(
                  navigatorKey: _keys[i],
                  builder: widget.tabs[i].builder,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
