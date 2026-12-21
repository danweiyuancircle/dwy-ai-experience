import 'dart:convert';
import 'dart:io';

import 'package:dwy_design/dwy_design.dart';
import 'package:dwy_design/playground.dart';
import 'package:foundations/flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every upstream catalog entry appears once in its own category', () {
    final config = File('../../.dart_tool/package_config.json');
    final packages =
        (jsonDecode(config.readAsStringSync())
                as Map<String, dynamic>)['packages']
            as List<dynamic>;
    final package = packages.cast<Map<String, dynamic>>().singleWhere(
      (p) => p['name'] == 'liquid_glass_widgets',
    );
    final root = config.absolute.uri.resolve(package['rootUri'] as String);
    final rows = File.fromUri(Directory.fromUri(root).uri.resolve('README.md'))
        .readAsLinesSync()
        .where((line) => line.startsWith('| **') && line.contains(' · '))
        .map(
          (line) =>
              line.split(' · ').map((entry) => entry.split('`')[1]).toList(),
        );
    expect(rows.length, 7);
    expect(
      EGlassExample.groups.values.map(
        (group) => group.map((entry) => entry.name),
      ),
      rows,
    );
    expect(
      EGlassExample.groups.values
          .expand((g) => g)
          .map((item) => item.name)
          .toSet(),
      hasLength(85),
    );
  });
  for (final entry in EGlassExample.groups.values.expand((group) => group)) {
    testWidgets('phone preview ${entry.name}', (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(EApp(home: Builder(builder: entry.page)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 450));
      expect(find.byType(ErrorWidget), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
