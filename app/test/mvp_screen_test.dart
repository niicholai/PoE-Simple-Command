import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';
import 'package:psc/src/ui/psc_theme.dart';

const String _fixturePath = 'test/fixtures/pob2_workflow_fixture.xml';
const String _missingPath = 'test/fixtures/does_not_exist_w08.xml';

class _PendingEvaluation {
  _PendingEvaluation(this.request);

  final CalculatorRequest request;
  final Completer<CalculatorReply> completer = Completer<CalculatorReply>();
}

class _QueuedEngine implements CalculatorEngine {
  final List<_PendingEvaluation> pending = <_PendingEvaluation>[];

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) {
    final evaluation = _PendingEvaluation(request);
    pending.add(evaluation);
    return evaluation.completer.future;
  }
}

class _ImmediateEngine implements CalculatorEngine {
  _ImmediateEngine(this.replyFor);

  final CalculatorReply Function(CalculatorRequest) replyFor;

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    return replyFor(request);
  }
}

CalculatorReply _replyFor(
  CalculatorRequest request, {
  MetricResult? candidateDps,
  MetricResult? candidateMana,
}) {
  final baseline = request.requestId.endsWith('-baseline');
  return CalculatorReply(
    requestId: request.requestId,
    buildRevision: request.buildRevision,
    engine: request.engine,
    gameData: request.gameData,
    skillGroup: request.skillGroup,
    scenario: request.scenario,
    metrics: <MetricKey, MetricResult>{
      MetricKey.totalDps:
          (baseline ? null : candidateDps) ??
          MetricResult.measured(
            unit: MetricUnit.dps,
            value: baseline ? 56.84375 : 29.425,
          ),
      MetricKey.manaCost:
          (baseline ? null : candidateMana) ??
          MetricResult.measured(
            unit: MetricUnit.mana,
            value: baseline ? 12.0 : 10.0,
          ),
    },
  );
}

MvpWorkflow _workflow({
  required Future<String?> Function() pickFile,
  required CalculatorEngine Function() engineProvider,
}) {
  return MvpWorkflow(
    pickFile: pickFile,
    engineProvider: engineProvider,
    clock: () => DateTime.utc(2026, 12, 30, 12),
  );
}

Future<void> _openFixture(WidgetTester tester) async {
  final button = find.byKey(const Key('open-pob2-file-button'));
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _previewReplacement(WidgetTester tester) async {
  final button = find.byKey(const Key('preview-replacement-button'));
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('wide glass workspace keeps character and comparison visible', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workflow = _workflow(
      pickFile: () async => _fixturePath,
      engineProvider: () => _ImmediateEngine(
        (request) => _replyFor(
          request,
          candidateMana: MetricResult.measured(
            unit: MetricUnit.mana,
            value: 14,
          ),
        ),
      ),
    );
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);
    await _previewReplacement(tester);

    final character = find.byKey(const Key('character-inspection-panel'));
    final preview = find.byKey(const Key('preview-panel'));
    expect(
      tester.getTopRight(character).dx,
      lessThan(tester.getTopLeft(preview).dx),
    );
    expect(tester.getTopLeft(find.text('Equipped gear')).dy, lessThan(720));
    expect(tester.widget<Text>(find.text('-27.419')).style?.color, pscAccent);
    expect(tester.widget<Text>(find.text('+2')).style?.color, pscPositive);
    final originalPlan = workflow.state.plan;

    final discard = find.byKey(const Key('discard-preview-button'));
    await tester.ensureVisible(discard);
    await tester.tap(discard);
    await tester.pumpAndSettle();
    expect(preview, findsNothing);
    expect(workflow.state.plan, same(originalPlan));
    expect(workflow.state.history.isEmpty, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app displays the PoE Simple Command title', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PscApp());

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.title, PscApp.title);
    expect(find.text('PoE Simple Command'), findsWidgets);
  });

  testWidgets('opens a stubbed PoB2 file, shows busy states, and previews', (
    WidgetTester tester,
  ) async {
    final picker = Completer<String?>();
    final engine = _QueuedEngine();
    final workflow = _workflow(
      pickFile: () => picker.future,
      engineProvider: () => engine,
    );
    await tester.pumpWidget(PscApp(workflow: workflow));

    expect(find.byKey(const Key('empty-state')), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-pob2-file-button')));
    await tester.pump();
    expect(find.byKey(const Key('busy-indicator')), findsOneWidget);
    expect(find.text('Importing PoB2 file...'), findsOneWidget);

    picker.complete(_fixturePath);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('busy-indicator')), findsNothing);
    expect(find.byKey(const Key('source-panel')), findsOneWidget);
    expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
    expect(find.text('PoB2 XML'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('Essence Drain (skill group 3)'), findsOneWidget);
    expect(find.textContaining('Prolonged Duration I'), findsWidgets);
    expect(find.text('Multishot I'), findsWidgets);

    await tester.ensureVisible(
      find.byKey(const Key('preview-replacement-button')),
    );
    await tester.tap(find.byKey(const Key('preview-replacement-button')));
    await tester.pump();
    expect(find.byKey(const Key('busy-indicator')), findsOneWidget);
    expect(find.text('Calculating baseline and candidate...'), findsOneWidget);
    expect(find.text('Calculating...'), findsOneWidget);
    expect(engine.pending, hasLength(1));

    engine.pending[0].completer.complete(_replyFor(engine.pending[0].request));
    await tester.pump();
    expect(find.text('Calculating baseline and candidate...'), findsOneWidget);
    expect(engine.pending, hasLength(2));

    engine.pending[1].completer.complete(_replyFor(engine.pending[1].request));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('busy-indicator')), findsNothing);
    expect(find.byKey(const Key('preview-panel')), findsOneWidget);
    expect(find.text('Hit DPS'), findsOneWidget);
    expect(find.text('Mana Cost'), findsOneWidget);
    expect(find.text('56.844'), findsOneWidget);
    expect(find.text('29.425'), findsOneWidget);
    expect(find.text('-27.419'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('-2'), findsOneWidget);
    expect(find.text('DPS'), findsOneWidget);
    expect(find.text('Mana'), findsOneWidget);
    expect(find.textContaining('Essence Drain'), findsWidgets);
    expect(
      find.textContaining('Prolonged Duration I -> Multishot I'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('preview-warnings')), findsNothing);
  });

  testWidgets('displays unsupported and missing-input metric statuses', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow(
      pickFile: () async => _fixturePath,
      engineProvider: () => _ImmediateEngine(
        (request) => _replyFor(
          request,
          candidateDps: MetricResult.missingInput(unit: MetricUnit.dps),
          candidateMana: MetricResult.unsupported(unit: MetricUnit.mana),
        ),
      ),
    );
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _openFixture(tester);
    await _previewReplacement(tester);

    expect(find.byKey(const Key('preview-panel')), findsOneWidget);
    expect(find.text('Missing input'), findsWidgets);
    expect(find.text('Unsupported'), findsWidgets);
    expect(find.byKey(const Key('preview-warnings')), findsOneWidget);
    expect(
      find.textContaining('Hit DPS: candidate needs missing input'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Mana Cost: candidate is unsupported'),
      findsOneWidget,
    );
  });

  testWidgets('preserves the imported plan when a later import fails', (
    WidgetTester tester,
  ) async {
    var picks = 0;
    final workflow = _workflow(
      pickFile: () async {
        picks += 1;
        return picks == 1 ? _fixturePath : _missingPath;
      },
      engineProvider: () => _ImmediateEngine(_replyFor),
    );
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);
    await _previewReplacement(tester);
    expect(find.byKey(const Key('preview-panel')), findsOneWidget);

    await _openFixture(tester);

    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.text('Import failed'), findsOneWidget);
    expect(find.textContaining('Could not read PoB2 file'), findsOneWidget);
    expect(find.byKey(const Key('source-panel')), findsOneWidget);
    expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
    expect(find.byKey(const Key('preview-panel')), findsOneWidget);
  });

  testWidgets('shows a clear calculation failure and keeps the plan', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow(
      pickFile: () async => _fixturePath,
      engineProvider: () => _ImmediateEngine((request) {
        throw CalculatorProcessException(
          CalculatorProcessFailure.executableUnavailable,
          'Could not start calculator process "luajit.exe".',
        );
      }),
    );
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);
    await _previewReplacement(tester);

    expect(find.byKey(const Key('calculation-error')), findsOneWidget);
    expect(find.text('Calculation failed'), findsOneWidget);
    expect(
      find.textContaining('Calculator executable is unavailable'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('source-panel')), findsOneWidget);
    expect(find.text('Essence Drain (skill group 3)'), findsOneWidget);
    expect(find.byKey(const Key('preview-panel')), findsNothing);
  });
}
