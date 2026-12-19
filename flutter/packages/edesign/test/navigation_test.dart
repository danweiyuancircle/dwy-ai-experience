import 'package:dwy_design/dwy_design.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('each tab keeps its route and returns to its own root', (
    tester,
  ) async {
    await tester.pumpWidget(
      EApp(
        home: ETabScaffold(
          tabs: [
            ETab(
              label: '场景',
              icon: CupertinoIcons.house,
              builder: (context) => EScaffold(
                title: '首页',
                body: Center(
                  child: GestureDetector(
                    onTap: () => EApp.push<void>(
                      context,
                      (_) =>
                          const EScaffold(title: '详情', body: SizedBox.expand()),
                    ),
                    child: const Text('打开'),
                  ),
                ),
              ),
            ),
            ETab(
              label: '组件',
              icon: CupertinoIcons.square_grid_2x2,
              builder: (_) =>
                  const EScaffold(title: '目录', body: SizedBox.expand()),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('详情'), findsOneWidget);
    await tester.tap(find.text('组件').first);
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);
    await tester.tap(find.text('场景').first);
    await tester.pumpAndSettle();
    expect(find.text('详情'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('首页'), findsOneWidget);
  });
}
