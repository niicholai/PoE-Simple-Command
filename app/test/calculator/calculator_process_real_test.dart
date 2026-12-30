import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';

String? _environment(String name) {
  final value = Platform.environment[name];
  if (value == null || value.isEmpty) {
    return null;
  }
  return value;
}

CalculatorRequest _requestForXml(
  String xml, {
  required String requestId,
  Scenario? scenario,
}) {
  return CalculatorRequest(
    requestId: requestId,
    buildRevision: 'w02-probe-1_0',
    input: BuildInput(format: BuildInputFormat.pob2Xml, xml: xml),
    skillGroup: SkillGroup(index: 3),
    scenario: scenario ?? Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
    engine: EngineVersion('0.28.1'),
    gameData: GameDataVersion('1_0'),
  );
}

String _withSavedConfig(
  String xml, {
  required String title,
  required String enemyIsBoss,
}) {
  const opening = '<ConfigSet id="1" title="Default">';
  if (!xml.contains(opening)) {
    throw StateError('Pinned fixture has no expected Default config set.');
  }
  return xml.replaceFirst(
    opening,
    '<ConfigSet id="1" title="$title">\n'
    '\t\t\t<Input name="enemyIsBoss" string="$enemyIsBoss"/>\n'
    '\t\t\t<Input name="enemyLevel" number="82"/>',
  );
}

void main() {
  final runtimeDirectory = _environment('PSC_POB2_RUNTIME');
  final luaExecutable = _environment('PSC_POB2_LUAJIT');
  final buildXmlPath = _environment('PSC_POB2_BUILD_XML');
  final legacyBuildXmlPath = _environment('PSC_POB2_LEGACY_BUILD_XML');
  final wrapperScriptPath =
      _environment('PSC_POB2_WRAPPER') ??
      File('../scripts/pob2/evaluate.lua').absolute.path;
  final baseSkipReason =
      runtimeDirectory == null || luaExecutable == null || buildXmlPath == null
      ? 'Set PSC_POB2_RUNTIME, PSC_POB2_LUAJIT, and PSC_POB2_BUILD_XML '
            'to run the real PoB2 evaluation.'
      : false;
  final legacySkipReason = baseSkipReason != false
      ? baseSkipReason
      : legacyBuildXmlPath == null
      ? 'Set PSC_POB2_LEGACY_BUILD_XML to run the legacy tree rejection test.'
      : false;

  ProcessCalculatorEngine engine() {
    return ProcessCalculatorEngine.pob2(
      luaExecutablePath: luaExecutable!,
      runtimeDirectory: runtimeDirectory!,
      wrapperScriptPath: wrapperScriptPath,
      timeout: const Duration(seconds: 60),
    );
  }

  group('real PoB2 evaluation', () {
    test('reproduces the W02 baseline and repeats identically', () async {
      final xml = File(buildXmlPath!).readAsStringSync();
      final request = _requestForXml(xml, requestId: 'w04-real-0001');

      final first = await engine().evaluate(request);
      final second = await engine().evaluate(request);

      expect(second.toJsonString(), first.toJsonString());
      expect(first.metrics[MetricKey.totalDps]!.status, MetricStatus.measured);
      expect(first.metrics[MetricKey.totalDps]!.unit, MetricUnit.dps);
      expect(first.metrics[MetricKey.totalDps]!.value, 56.84375);
      expect(first.metrics[MetricKey.manaCost]!.status, MetricStatus.measured);
      expect(first.metrics[MetricKey.manaCost]!.unit, MetricUnit.mana);
      expect(first.metrics[MetricKey.manaCost]!.value, 12.0);
      expect(first.scenario.enemyPreset, 'Pinnacle');
      expect(first.scenario.areaLevel, 82);
    });

    test('rejects a scenario that differs from the loaded config', () async {
      final xml = File(buildXmlPath!).readAsStringSync();
      final request = _requestForXml(
        xml,
        requestId: 'w04-real-scenario-mismatch',
        scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 1),
      );

      await expectLater(
        engine().evaluate(request),
        throwsA(
          isA<CalculatorProcessException>()
              .having(
                (error) => error.failure,
                'failure',
                CalculatorProcessFailure.processFailed,
              )
              .having(
                (error) => error.diagnostics,
                'diagnostics',
                contains('scenario mismatch'),
              ),
        ),
      );
    });

    test(
      'matches the effective boss preset instead of the config title',
      () async {
        final xml = File(buildXmlPath!).readAsStringSync();
        final noBossXml = _withSavedConfig(
          xml,
          title: 'Pinnacle',
          enemyIsBoss: 'None',
        );
        final pinnacleXml = _withSavedConfig(
          xml,
          title: 'Pinnacle',
          enemyIsBoss: 'Pinnacle',
        );

        await expectLater(
          engine().evaluate(
            _requestForXml(noBossXml, requestId: 'w04-real-title-not-preset'),
          ),
          throwsA(
            isA<CalculatorProcessException>()
                .having(
                  (error) => error.failure,
                  'failure',
                  CalculatorProcessFailure.processFailed,
                )
                .having(
                  (error) => error.diagnostics,
                  'diagnostics',
                  contains('scenario mismatch'),
                )
                .having(
                  (error) => error.diagnostics,
                  'diagnostics',
                  contains('loaded preset "None"'),
                ),
          ),
        );

        final noBossReply = await engine().evaluate(
          _requestForXml(
            noBossXml,
            requestId: 'w04-real-none-preset',
            scenario: Scenario(enemyPreset: 'None', areaLevel: 82),
          ),
        );
        expect(noBossReply.scenario.enemyPreset, 'None');
        expect(noBossReply.scenario.areaLevel, 82);

        final pinnacleReply = await engine().evaluate(
          _requestForXml(pinnacleXml, requestId: 'w04-real-pinnacle-preset'),
        );
        expect(pinnacleReply.scenario.enemyPreset, 'Pinnacle');
        expect(pinnacleReply.scenario.areaLevel, 82);
        expect(pinnacleReply.metrics[MetricKey.totalDps]!.value, 56.84375);
        expect(pinnacleReply.metrics[MetricKey.manaCost]!.value, 12.0);
      },
    );

    test('keeps the effective preset when the config is renamed', () async {
      final xml = File(buildXmlPath!).readAsStringSync();
      final renamedXml = _withSavedConfig(
        xml,
        title: 'Renamed Config',
        enemyIsBoss: 'Pinnacle',
      );

      final reply = await engine().evaluate(
        _requestForXml(renamedXml, requestId: 'w04-real-renamed-config'),
      );
      expect(reply.scenario.enemyPreset, 'Pinnacle');
      expect(reply.scenario.areaLevel, 82);
      expect(reply.metrics[MetricKey.totalDps]!.value, 56.84375);
      expect(reply.metrics[MetricKey.manaCost]!.value, 12.0);

      await expectLater(
        engine().evaluate(
          _requestForXml(
            renamedXml,
            requestId: 'w04-real-renamed-title-request',
            scenario: Scenario(enemyPreset: 'Renamed Config', areaLevel: 82),
          ),
        ),
        throwsA(
          isA<CalculatorProcessException>()
              .having(
                (error) => error.failure,
                'failure',
                CalculatorProcessFailure.processFailed,
              )
              .having(
                (error) => error.diagnostics,
                'diagnostics',
                contains('scenario mismatch'),
              ),
        ),
      );
    });
  }, skip: baseSkipReason);

  group('real PoB2 legacy build rejection', () {
    test(
      'rejects a loaded tree version that differs from requested data',
      () async {
        final legacyXml = File(legacyBuildXmlPath!).readAsStringSync();
        final request = _requestForXml(
          legacyXml,
          requestId: 'w04-real-legacy-tree',
        );

        await expectLater(
          engine().evaluate(request),
          throwsA(
            isA<CalculatorProcessException>()
                .having(
                  (error) => error.failure,
                  'failure',
                  CalculatorProcessFailure.processFailed,
                )
                .having(
                  (error) => error.diagnostics,
                  'diagnostics',
                  contains('tree version mismatch'),
                ),
          ),
        );
      },
    );
  }, skip: legacySkipReason);
}
