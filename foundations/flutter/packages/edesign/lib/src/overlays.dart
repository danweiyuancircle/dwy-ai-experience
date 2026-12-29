import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'controls.dart';

/// 在根导航栈确认操作，取消、关闭或系统返回均返回 false。
abstract final class EDialog {
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    String? message,
    String confirmLabel = '确认',
    String cancelLabel = '取消',
    bool destructive = false,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    return await GlassDialog.show<bool>(
          context: context,
          title: title,
          message: message,
          barrierDismissible: true,
          actions: [
            GlassDialogAction(
              label: cancelLabel,
              onPressed: () => navigator.pop(false),
            ),
            GlassDialogAction(
              label: confirmLabel,
              isPrimary: !destructive,
              isDestructive: destructive,
              onPressed: () => navigator.pop(true),
            ),
          ],
        ) ==
        true;
  }
}

/// 在当前导航栈展示短暂的非阻塞提示。
abstract final class EToast {
  static void show(BuildContext context, String message) {
    GlassToast.show(context, message: message, type: GlassToastType.neutral);
  }
}

/// 以图标展开按插入顺序排列的菜单，label 用于读屏。
class EMenu<T> extends StatelessWidget {
  const EMenu({
    super.key,
    required this.icon,
    required this.label,
    required this.items,
    required this.onSelected,
  });

  final IconData icon;
  final String label;
  final Map<T, String> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => GlassMenu(
    trigger: SizedBox.square(dimension: 44, child: Icon(icon)),
    semanticLabel: label,
    menuSemanticLabel: label,
    autoAdjustToScreen: true,
    items: [
      for (final item in items.entries)
        GlassMenuItem(title: item.value, onTap: () => onSelected(item.key)),
    ],
  );
}

/// 面板覆盖根导航栈及底栏。使用 builder 的 context 执行 Navigator.pop 返回结果。
abstract final class ESheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required WidgetBuilder builder,
  }) => _show<T>(context, title, builder);

  static Future<T?> _show<T>(
    BuildContext context,
    String title,
    WidgetBuilder builder, {
    T Function()? selection,
  }) => GlassModalSheet.show<T>(
    context: context,
    useRootNavigator: true,
    barrierLabel: '关闭',
    builder: (sheet) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.viewInsetsOf(sheet).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                EButton(
                  label: selection == null ? '关闭' : '取消',
                  onPressed: () => Navigator.pop(sheet),
                ),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, textAlign: TextAlign.center),
                  ),
                ),
                if (selection != null)
                  EButton(
                    label: '确认',
                    onPressed: () => Navigator.pop(sheet, selection()),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Builder(builder: builder),
          ],
        ),
      ),
    ),
  );
}

/// 选择少量互斥项。初始值必须在选项中，确认前不影响调用方的选择。
abstract final class EPicker {
  static Future<T?> show<T extends Object>(
    BuildContext context, {
    required String title,
    required Map<T, String> items,
    required T initialValue,
  }) {
    if (!items.containsKey(initialValue)) {
      throw ArgumentError.value(initialValue, 'initialValue', '初始值必须在选项中');
    }
    var value = initialValue;
    return ESheet._show<T>(
      context,
      title,
      (context) => StatefulBuilder(
        builder: (context, update) => Column(
          children: [
            for (final item in items.entries)
              GlassListTile(
                title: Text(item.value),
                semanticsChecked: value == item.key,
                trailing: value == item.key ? const Text('已选') : null,
                onTap: () => update(() => value = item.key),
              ),
          ],
        ),
      ),
      selection: () => value,
    );
  }
}

/// 返回选定日期的本地零点，取消返回 null。
abstract final class EDatePicker {
  static Future<DateTime?> show(
    BuildContext context, {
    required String title,
    required DateTime initialDate,
  }) {
    var date = DateTime(initialDate.year, initialDate.month, initialDate.day);
    return ESheet._show<DateTime>(
      context,
      title,
      (context) => GlassDatePicker.wheel(
        initialDateTime: date,
        onDateTimeChanged: (next) =>
            date = DateTime(next.year, next.month, next.day),
      ),
      selection: () => date,
    );
  }
}
