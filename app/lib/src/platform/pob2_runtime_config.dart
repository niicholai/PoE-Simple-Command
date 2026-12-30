import 'dart:io';

import '../calculator/calculator_engine.dart';
import '../calculator/process_calculator_engine.dart';

class Pob2RuntimeConfigException implements Exception {
  Pob2RuntimeConfigException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class Pob2RuntimeConfig {
  Pob2RuntimeConfig({
    required this.runtimeDirectory,
    required this.luaExecutablePath,
    required this.wrapperScriptPath,
  });

  factory Pob2RuntimeConfig.fromEnvironment({
    Map<String, String>? environment,
    String? currentDirectory,
    String? executableDirectory,
  }) {
    final env = environment ?? Platform.environment;
    String? read(String name, String compileDefined) {
      final fromEnvironment = env[name]?.trim();
      if (fromEnvironment != null && fromEnvironment.isNotEmpty) {
        return fromEnvironment;
      }
      final fromCompile = compileDefined.trim();
      if (fromCompile.isNotEmpty) {
        return fromCompile;
      }
      return null;
    }

    final runtimeDirectory = read(
      'PSC_POB2_RUNTIME',
      const String.fromEnvironment('PSC_POB2_RUNTIME'),
    );
    final luaExecutablePath = read(
      'PSC_POB2_LUAJIT',
      const String.fromEnvironment('PSC_POB2_LUAJIT'),
    );
    var wrapperScriptPath = read(
      'PSC_POB2_WRAPPER',
      const String.fromEnvironment('PSC_POB2_WRAPPER'),
    );
    wrapperScriptPath ??= _findWrapper(
      currentDirectory ?? Directory.current.path,
      executableDirectory ?? File(Platform.resolvedExecutable).parent.path,
    );

    final missing = <String>[];
    if (runtimeDirectory == null) {
      missing.add('PSC_POB2_RUNTIME');
    }
    if (luaExecutablePath == null) {
      missing.add('PSC_POB2_LUAJIT');
    }
    if (wrapperScriptPath == null) {
      missing.add('PSC_POB2_WRAPPER');
    }
    if (missing.isNotEmpty) {
      throw Pob2RuntimeConfigException(
        'Calculator is not configured. Set ${missing.join(', ')} before '
        'starting PSC (see app/README.md).',
      );
    }
    return Pob2RuntimeConfig(
      runtimeDirectory: runtimeDirectory!,
      luaExecutablePath: luaExecutablePath!,
      wrapperScriptPath: wrapperScriptPath!,
    );
  }

  final String runtimeDirectory;
  final String luaExecutablePath;
  final String wrapperScriptPath;

  CalculatorEngine createEngine({
    Duration timeout = const Duration(seconds: 60),
  }) {
    if (!Directory(runtimeDirectory).existsSync()) {
      throw Pob2RuntimeConfigException(
        'PoB2 runtime directory was not found: $runtimeDirectory',
      );
    }
    if (!File(luaExecutablePath).existsSync()) {
      throw Pob2RuntimeConfigException(
        'LuaJIT executable was not found: $luaExecutablePath',
      );
    }
    if (!File(wrapperScriptPath).existsSync()) {
      throw Pob2RuntimeConfigException(
        'Calculator wrapper script was not found: $wrapperScriptPath',
      );
    }
    return ProcessCalculatorEngine.pob2(
      luaExecutablePath: luaExecutablePath,
      runtimeDirectory: runtimeDirectory,
      wrapperScriptPath: wrapperScriptPath,
      timeout: timeout,
    );
  }
}

String? _findWrapper(String currentDirectory, String executableDirectory) {
  for (final start in <String>[currentDirectory, executableDirectory]) {
    var directory = Directory(start).absolute;
    while (true) {
      final candidate = File(
        '${directory.path}${Platform.pathSeparator}scripts'
        '${Platform.pathSeparator}pob2${Platform.pathSeparator}evaluate.lua',
      );
      if (candidate.existsSync()) {
        return candidate.path;
      }
      final parent = directory.parent;
      if (parent.path == directory.path) {
        break;
      }
      directory = parent;
    }
  }
  return null;
}
