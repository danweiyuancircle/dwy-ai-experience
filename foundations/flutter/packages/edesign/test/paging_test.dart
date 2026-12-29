import 'package:dwy_design/dwy_design.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final title in [null, '列表']) {
    testWidgets('pull refreshes a short list below safe padding ($title)', (
      t,
    ) async {
      t.view.padding = const FakeViewPadding(top: 60);
      addTearDown(t.view.resetPadding);
      final calls = <int>[];
      await t.pumpWidget(
        EApp(
          home: EScaffold(
            title: title,
            body: EPagedList<int>(
              load: (page) async {
                calls.add(page);
                return (items: [calls.length], hasMore: false);
              },
              itemBuilder: (_, i) => Text('数据$i'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final top = t.getTopLeft(find.text('数据1')).dy;
      final padding = MediaQuery.paddingOf(
        t.element(find.byType(EPagedList<int>)),
      );
      expect(top, padding.top);
      await t.timedDrag(
        find.byType(EPagedList<int>),
        const Offset(0, 430),
        const Duration(milliseconds: 500),
      );
      await t.pumpAndSettle();
      expect(calls, [1, 1]);
      expect(t.getTopLeft(find.text('数据2')).dy, top);
    });
  }

  testWidgets('retry keeps prior rows and requests the failed page again', (
    t,
  ) async {
    final calls = <int>[];
    await t.pumpWidget(
      EApp(
        home: EPagedList<int>(
          load: (page) async {
            calls.add(page);
            if (calls.length == 2) throw const FormatException('page');
            return (items: [page], hasMore: page == 1);
          },
          itemBuilder: (_, i) => Text('第$i页'),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('加载更多'));
    await t.pumpAndSettle();
    expect(find.text('第1页'), findsOneWidget);
    await t.tap(find.text('重试'));
    await t.pumpAndSettle();
    expect(calls, [1, 2, 2]);
    expect(find.text('第2页'), findsOneWidget);
    expect(find.text('加载更多'), findsNothing);
  });
}
