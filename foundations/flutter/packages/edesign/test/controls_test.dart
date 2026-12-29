import 'dart:async';

import 'package:dwy_design/dwy_design.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('button ignores repeated taps until action completes', (
    tester,
  ) async {
    final gate = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      EApp(
        home: Center(
          child: EButton(
            label: '保存',
            onPressed: () async {
              calls++;
              await gate.future;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('保存'));
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(calls, 1);
    gate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('保存'));
    expect(calls, 2);
  });

  testWidgets('form validates, limits input and resets external controller', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    final controller = TextEditingController(text: '初始');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      EApp(
        home: Center(
          child: Form(
            key: form,
            child: ETextField(
              controller: controller,
              maxLength: 3,
              validator: (text) => text!.isEmpty ? '必填' : null,
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), '');
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('必填'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '12345');
    expect(controller.text, '123');
    expect(form.currentState!.validate(), isTrue);
    form.currentState!.reset();
    await tester.pump();
    expect(controller.text, '初始');
    expect(find.text('必填'), findsNothing);
  });

  testWidgets('controller changes sync validation without echoing edits', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    final first = TextEditingController();
    final second = TextEditingController(text: '初始');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final edits = <String>[];
    Future<void> host(TextEditingController controller) => tester.pumpWidget(
      EApp(
        home: Form(
          key: form,
          child: ETextField(
            controller: controller,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (text) => text!.isEmpty ? '必填' : null,
            onChanged: edits.add,
          ),
        ),
      ),
    );
    await host(first);
    await tester.enterText(find.byType(EditableText), '输入');
    await tester.enterText(find.byType(EditableText), '');
    await tester.pumpAndSettle();
    expect(find.text('必填'), findsOneWidget);
    first.text = '更新';
    await tester.pumpAndSettle();
    expect(find.text('必填'), findsNothing);
    expect(edits, ['输入', '']);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(first.text, isEmpty);
    expect(find.text('必填'), findsNothing);
    await host(second);
    first.text = '旧值';
    await tester.pumpAndSettle();
    final field = tester.state<FormFieldState<String>>(
      find.byType(FormField<String>),
    );
    expect(field.value, '初始');
    expect(field.hasInteractedByUser, isFalse);
    second.clear();
    await tester.pumpAndSettle();
    expect(field.value, isEmpty);
    expect(find.text('必填'), findsOneWidget);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(second.text, '初始');
    expect(edits, ['输入', '', '', '初始']);
  });

  testWidgets('disabled settings tile blocks trailing switch', (tester) async {
    var enabled = false;
    await tester.pumpWidget(
      EApp(
        home: Center(
          child: ESettingsGroup(
            children: [
              ESettingsTile(
                title: '通知',
                enabled: false,
                trailing: ESwitch(
                  value: enabled,
                  onChanged: (v) => enabled = v,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(ESwitch)));
    await tester.pump();
    expect(enabled, isFalse);
  });

  testWidgets('segment selection returns its key', (tester) async {
    String? result;
    await tester.pumpWidget(
      EApp(
        home: Center(
          child: ESegmentedControl<String>(
            value: 'all',
            segments: const {'all': '全部', 'read': '已读'},
            onChanged: (value) => result = value,
          ),
        ),
      ),
    );
    final control = find.byType(ESegmentedControl<String>);
    await tester.tapAt(
      tester.getCenter(control) + Offset(tester.getSize(control).width / 4, 0),
    );
    await tester.pump();
    expect(result, 'read');
  });

  testWidgets('search clear sends an empty query', (tester) async {
    String? query;
    await tester.pumpWidget(
      EApp(
        home: Center(child: ESearchField(onChanged: (v) => query = v)),
      ),
    );
    await tester.enterText(find.byType(EditableText), '记录');
    await tester.pump(const Duration(milliseconds: 400));
    expect(query, '记录');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byIcon(CupertinoIcons.clear_circled_solid));
    await tester.pump();
    expect(query, '');
  });

  testWidgets('full swipe only reveals destructive actions', (tester) async {
    var count = 0;
    await tester.pumpWidget(
      EApp(
        home: Center(
          child: SizedBox(
            width: 320,
            child: ESwipeActions(
              actions: [
                ESwipeAction(
                  label: '删除',
                  icon: CupertinoIcons.trash,
                  destructive: true,
                  onPressed: () => count++,
                ),
              ],
              child: const ESettingsTile(title: '收件箱'),
            ),
          ),
        ),
      ),
    );
    final row = find.byType(ESwipeActions);
    await tester.dragFrom(
      tester.getRect(row).centerRight - const Offset(20, 0),
      const Offset(-270, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(count, 0);
    await tester.tapAt(tester.getRect(row).centerRight - const Offset(36, 0));
    await tester.pump();
    expect(count, 1);
  });
}
