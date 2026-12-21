import 'package:foundations/flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Controlled slider. Keep [value] in range and pass null to disable changes.
class ESlider extends StatelessWidget {
  const ESlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
  });
  final double value, min, max;
  final ValueChanged<double>? onChanged;
  final int? divisions;
  final String? label;

  @override
  Widget build(BuildContext context) => GlassSlider(
    value: value,
    min: min,
    max: max,
    divisions: divisions,
    label: label,
    onChanged: onChanged,
  );
}

/// Controlled numeric stepper. Use a positive step and null callback to disable.
class EStepper extends StatelessWidget {
  const EStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 100,
    this.step = 1,
  });
  final double value, min, max, step;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) => GlassStepper(
    value: value,
    min: min,
    max: max,
    step: step,
    onChanged: onChanged,
  );
}

/// Filter tag. The owner updates [selected] after a tap.
class EChip extends StatelessWidget {
  const EChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GlassToggle.button(
    label: label,
    value: selected,
    onChanged: onTap == null ? null : (_) => onTap!(),
  );
}

/// Unread count over a control. A zero count hides the badge.
class EBadge extends StatelessWidget {
  const EBadge({
    super.key,
    required this.count,
    required this.child,
    this.semanticLabel,
  });
  final int count;
  final Widget child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) =>
      GlassBadge(count: count, semanticLabel: semanticLabel, child: child);
}

/// Progress as a fraction from zero to one. Omit [value] for indeterminate work.
class EProgressIndicator extends StatelessWidget {
  const EProgressIndicator({
    super.key,
    this.value,
    this.linear = false,
    this.semanticLabel,
  });
  final double? value;
  final bool linear;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => linear
      ? GlassProgressIndicator.linear(
          value: value,
          semanticLabel: semanticLabel,
        )
      : GlassProgressIndicator.circular(
          value: value,
          semanticLabel: semanticLabel,
        );
}
