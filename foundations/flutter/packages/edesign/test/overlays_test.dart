import 'package:dwy_design/dwy_design.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<BuildContext> host(WidgetTester tester) async {
    const body = SizedBox(key: ValueKey('body'));
    await tester.pumpWidget(const EApp(locale: Locale('zh'), home: body));
    return tester.element(find.byWidget(body));
  }

  testWidgets('menu returns a stable key and toast expires', (tester) async {
    int? selected;
    await tester.pumpWidget(
      EApp(
        home: Center(
          child: EMenu<int>(
            icon: CupertinoIcons.ellipsis,
            label: '更多',
            items: const {1: '复制', 2: '转发'},
            onSelected: (value) => selected = value,
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.text('转发'));
    await tester.pumpAndSettle();
    expect(selected, 2);
    EToast.show(tester.element(find.byType(EMenu<int>)), '提示');
    await tester.pumpAndSettle();
    expect(find.text('提示'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('提示'), findsNothing);
  });

  testWidgets('long sheets can scroll to an explicit result', (tester) async {
    final context = await host(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    addTearDown(tester.view.resetViewInsets);
    final result = ESheet.show<int>(
      context,
      title: '详情',
      builder: (sheet) => Column(
        children: [
          const SizedBox(height: 900),
          EButton(label: '完成', onPressed: () => Navigator.pop(sheet, 7)),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('完成'));
    await tester.pumpAndSettle();
    final view = tester.view;
    final keyboardTop =
        (view.physicalSize.height - view.viewInsets.bottom) /
        view.devicePixelRatio;
    expect(tester.getBottomLeft(find.text('完成')).dy, lessThan(keyboardTop));
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(await result, 7);
  });

  testWidgets('confirmation accepts only the explicit confirm action', (
    tester,
  ) async {
    final context = await host(tester);
    for (final label in ['取消', '删除']) {
      final result = EDialog.confirm(
        context,
        title: '删除记录？',
        confirmLabel: '删除',
        destructive: true,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(await result, label == '删除');
    }
  });

  testWidgets('a picker blocks tab switching until dismissed', (tester) async {
    await tester.pumpWidget(
      EApp(
        home: ETabScaffold(
          tabs: [
            ETab(
              label: '场景',
              icon: CupertinoIcons.house,
              builder: (_) => const Text('首页'),
            ),
            ETab(
              label: '设置',
              icon: CupertinoIcons.gear,
              builder: (_) => const Text('设置页'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final target = tester.getCenter(find.text('设置').first);
    final result = EPicker.show(
      tester.element(find.text('首页')),
      title: '间隔',
      items: {1: '一天', 7: '一周'},
      initialValue: 1,
    );
    await tester.pumpAndSettle();
    await tester.tapAt(target);
    await tester.pumpAndSettle();
    expect(find.text('首页'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await result, isNull);
    await tester.tapAt(target);
    await tester.pumpAndSettle();
    expect(find.text('设置页'), findsOneWidget);
  });

  testWidgets('picker applies selection only on confirmation', (tester) async {
    final context = await host(tester);
    for (final label in ['取消', '确认']) {
      final result = EPicker.show(
        context,
        title: '间隔',
        items: {1: '一天', 7: '一周'},
        initialValue: 1,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('一周'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(await result, label == '确认' ? 7 : null);
    }
  });

  testWidgets('date picker returns a calendar day without time', (
    tester,
  ) async {
    final context = await host(tester);
    final result = EDatePicker.show(
      context,
      title: '日期',
      initialDate: DateTime(2026, 12, 19, 10),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(await result, DateTime(2026, 12, 19));
  });
}
