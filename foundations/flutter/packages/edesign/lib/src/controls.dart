import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

// Glass list rows replace DefaultTextStyle. Keep the host's offline CJK family on Web.
const _labelStyle = kIsWeb
    ? TextStyle(fontFamilyFallback: ['CupertinoSystemText'])
    : null;

/// 按钮跟踪回调返回的 Future，调用方负责处理业务错误。纯图标也需提供可读名称。
class EButton extends StatefulWidget {
  const EButton({
    super.key,
    required this.label,
    this.icon,
    this.iconOnly = false,
    this.onPressed,
    this.isBusy = false,
  }) : assert(!iconOnly || icon != null),
       assert(label != '');

  final String label;
  final IconData? icon;
  final bool iconOnly;
  final FutureOr<void> Function()? onPressed;
  final bool isBusy;

  @override
  State<EButton> createState() => _EButtonState();
}

class _EButtonState extends State<EButton> {
  bool _running = false;

  void _press() {
    final action = widget.onPressed;
    if (_running || widget.isBusy || action == null) return;
    final result = action();
    if (result is Future<void> && mounted) {
      setState(() => _running = true);
      unawaited(
        result.whenComplete(() {
          if (mounted) setState(() => _running = false);
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = widget.isBusy || _running;
    final enabled = !busy && widget.onPressed != null;
    final glyph = busy
        ? const GlassProgressIndicator.circular()
        : Icon(widget.icon);
    if (widget.iconOnly) {
      return GlassIconButton(
        icon: glyph,
        semanticLabel: widget.label,
        onPressed: enabled ? _press : null,
      );
    }
    return GlassButton.custom(
      size: GlassButtonSize.large,
      label: widget.label,
      enabled: enabled,
      onTap: _press,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (busy || widget.icon != null) glyph,
          Flexible(child: Text(widget.label, style: _labelStyle)),
        ],
      ),
    );
  }
}

/// 表单文本框。外部控制器和焦点由调用方释放，密码仅支持单行。
class ETextField extends StatefulWidget {
  const ETextField({
    super.key,
    this.controller,
    this.placeholder,
    this.label,
    this.helperText,
    this.errorText,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints = const [],
    this.maxLength,
    this.maxLines = 1,
    this.obscureText = false,
    this.enabled = true,
    this.autovalidateMode = AutovalidateMode.disabled,
  }) : assert(maxLines > 0),
       assert(!obscureText || maxLines == 1);

  final TextEditingController? controller;
  final String? placeholder;
  final String? label;
  final String? helperText;
  final String? errorText;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String> autofillHints;
  final int? maxLength;
  final int maxLines;
  final bool obscureText;
  final bool enabled;
  final AutovalidateMode autovalidateMode;

  @override
  State<ETextField> createState() => _ETextFieldState();
}

class _ETextFieldState extends State<ETextField> {
  late TextEditingController _controller;
  late String _initial;
  late GlobalKey<FormFieldState<String>> _field;

  @override
  void initState() {
    super.initState();
    _bindController();
  }

  void _bindController() {
    _field = GlobalKey<FormFieldState<String>>();
    _controller = widget.controller ?? TextEditingController();
    _initial = _controller.text;
    _controller.addListener(_syncText);
  }

  void _syncText() {
    final field = _field.currentState;
    if (field != null && field.value != _controller.text) {
      field.didChange(_controller.text);
    }
  }

  @override
  void didUpdateWidget(ETextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _controller.removeListener(_syncText);
      if (oldWidget.controller == null) _controller.dispose();
      _bindController();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_syncText);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    key: _field,
    enabled: widget.enabled,
    initialValue: _initial,
    autovalidateMode: widget.autovalidateMode,
    validator: widget.validator,
    onReset: () {
      _controller.text = _initial;
      widget.onChanged?.call(_initial);
    },
    builder: (field) => GlassFormField(
      label: widget.label,
      helperText: widget.helperText,
      errorText: field.errorText ?? widget.errorText,
      child: GlassTextField(
        controller: _controller,
        placeholder: widget.placeholder,
        focusNode: widget.focusNode,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        enabled: widget.enabled,
        maxLines: widget.maxLines,
        maxLength: widget.maxLength,
        obscureText: widget.obscureText,
        autocorrect: !widget.obscureText,
        enableSuggestions: !widget.obscureText,
        autofillHints: widget.autofillHints,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
      ),
    ),
  );
}

/// 搜索栏清空时也通知调用方。传入的控制器由调用方释放。
class ESearchField extends StatelessWidget {
  const ESearchField({
    super.key,
    this.controller,
    this.placeholder = '搜索',
    this.onChanged,
    this.onSubmitted,
  });
  final TextEditingController? controller;
  final String placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => GlassSearchBar(
    controller: controller,
    placeholder: placeholder,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
  );
}

/// 受控开关。回调为空时禁用，独立使用时提供语义名称。
class ESwitch extends StatelessWidget {
  const ESwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => GlassSwitch(
    value: value,
    onChanged: onChanged,
    semanticLabel: semanticLabel,
  );
}

/// 按映射顺序显示分段，当前值必须是其中一个键。
class ESegmentedControl<T extends Object> extends StatelessWidget {
  const ESegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });
  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final keys = segments.keys.toList();
    assert(keys.contains(value));
    return GlassSegmentedControl(
      segments: [
        for (final label in segments.values) GlassSegment(label: label),
      ],
      selectedIndex: keys.indexOf(value),
      onSegmentSelected: (index) => onChanged(keys[index]),
    );
  }
}

/// 密集滚动的设置分组使用上游实色材质，避免逐行折射。
class ESettingsGroup extends StatelessWidget {
  const ESettingsGroup({super.key, this.title, required this.children});
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GlassGroupedSection(
    header: title == null ? null : Text(title!, style: _labelStyle),
    surfaceStyle: GlassSurfaceStyle.solid,
    children: children,
  );
}

/// 设置行禁用时，同时禁用尾部控件的指针、焦点与语义操作。
class ESettingsTile extends StatelessWidget {
  const ESettingsTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.enabled = true,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tile = GlassListTile(
      title: Text(title, style: _labelStyle),
      subtitle: subtitle == null ? null : Text(subtitle!, style: _labelStyle),
      leading: leading,
      trailing: trailing,
      onTap: enabled ? onTap : null,
    );
    if (enabled) return tile;
    return Semantics(
      enabled: false,
      child: ExcludeFocus(
        child: IgnorePointer(child: Opacity(opacity: 0.5, child: tile)),
      ),
    );
  }
}

/// 侧滑动作由调用方处理确认和数据更新。
class ESwipeAction {
  const ESwipeAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.destructive = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool destructive;
}

/// 侧滑仅展开尾部动作，避免一次滑动直接触发删除。
class ESwipeActions extends StatelessWidget {
  const ESwipeActions({super.key, required this.child, required this.actions});
  final Widget child;
  final List<ESwipeAction> actions;

  @override
  Widget build(BuildContext context) => GlassSwipeActions(
    allowsFullSwipe: false,
    trailingActions: [
      for (final action in actions)
        GlassSwipeAction(
          icon: Icon(action.icon),
          label: Text(action.label, style: _labelStyle),
          semanticLabel: action.label,
          onTap: action.onPressed,
          isDestructive: action.destructive,
        ),
    ],
    child: child,
  );
}
