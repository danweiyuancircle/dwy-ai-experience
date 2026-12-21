/// Standalone demonstration entry point. Never exported by dwy_design.dart.
library;

import 'package:foundations/flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'dwy_design.dart';

part 'src/gallery/controls.dart';
part 'src/gallery/navigation.dart';
part 'src/gallery/overlays.dart';
part 'src/gallery/scopes.dart';

/// A live upstream demonstration, optionally linked to an existing DWY entry.
class EGlassExample {
  const EGlassExample(
    this.name,
    this.title,
    this.builder, {
    this.fullPage = false,
  });
  final String name, title;
  final WidgetBuilder builder;
  final bool fullPage;

  /// Same primary entries and order as the 1.31.0 widget catalog, excluding variants.
  static final groups = <String, List<EGlassExample>>{
    '容器与列表': _controlExamples.take(11).toList(),
    '交互控件': _controlExamples.skip(11).take(12).toList(),
    '输入与选择': _controlExamples.skip(23).toList(),
    '页面与导航': _navigationExamples,
    '浮层与菜单': _overlayExamples.take(12).toList(),
    '反馈与特效': _overlayExamples.skip(12).toList(),
    '主题与渲染': _scopeExamples,
  };

  /// Only advertise a DWY API when the production package offers that capability.
  String? get api => const {
    'GlassGroupedSection': 'ESettingsGroup',
    'GlassListTile': 'ESettingsTile',
    'GlassStepper': 'EStepper',
    'GlassSwipeActions': 'ESwipeActions',
    'GlassButton': 'EButton',
    'GlassIconButton': 'EBarAction',
    'GlassToggle.button': 'EChip',
    'GlassSwitch': 'ESwitch',
    'GlassSlider': 'ESlider',
    'GlassSegmentedControl': 'ESegmentedControl',
    'GlassBadge': 'EBadge',
    'GlassTextField': 'ETextField',
    'GlassPasswordField': 'ETextField',
    'GlassSearchBar': 'ESearchField',
    'GlassDatePicker': 'EDatePicker',
    'GlassScaffold': 'EScaffold',
    'GlassAppBar': 'EScaffold',
    'GlassTabBar': 'ETabScaffold',
    'GlassToolbar': 'EToolbar',
    'GlassModalSheet': 'ESheet',
    'GlassDialog': 'EDialog',
    'GlassMenu': 'EMenu',
    'GlassProgressIndicator': 'EProgressIndicator',
    'GlassToast': 'EToast',
  }[name];

  /// Build the demo inside a route, keeping navigation and theme outside each sample.
  Widget page(BuildContext context) => EScaffold(
    title: title,
    maxContentWidth: 680,
    body: fullPage
        ? Builder(builder: builder)
        : ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 18,
                  children: [
                    Text(name, style: ETheme.captionOf(context)),
                    Text(
                      api == null ? '上游演示 · 暂无独立 E 入口' : '对应封装 · $api',
                      style: TextStyle(color: ETheme.accentOf(context)),
                    ),
                    Builder(builder: builder),
                  ],
                ),
              ),
            ],
          ),
  );
}
