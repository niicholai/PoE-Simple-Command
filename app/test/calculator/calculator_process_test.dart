import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';

import '../support/process_calculator_engine_fixture.dart';

CalculatorRequest _exampleRequest() {
  final requestText = File('test/fixtures/calculator_request_example.json')
      .readAsStringSync();
  return CalculatorRequest.fromJsonString(requestText);
}

void main() {
  final skipReason = Platform.isWindows
      ? false
      : 'Controlled process fixture requires Windows PowerShell.';

  group('process calculator engine with controlled fixture', () {
    test('decodes and validates a valid reply', () async {
      final request = _exampleRequest();
      final reply = await calculatorProcessFixtureEngine('valid')
          .evaluate(request);

      expect(reply.requestId, request.requestId);
      expect(reply.buildRevision, request.buildRevision);
      expect(reply.engine.version, request.engine.version);
      expect(reply.gameData.version, request.gameData.version);
      expect(reply.skillGroup.index, request.skillGroup.index);
      expect(reply.scenario.enemyPreset, request.scenario.enemyPreset);
      expect(reply.scenario.areaLevel, request.scenario.areaLevel);
      expect(reply.metrics[MetricKey.totalDps]!.status, MetricStatus.measured);
      expect(reply.metrics[MetricKey.totalDps]!.value, 56.84375);
      expect(reply.metrics[MetricKey.manaCost]!.status, MetricStatus.measured);
      expect(reply.metrics[MetricKey.manaCost]!.value, 12.0);
    });

    test('rejects a malformed reply and keeps diagnostics separate', () async {
      await expectLater(
        calculatorProcessFixtureEngine('malformed').evaluate(_exampleRequest()),
        throwsA(
          isA<CalculatorProcessException>()
              .having(
                (error) => error.failure,
                'failure',
                CalculatorProcessFailure.malformedReply,
              )
              .having(
                (error) => error.diagnostics,
                'diagnostics',
                contains('fixture malformed diagnostic'),
              ),
        ),
      );
    });

    test('reports invalid UTF-8 output while the process is running', () async {
      await expectLater(
        calculatorProcessFixtureEngine('invalid-utf8')
            .evaluate(_exampleRequest()),
        throwsA(
          isA<CalculatorProcessException>()
              .having(
                (error) => error.failure,
                'failure',
                CalculatorProcessFailure.malformedReply,
              )
              .having(
                (error) => error.diagnostics,
                'diagnostics',
                contains('fixture invalid encoding diagnostic'),
              )
              .having((error) => error.cause, 'cause', isA<FormatException>()),
        ),
      );
    });

    test('reports a missing executable', () async {
      final tempDir = await Directory.systemTemp.createTemp('psc_w04_missing_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      final missingExecutable =
          '${tempDir.path}${Platform.pathSeparator}missing-luajit.exe';
      final engine = ProcessCalculatorEngine(
        executablePath: missingExecutable,
        arguments: const <String>[],
        workingDirectory: tempDir.path,
        timeout: const Duration(seconds: 5),
      );

      await expectLater(
        engine.evaluate(_exampleRequest()),
        throwsA(
          isA<CalculatorProcessException>().having(
            (error) => error.failure,
            'failure',
            CalculatorProcessFailure.executableUnavailable,
          ),
        ),
      );
    });

    test('times out and terminates the child process', () async {
      final tempDir = await Directory.systemTemp.createTemp('psc_w04_timeout_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      final pidFile = File(
        '${tempDir.path}${Platform.pathSeparator}fixture.pid',
      );
      final engine = calculatorProcessFixtureEngine(
        'timeout',
        pidFile: pidFile.path,
        timeout: const Duration(seconds: 2),
      );
      final stopwatch = Stopwatch()..start();

      await expectLater(
        engine.evaluate(_exampleRequest()),
        throwsA(
          isA<CalculatorProcessException>().having(
            (error) => error.failure,
            'failure',
            CalculatorProcessFailure.timeout,
          ),
        ),
      );
      stopwatch.stop();

      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
      expect(await pidFile.exists(), isTrue);
      final pid = int.parse((await pidFile.readAsString()).trim());
      expect(await isProcessAlive(pid), isFalse);
    });

    test('reports a non-zero exit with diagnostics', () async {
      await expectLater(
        calculatorProcessFixtureEngine('fail').evaluate(_exampleRequest()),
        throwsA(
          isA<CalculatorProcessException>()
              .having(
                (error) => error.failure,
                'failure',
                CalculatorProcessFailure.processFailed,
              )
              .having((error) => error.exitCode, 'exitCode', 3)
              .having(
                (error) => error.diagnostics,
                'diagnostics',
                contains('fixture failure diagnostic'),
              ),
        ),
      );
    });

    test('rejects a reply that does not match the request', () async {
      await expectLater(
        calculatorProcessFixtureEngine('mismatch').evaluate(_exampleRequest()),
        throwsA(
          isA<CalculatorProcessException>().having(
            (error) => error.failure,
            'failure',
            CalculatorProcessFailure.incompatibleReply,
          ),
        ),
      );
    });
  }, skip: skipReason);
}
