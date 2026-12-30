import 'dart:io';

import 'package:psc/calculator.dart';

String get powershellPath {
  final systemRoot = Platform.environment['SystemRoot'];
  if (systemRoot == null || systemRoot.isEmpty) {
    return 'powershell.exe';
  }
  return '$systemRoot\\System32\\WindowsPowerShell\\v1.0\\powershell.exe';
}

String get calculatorProcessFixturePath =>
    File('test/fixtures/process/calculator_process_fixture.ps1').absolute.path;

List<String> calculatorProcessFixtureArguments(String mode, {String? pidFile}) {
  return <String>[
    '-NoProfile',
    '-NonInteractive',
    '-ExecutionPolicy',
    'Bypass',
    '-File',
    calculatorProcessFixturePath,
    mode,
    ?pidFile,
  ];
}

ProcessCalculatorEngine calculatorProcessFixtureEngine(
  String mode, {
  String? pidFile,
  Duration timeout = const Duration(seconds: 30),
  String? workingDirectory,
}) {
  return ProcessCalculatorEngine(
    executablePath: powershellPath,
    arguments: calculatorProcessFixtureArguments(mode, pidFile: pidFile),
    workingDirectory: workingDirectory ?? Directory.current.path,
    timeout: timeout,
  );
}

Future<bool> isProcessAlive(int pid) async {
  final result = await Process.run(powershellPath, <String>[
    '-NoProfile',
    '-NonInteractive',
    '-Command',
    'if (Get-Process -Id $pid -ErrorAction SilentlyContinue) { exit 0 } '
        'else { exit 1 }',
  ]);
  return result.exitCode == 0;
}
