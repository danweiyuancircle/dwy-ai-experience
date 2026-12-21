import 'package:dwy_design/dwy_design.dart';
import 'package:foundations/flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
