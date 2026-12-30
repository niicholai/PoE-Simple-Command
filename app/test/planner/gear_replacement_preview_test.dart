import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

const String _gearFixture = 'test/fixtures/pob2_gear_fixture.xml';

class _RecordingEngine implements CalculatorEngine {
  _RecordingEngine({this.candidateDps = 80, this.candidateMana = 8});

  final double candidateDps;
  final double candidateMana;
  final List<CalculatorRequest> requests = <CalculatorRequest>[];

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    requests.add(request);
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
          value: baseline ? 100 : candidateDps,
        ),
        MetricKey.manaCost: MetricResult.measured(
          unit: MetricUnit.mana,
          value: baseline ? 10 : candidateMana,
        ),
      },
    );
  }
}

PlannerState _state() {
  const importer = Pob2XmlImporter();
  final imported = importer.importFile(
    _gearFixture,
    importedAt: DateTime.utc(2026, 12, 30, 12),
  );
  return PlannerState.fromReference(
    reference: imported.reference,
    workingId: RevisionId('working-1'),
    selectedSkillGroupId: imported.selectedSkillGroupId,
    scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
    engine: EngineVersion('0.28.1'),
    gameData: GameDataVersion('1_0'),
  );
}

void main() {
  group('Gear replacement preview', () {
    test('clones the working revision and calculates a gear delta', () async {
      final state = _state();
      final working = state.working.snapshot;
      final replacement = ConcreteItemTemplate.fromEquipmentSlot(
        working.findSlot(SlotId('slot-2'))!,
      );
      expect(replacement.displayName, 'Beta Blade');
      expect(replacement.category, GearSlotCategory.weapon);
      final engine = _RecordingEngine();

      final preview = await PlannerPreviewService(engine: engine)
          .previewGearReplacement(
            state: state,
            edit: ReplaceGearEdit(
              slotId: SlotId('slot-1'),
              replacement: replacement,
            ),
            requestIdPrefix: 'gear-preview',
          );

      expect(engine.requests, hasLength(2));
      expect(preview.targetRevisionId, RevisionId('working-1'));
      expect(preview.candidateRevision.parentId, RevisionId('working-1'));
      expect(preview.deltaFor(MetricKey.totalDps), -20);
      expect(preview.deltaFor(MetricKey.manaCost), -2);
      expect(preview.warnings, isEmpty);

      final candidateSlot = preview.candidateRevision.snapshot.findSlot(
        SlotId('slot-1'),
      )!;
      expect(candidateSlot.itemName, 'Beta Blade');
      expect(candidateSlot.itemText, contains('Test Sword'));
      expect(candidateSlot.itemId, isNotNull);
      expect(candidateSlot.itemId, isNot('2'));
      final sourceSlot = preview.candidateRevision.snapshot.findSlot(
        SlotId('slot-2'),
      )!;
      expect(sourceSlot.itemName, 'Beta Blade');
      expect(sourceSlot.itemId, '2');
      expect(preview.candidateRevision.input.xml, contains('<ModRange'));
      expect(
        state.working.snapshot.findSlot(SlotId('slot-1'))!.itemName,
        'Alpha Blade',
      );
      expect(
        state.working.input.xml,
        isNot(preview.candidateRevision.input.xml),
      );
      expect(
        state.reference.revision.snapshot.findSlot(SlotId('slot-1'))!.itemName,
        'Alpha Blade',
      );

      final reimported = const Pob2XmlImporter().importXml(
        preview.candidateRevision.input.xml,
        sourceName: 'candidate.xml',
      );
      final importedSlot = reimported.snapshot.findSlot(SlotId('slot-1'))!;
      expect(importedSlot.itemName, candidateSlot.itemName);
      expect(importedSlot.itemText, candidateSlot.itemText);
      expect(importedSlot.itemId, candidateSlot.itemId);
      expect(importedSlot.itemUnavailable, isFalse);
    });

    test('reports an unchanged metric with zero deltas', () async {
      final state = _state();
      final replacement = ConcreteItemTemplate.fromEquipmentSlot(
        state.working.snapshot.findSlot(SlotId('slot-2'))!,
      );
      final preview =
          await PlannerPreviewService(
            engine: _RecordingEngine(candidateDps: 100, candidateMana: 10),
          ).previewGearReplacement(
            state: state,
            edit: ReplaceGearEdit(
              slotId: SlotId('slot-1'),
              replacement: replacement,
            ),
            requestIdPrefix: 'gear-unchanged',
          );

      expect(preview.metrics[MetricKey.totalDps]!.isUnchanged, isTrue);
      expect(preview.metrics[MetricKey.manaCost]!.isUnchanged, isTrue);
      expect(preview.deltaFor(MetricKey.totalDps), 0);
      expect(preview.deltaFor(MetricKey.manaCost), 0);
    });

    test(
      'rejects an illegal slot assignment before calling the engine',
      () async {
        final state = _state();
        final replacement = ConcreteItemTemplate.fromEquipmentSlot(
          state.working.snapshot.findSlot(SlotId('slot-1'))!,
        );
        final engine = _RecordingEngine();

        await expectLater(
          PlannerPreviewService(engine: engine).previewGearReplacement(
            state: state,
            edit: ReplaceGearEdit(
              slotId: SlotId('slot-3'),
              replacement: replacement,
            ),
            requestIdPrefix: 'gear-illegal',
          ),
          throwsA(
            isA<PlannerPreviewException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('Alpha Blade'),
                contains('weapon item'),
                contains('slot "Helmet"'),
              ),
            ),
          ),
        );
        expect(engine.requests, isEmpty);
      },
    );

    test(
      'rejects replacing a slot with the item already equipped in it',
      () async {
        final state = _state();
        final replacement = ConcreteItemTemplate.fromEquipmentSlot(
          state.working.snapshot.findSlot(SlotId('slot-1'))!,
        );
        final engine = _RecordingEngine();

        await expectLater(
          PlannerPreviewService(engine: engine).previewGearReplacement(
            state: state,
            edit: ReplaceGearEdit(
              slotId: SlotId('slot-1'),
              replacement: replacement,
            ),
            requestIdPrefix: 'gear-same',
          ),
          throwsA(
            isA<PlannerPreviewException>().having(
              (error) => error.message,
              'message',
              contains('already equipped in slot "Weapon 1"'),
            ),
          ),
        );
        expect(engine.requests, isEmpty);
      },
    );
  });
}
