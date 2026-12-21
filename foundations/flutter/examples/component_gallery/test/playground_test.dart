import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:glass_playground/main.dart';
import 'package:dwy_design/dwy_design.dart';

void main() {
  testWidgets('phone layout opens all examples and switches appearance', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const EPlayground());
    await t.pumpAndSettle();
    await t.tap(find.text('组件').first);
    await t.pumpAndSettle();
    await t.tap(find.text('组合示例').first);
    await t.pumpAndSettle();
    for (final title in ['按钮与反馈', '选择与进度', '输入与日期', '分页列表', '图片与标记']) {
      await t.ensureVisible(find.text(title));
      await t.pumpAndSettle();
      await t.tap(find.text(title));
      // 图片解码时加载指示器会持续调度帧，等待路由转场即可。
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(find.text(title), findsOneWidget);
      expect(find.text('组件目录'), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('组件目录'), findsOneWidget);
    }
    await t.tap(find.text('外观').first);
    await t.pumpAndSettle();
    await t.tap(find.text('深色').first);
    await t.pumpAndSettle();
    expect(find.text('深色'), findsAtLeastNWidgets(2));
  });
  testWidgets('catalog finds a renderer and a wrapped component by name', (
    t,
  ) async {
    await t.pumpWidget(const EPlayground());
    await t.pumpAndSettle();
    await t.tap(find.text('组件').first);
    await t.pumpAndSettle();
    expect(find.textContaining('85 项'), findsWidgets);
    await t.enterText(find.byType(ESearchField), 'glassmultidatepicker');
    await t.pumpAndSettle();
    await t.tap(find.text('多选日期'));
    await t.pumpAndSettle();
    expect(find.text('已选 0 天'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.enterText(find.byType(ESearchField), 'ESwitch');
    await t.pumpAndSettle();
    expect(find.textContaining('GlassSwitch'), findsWidgets);
  });
  testWidgets('edit a destination then find it from the retained scene tab', (
    t,
  ) async {
    await t.pumpWidget(const EPlayground());
    await t.pumpAndSettle();
    await t.tap(find.text('京都'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(ETextField).first, '宇治');
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    expect(find.text('宇治'), findsOneWidget);
    await t.tap(find.text('组件').first);
    await t.pumpAndSettle();
    expect(find.text('组件目录'), findsOneWidget);
    await t.tap(find.text('场景').first);
    await t.pumpAndSettle();
    expect(find.text('宇治'), findsOneWidget);
  });
}
