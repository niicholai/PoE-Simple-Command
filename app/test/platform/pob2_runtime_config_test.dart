import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/platform.dart';

void main() {
  group('PoB2 runtime config', () {
    test('reports missing configuration variable names', () {
      expect(
        () => Pob2RuntimeConfig.fromEnvironment(
          environment: const <String, String>{},
          currentDirectory: Directory.systemTemp.path,
          executableDirectory: Directory.systemTemp.path,
        ),
        throwsA(
          isA<Pob2RuntimeConfigException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('PSC_POB2_RUNTIME'),
              contains('PSC_POB2_LUAJIT'),
              contains('PSC_POB2_WRAPPER'),
            ),
          ),
        ),
      );
    });

    test('reports missing runtime and executable paths', () {
      final missingRuntime = Pob2RuntimeConfig(
        runtimeDirectory: '${Directory.systemTemp.path}/missing-runtime-w08',
        luaExecutablePath:
            '${Directory.systemTemp.path}/missing-luajit-w08.exe',
        wrapperScriptPath:
            '${Directory.systemTemp.path}/missing-wrapper-w08.lua',
      );
      expect(
        missingRuntime.createEngine,
        throwsA(
          isA<Pob2RuntimeConfigException>().having(
            (error) => error.message,
            'message',
            contains('runtime directory was not found'),
          ),
        ),
      );

      final temp = Directory.systemTemp.createTempSync(
        'psc_runtime_config_w08',
      );
      addTearDown(() {
        temp.deleteSync(recursive: true);
      });
      final missingLua = Pob2RuntimeConfig(
        runtimeDirectory: temp.path,
        luaExecutablePath: '${temp.path}/missing-luajit-w08.exe',
        wrapperScriptPath: '${temp.path}/missing-wrapper-w08.lua',
      );
      expect(
        missingLua.createEngine,
        throwsA(
          isA<Pob2RuntimeConfigException>().having(
            (error) => error.message,
            'message',
            contains('LuaJIT executable was not found'),
          ),
        ),
      );
    });

    test('creates the pinned process engine from configured paths', () {
      final temp = Directory.systemTemp.createTempSync(
        'psc_runtime_config_w08',
      );
      addTearDown(() {
        temp.deleteSync(recursive: true);
      });
      final lua = File('${temp.path}/luajit.exe')..writeAsStringSync('');
      final wrapper = File('${temp.path}/evaluate.lua')
        ..writeAsStringSync('-- wrapper');
      final config = Pob2RuntimeConfig(
        runtimeDirectory: temp.path,
        luaExecutablePath: lua.path,
        wrapperScriptPath: wrapper.path,
      );

      final engine = config.createEngine();

      expect(engine, isA<ProcessCalculatorEngine>());
      final processEngine = engine as ProcessCalculatorEngine;
      expect(processEngine.executablePath, lua.path);
      expect(processEngine.arguments, <String>[wrapper.path]);
      expect(processEngine.workingDirectory, temp.path);
    });
  });
}
