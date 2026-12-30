import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';

import '../support/fake_calculator_engine.dart';

Map<String, Object?> _readJson(String path) {
  final decoded = jsonDecode(File(path).readAsStringSync());
  return Map<String, Object?>.from(decoded as Map);
}

Map<String, Object?> _copyJson(Map<String, Object?> value) {
  return Map<String, Object?>.from(jsonDecode(jsonEncode(value)) as Map);
}

void main() {
  const requestPath = 'test/fixtures/calculator_request_example.json';
  const replyPath = 'test/fixtures/calculator_reply_example.json';

  group('calculator request', () {
    test('round-trips the documented example', () {
      final example = _readJson(requestPath);
      final request = CalculatorRequest.fromJsonString(
        File(requestPath).readAsStringSync(),
      );

      expect(request.protocolVersion, calculatorProtocolVersion);
      expect(request.requestId, 'req-0001');
      expect(request.buildRevision, 'rev-0001');
      expect(request.input.format, BuildInputFormat.pob2Xml);
      expect(request.input.xml, contains('<PathOfBuilding2>'));
      expect(request.skillGroup.index, 3);
      expect(request.scenario.enemyPreset, 'Pinnacle');
      expect(request.scenario.areaLevel, 82);
      expect(request.engine.version, '0.28.1');
      expect(request.gameData.version, '1_0');
      expect(request.toJson(), equals(example));
    });

    test('rejects an unsupported protocol version', () {
      final example = _copyJson(_readJson(requestPath))
        ..['protocolVersion'] = 2;

      expect(
        () => CalculatorRequest.fromJson(example),
        throwsA(isA<CalculatorContractException>()),
      );
    });

    test('rejects malformed request JSON', () {
      expect(
        () => CalculatorRequest.fromJsonString('{not json'),
        throwsA(isA<CalculatorContractException>()),
      );

      final missingRequestId = _copyJson(_readJson(requestPath))
        ..remove('requestId');
      expect(
        () => CalculatorRequest.fromJson(missingRequestId),
        throwsA(isA<CalculatorContractException>()),
      );

      final unknownInputFormat = _copyJson(_readJson(requestPath));
      unknownInputFormat['input'] = {
        'format': 'shareCode',
        'xml': '<PathOfBuilding2 />',
      };
      expect(
        () => CalculatorRequest.fromJson(unknownInputFormat),
        throwsA(isA<CalculatorContractException>()),
      );
    });
  });

  group('calculator reply', () {
    test('round-trips the documented example', () {
      final example = _readJson(replyPath);
      final reply = CalculatorReply.fromJsonString(
        File(replyPath).readAsStringSync(),
      );

      expect(reply.protocolVersion, calculatorProtocolVersion);
      expect(reply.requestId, 'req-0001');
      expect(reply.buildRevision, 'rev-0001');
      expect(reply.engine.version, '0.28.1');
      expect(reply.gameData.version, '1_0');
      expect(reply.skillGroup.index, 3);
      expect(reply.scenario.enemyPreset, 'Pinnacle');
      expect(reply.scenario.areaLevel, 82);
      expect(reply.metrics[MetricKey.totalDps]!.status, MetricStatus.measured);
      expect(reply.metrics[MetricKey.totalDps]!.unit, MetricUnit.dps);
      expect(reply.metrics[MetricKey.totalDps]!.value, 56.84375);
      expect(reply.metrics[MetricKey.manaCost]!.status, MetricStatus.measured);
      expect(reply.metrics[MetricKey.manaCost]!.unit, MetricUnit.mana);
      expect(reply.metrics[MetricKey.manaCost]!.value, 12.0);
      expect(reply.toJson(), equals(example));
    });

    test(
      'decodes measured zero, missing input, and unsupported distinctly',
      () {
        final measuredZero = MetricResult.fromJson({
          'status': 'measured',
          'unit': 'dps',
          'value': 0,
        });
        expect(measuredZero.status, MetricStatus.measured);
        expect(measuredZero.unit, MetricUnit.dps);
        expect(measuredZero.value, 0.0);

        final missing = MetricResult.fromJson({
          'status': 'missingInput',
          'unit': 'mana',
          'value': null,
        });
        expect(missing.status, MetricStatus.missingInput);
        expect(missing.unit, MetricUnit.mana);
        expect(missing.value, isNull);

        final unsupported = MetricResult.fromJson({
          'status': 'unsupported',
          'unit': null,
          'value': null,
        });
        expect(unsupported.status, MetricStatus.unsupported);
        expect(unsupported.unit, isNull);
        expect(unsupported.value, isNull);

        final replyJson = _copyJson(_readJson(replyPath));
        replyJson['metrics'] = {
          'totalDps': {'status': 'measured', 'unit': 'dps', 'value': 0},
          'manaCost': {'status': 'missingInput', 'unit': 'mana', 'value': null},
        };
        final reply = CalculatorReply.fromJson(replyJson);
        expect(
          reply.metrics[MetricKey.totalDps]!.status,
          MetricStatus.measured,
        );
        expect(reply.metrics[MetricKey.totalDps]!.value, 0.0);
        expect(
          reply.metrics[MetricKey.manaCost]!.status,
          MetricStatus.missingInput,
        );
        expect(reply.metrics[MetricKey.manaCost]!.value, isNull);
      },
    );

    test('rejects malformed reply JSON or metrics', () {
      expect(
        () => CalculatorReply.fromJsonString('{not json'),
        throwsA(isA<CalculatorContractException>()),
      );

      final missingMetrics = _copyJson(_readJson(replyPath))..remove('metrics');
      expect(
        () => CalculatorReply.fromJson(missingMetrics),
        throwsA(isA<CalculatorContractException>()),
      );

      final missingMetric = _copyJson(_readJson(replyPath));
      missingMetric['metrics'] = {
        'totalDps': {'status': 'measured', 'unit': 'dps', 'value': 56.84375},
      };
      expect(
        () => CalculatorReply.fromJson(missingMetric),
        throwsA(isA<CalculatorContractException>()),
      );

      final invalidMeasuredValue = _copyJson(_readJson(replyPath));
      invalidMeasuredValue['metrics'] = {
        'totalDps': {'status': 'measured', 'unit': 'dps', 'value': null},
        'manaCost': {'status': 'measured', 'unit': 'mana', 'value': 12.0},
      };
      expect(
        () => CalculatorReply.fromJson(invalidMeasuredValue),
        throwsA(isA<CalculatorContractException>()),
      );

      final unknownStatus = MetricResult.fromJson;
      expect(
        () =>
            unknownStatus({'status': 'estimated', 'unit': 'dps', 'value': 1.0}),
        throwsA(isA<CalculatorContractException>()),
      );
    });

    test('rejects an incompatible protocol version', () {
      final incompatible = _copyJson(_readJson(replyPath))
        ..['protocolVersion'] = 2;

      expect(
        () => CalculatorReply.fromJson(incompatible),
        throwsA(isA<CalculatorContractException>()),
      );
    });

    test('rejects a reply for a different request', () {
      final request = CalculatorRequest.fromJson(_readJson(requestPath));
      final reply = CalculatorReply.fromJson(_readJson(replyPath));

      expect(() => reply.validateFor(request), returnsNormally);

      final differentRequest = _copyJson(_readJson(requestPath))
        ..['requestId'] = 'req-0002';
      expect(
        () => reply.validateFor(CalculatorRequest.fromJson(differentRequest)),
        throwsA(isA<CalculatorContractException>()),
      );
    });
  });

  group('calculator engine', () {
    test('test double records the request and returns the reply', () async {
      final request = CalculatorRequest.fromJson(_readJson(requestPath));
      final reply = CalculatorReply.fromJson(_readJson(replyPath));
      final engine = FakeCalculatorEngine(reply: reply);

      final result = await engine.evaluate(request);

      expect(result, same(reply));
      expect(engine.callCount, 1);
      expect(engine.requests, [request]);
    });
  });
}
