import 'package:dwy_design/dwy_design.dart';
import 'package:foundations/flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  testWidgets(
    'selection values stay controlled and progress reflects the host',
    (tester) async {
      var selected = false;
      await tester.pumpWidget(
        EApp(
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EChip(
                    label: '已收藏',
                    selected: selected,
                    onTap: () => setState(() => selected = !selected),
                  ),
                  EBadge(count: selected ? 5 : 0, child: const Text('数量')),
                  const ESlider(value: 0.4, divisions: 5, onChanged: null),
                  const EStepper(value: 2, max: 4, step: 2, onChanged: null),
                  EProgressIndicator(value: selected ? 1 : 0.4, linear: true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<GlassSlider>(find.byType(GlassSlider)).onChanged,
        isNull,
      );
      expect(tester.widget<GlassStepper>(find.byType(GlassStepper)).step, 2);
      await tester.tap(find.text('已收藏'));
      await tester.pump();
      expect(
        tester.widget<GlassToggle>(find.byType(GlassToggle)).value,
        isTrue,
      );
      expect(tester.widget<GlassBadge>(find.byType(GlassBadge)).count, 5);
      expect(
        tester
            .widget<GlassProgressIndicator>(find.byType(GlassProgressIndicator))
            .value,
        1,
      );
    },
  );
}
