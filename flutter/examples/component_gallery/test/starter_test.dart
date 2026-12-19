import 'package:dwy_design/dwy_design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_playground/starter.dart';

void main() {
  testWidgets('starter updates home and returns from the detail route', (
    tester,
  ) async {
    await tester.pumpWidget(const EStarterApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ESwitch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('首页').first);
    await tester.pumpAndSettle();
    expect(find.text('点按查看详情'), findsNothing);
    await tester.tap(find.text('欢迎使用'));
    await tester.pumpAndSettle();
    expect(find.text('详情'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('欢迎使用'), findsOneWidget);
  });
}
