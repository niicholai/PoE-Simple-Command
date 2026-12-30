import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';

const String _characterFixture = 'test/fixtures/pob2_apply_undo_fixture.xml';
const String _maxrollGuide = 'test/fixtures/guides/maxroll_endgame.build';
const String _mobalyticsGuide =
    'test/fixtures/guides/mobalytics_campaign.build';
const String _partialGuide = 'test/fixtures/guides/partial_guide.build';
const String _explicitVariantGuide =
    'test/fixtures/guides/explicit_variant_guide.build';
const String _malformedGuide = 'test/fixtures/guides/malformed_guide.build';
const String _unsupportedVersionGuide =
    'test/fixtures/guides/unsupported_version_guide.build';
const String _missingGuide = 'test/fixtures/guides/does_not_exist.build';

class _StubEngine implements CalculatorEngine {
  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    final baseline = request.requestId.endsWith('-baseline');
    return CalculatorReply(
      requestId: request.requestId,
      buildRevision: request.buildRevision,
      engine: request.engine,
      gameData: request.gameData,
      skillGroup: request.skillGroup,
      scenario: request.scenario,
      metrics: <MetricKey, MetricResult>{
        MetricKey.totalDps: MetricResult.measured(
          unit: MetricUnit.dps,
          value: baseline ? 56.84375 : 29.425,
        ),
        MetricKey.manaCost: MetricResult.measured(
          unit: MetricUnit.mana,
          value: baseline ? 12.0 : 10.0,
        ),
      },
    );
  }
}

MvpWorkflow _workflow({required Future<String?> Function() pickGuideFile}) {
  return MvpWorkflow(
    pickFile: () async => _characterFixture,
    pickGuideFile: pickGuideFile,
    engineProvider: _StubEngine.new,
    clock: () => DateTime.utc(2026, 12, 30, 18),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(finder.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _selectGuideSource(WidgetTester tester) async {
  final dropdown = find.byKey(const Key('source-selector-dropdown'));
  await _tapVisible(tester, dropdown);
  await tester.tap(find.text('Guide file (Mobalytics/Maxroll)').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens both provider guide fixtures through source selection', (
    WidgetTester tester,
  ) async {
    final queue = <String>[_maxrollGuide, _mobalyticsGuide];
    final workflow = _workflow(pickGuideFile: () async => queue.removeAt(0));
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _selectGuideSource(tester);

    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);
    expect(
      find.byKey(const Key('guide-recommendations-panel')),
      findsOneWidget,
    );
    expect(find.text('Maxroll'), findsOneWidget);
    expect(find.textContaining('maxroll_endgame.build'), findsWidgets);
    expect(find.text('Zizaran'), findsOneWidget);
    expect(find.text('Levels 0-100'), findsOneWidget);
    expect(find.textContaining('Passives: Supplied (124)'), findsOneWidget);
    expect(find.textContaining('Skills: Supplied (13)'), findsOneWidget);
    expect(find.textContaining('Inventory: Supplied (15)'), findsOneWidget);
    expect(find.byKey(const Key('character-inspection-panel')), findsNothing);
    expect(find.text('Variant'), findsNothing);
    expect(find.textContaining('Variant 1'), findsWidgets);
    expect(
      find.text(
        'Advisory gear hints only; these are not concrete equipped items.',
      ),
      findsOneWidget,
    );
    final maxrollSkill = find.byKey(const ValueKey<String>('guide-skill-0'));
    expect(
      find.descendant(of: maxrollSkill, matching: find.text('Sword Slash')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: maxrollSkill,
        matching: find.textContaining('Charge Inhibitor'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: maxrollSkill,
        matching: find.textContaining('Support guidance: Supplied'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('guide-passive-0')),
        matching: find.textContaining('Allocation Step #1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('guide-gear-hint-0')),
        matching: find.textContaining('Stat Priority'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('<b>{'), findsNothing);
    expect(find.textContaining('<m>{'), findsNothing);
    expect(find.textContaining('SkillGemPlayerDefault1HSword'), findsNothing);

    await _selectGuideSource(tester);

    expect(find.text('Mobalytics'), findsOneWidget);
    expect(find.textContaining('mobalytics_campaign.build'), findsWidgets);
    expect(
      find.textContaining('Act 1 - [1.0] SPARK COMET Stormweaver'),
      findsWidgets,
    );
    expect(find.textContaining('Passives: Supplied (30)'), findsOneWidget);
    expect(find.textContaining('Skills: Supplied (9)'), findsOneWidget);
    expect(find.textContaining('Inventory: Supplied (13)'), findsOneWidget);
    final mobalyticsSkill = find.byKey(const ValueKey<String>('guide-skill-0'));
    expect(
      find.descendant(of: mobalyticsSkill, matching: find.text('Spark')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: mobalyticsSkill,
        matching: find.textContaining('Unleash'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows partial guide missing and empty states explicitly', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow(pickGuideFile: () async => _partialGuide);
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _selectGuideSource(tester);

    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);
    expect(find.text('Not supplied'), findsWidgets);
    expect(find.textContaining('Passives: Explicitly empty'), findsOneWidget);
    expect(find.byKey(const Key('guide-passives-empty')), findsOneWidget);
    expect(find.byKey(const Key('guide-gear-unavailable')), findsOneWidget);
    expect(find.byKey(const Key('guide-gear-empty')), findsNothing);
    final skill = find.byKey(const ValueKey<String>('guide-skill-0'));
    expect(
      find.descendant(
        of: skill,
        matching: find.text('Metadata/Items/Gems/SkillGemTest'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: skill,
        matching: find.text('Support guidance: Unavailable'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: skill,
        matching: find.textContaining('Guidance: Use Test skill'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('<green>{'), findsNothing);
    expect(find.text('Partial Guide'), findsWidgets);
  });

  testWidgets('shows an explicit variant field', (WidgetTester tester) async {
    final workflow = _workflow(
      pickGuideFile: () async => _explicitVariantGuide,
    );
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _selectGuideSource(tester);

    expect(find.text('Variant'), findsOneWidget);
    expect(find.text('Bossing'), findsOneWidget);
  });

  testWidgets(
    'shows a source-neutral busy banner while guide picker is pending',
    (WidgetTester tester) async {
      final picker = Completer<String?>();
      final workflow = _workflow(pickGuideFile: () => picker.future);
      await tester.pumpWidget(PscApp(workflow: workflow));

      final dropdown = find.byKey(const Key('source-selector-dropdown'));
      await _tapVisible(tester, dropdown);
      await tester.tap(find.text('Guide file (Mobalytics/Maxroll)').last);
      await tester.pump();

      expect(find.byKey(const Key('busy-indicator')), findsOneWidget);
      expect(find.text('Importing source...'), findsOneWidget);
      expect(find.text('Importing PoB2 file...'), findsNothing);
      expect(find.byKey(const Key('guide-source-panel')), findsNothing);

      picker.complete(_partialGuide);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('busy-indicator')), findsNothing);
      expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);
      expect(find.textContaining('partial_guide.build'), findsWidgets);
    },
  );

  testWidgets('invalid guide file preserves the active guide view', (
    WidgetTester tester,
  ) async {
    final queue = <String>[_maxrollGuide, _missingGuide];
    final workflow = _workflow(pickGuideFile: () async => queue.removeAt(0));
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _selectGuideSource(tester);
    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);
    expect(find.textContaining('maxroll_endgame.build'), findsWidgets);

    await _selectGuideSource(tester);

    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.text('Import failed'), findsOneWidget);
    expect(find.textContaining('Could not read guide file'), findsOneWidget);
    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);
    expect(
      find.byKey(const Key('guide-recommendations-panel')),
      findsOneWidget,
    );
    expect(find.textContaining('maxroll_endgame.build'), findsWidgets);
  });

  testWidgets('malformed guide file preserves the active guide view', (
    WidgetTester tester,
  ) async {
    final queue = <String>[_maxrollGuide, _malformedGuide];
    final workflow = _workflow(pickGuideFile: () async => queue.removeAt(0));
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _selectGuideSource(tester);
    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);

    await _selectGuideSource(tester);

    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.text('Import failed'), findsOneWidget);
    expect(find.textContaining('not valid JSON'), findsOneWidget);
    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);
    expect(find.textContaining('maxroll_endgame.build'), findsWidgets);
  });

  testWidgets('unsupported version guide preserves the active guide view', (
    WidgetTester tester,
  ) async {
    final queue = <String>[_maxrollGuide, _unsupportedVersionGuide];
    final workflow = _workflow(pickGuideFile: () async => queue.removeAt(0));
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _selectGuideSource(tester);
    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);

    await _selectGuideSource(tester);

    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.text('Import failed'), findsOneWidget);
    expect(
      find.textContaining('Unsupported guide build version "2"'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('guide-source-panel')), findsOneWidget);
    expect(find.textContaining('maxroll_endgame.build'), findsWidgets);
  });
}
