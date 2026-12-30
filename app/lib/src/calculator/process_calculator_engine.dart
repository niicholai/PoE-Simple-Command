import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'calculator_contract.dart';
import 'calculator_engine.dart';

enum CalculatorProcessFailure {
  executableUnavailable,
  timeout,
  processFailed,
  malformedReply,
  incompatibleReply,
}

class CalculatorProcessException implements Exception {
  const CalculatorProcessException(
    this.failure,
    this.message, {
    this.exitCode,
    this.diagnostics = '',
    this.cause,
  });

  final CalculatorProcessFailure failure;
  final String message;
  final int? exitCode;
  final String diagnostics;
  final Object? cause;

  @override
  String toString() {
    final buffer = StringBuffer(
      'CalculatorProcessException(${failure.name}): ',
    );
    buffer.write(message);
    if (exitCode != null) {
      buffer.write(' Exit code: $exitCode.');
    }
    if (diagnostics.isNotEmpty) {
      buffer.write(' Diagnostics: $diagnostics');
    }
    return buffer.toString();
  }
}

final class ProcessCalculatorEngine implements CalculatorEngine {
  ProcessCalculatorEngine({
    required this.executablePath,
    required List<String> arguments,
    required this.workingDirectory,
    this.timeout = const Duration(seconds: 60),
  }) : arguments = List<String>.unmodifiable(arguments) {
    if (executablePath.isEmpty) {
      throw ArgumentError.value(
        executablePath,
        'executablePath',
        'must not be empty',
      );
    }
    if (workingDirectory.isEmpty) {
      throw ArgumentError.value(
        workingDirectory,
        'workingDirectory',
        'must not be empty',
      );
    }
    if (timeout <= Duration.zero) {
      throw ArgumentError.value(timeout, 'timeout', 'must be positive');
    }
  }

  factory ProcessCalculatorEngine.pob2({
    required String luaExecutablePath,
    required String runtimeDirectory,
    required String wrapperScriptPath,
    Duration timeout = const Duration(seconds: 60),
  }) {
    if (luaExecutablePath.isEmpty) {
      throw ArgumentError.value(
        luaExecutablePath,
        'luaExecutablePath',
        'must not be empty',
      );
    }
    if (runtimeDirectory.isEmpty) {
      throw ArgumentError.value(
        runtimeDirectory,
        'runtimeDirectory',
        'must not be empty',
      );
    }
    if (wrapperScriptPath.isEmpty) {
      throw ArgumentError.value(
        wrapperScriptPath,
        'wrapperScriptPath',
        'must not be empty',
      );
    }
    return ProcessCalculatorEngine(
      executablePath: luaExecutablePath,
      arguments: <String>[wrapperScriptPath],
      workingDirectory: runtimeDirectory,
      timeout: timeout,
    );
  }

  final String executablePath;
  final List<String> arguments;
  final String workingDirectory;
  final Duration timeout;

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    final Process process;
    try {
      process = await Process.start(
        executablePath,
        arguments,
        workingDirectory: workingDirectory,
        runInShell: false,
      );
    } on ProcessException catch (error) {
      throw CalculatorProcessException(
        CalculatorProcessFailure.executableUnavailable,
        'Could not start calculator process "$executablePath".',
        cause: error,
      );
    }

    final stdoutFuture = _readStdout(process.stdout);
    final stderrFuture = _readDiagnostics(process.stderr);

    Future<CalculatorReply> exchange() async {
      await _writeRequest(process.stdin, request);
      final exitCode = await process.exitCode;
      final diagnostics = _tail(await _safeDiagnostics(stderrFuture));

      final String stdoutText;
      final stdoutResult = await stdoutFuture;
      final decodeError = stdoutResult.error;
      if (decodeError != null) {
        throw CalculatorProcessException(
          CalculatorProcessFailure.malformedReply,
          decodeError is FormatException
              ? 'Calculator output is not valid UTF-8.'
              : 'Calculator output could not be read.',
          exitCode: exitCode,
          diagnostics: diagnostics,
          cause: decodeError,
        );
      }
      stdoutText = stdoutResult.text!;

      if (exitCode != 0) {
        throw CalculatorProcessException(
          CalculatorProcessFailure.processFailed,
          'Calculator process exited with code $exitCode.',
          exitCode: exitCode,
          diagnostics: diagnostics,
        );
      }

      final CalculatorReply reply;
      try {
        reply = CalculatorReply.fromJsonString(stdoutText);
      } on CalculatorContractException catch (error) {
        throw CalculatorProcessException(
          CalculatorProcessFailure.malformedReply,
          'Calculator reply does not match the contract: ${error.message}',
          exitCode: exitCode,
          diagnostics: diagnostics,
          cause: error,
        );
      }

      try {
        reply.validateFor(request);
      } on CalculatorContractException catch (error) {
        throw CalculatorProcessException(
          CalculatorProcessFailure.incompatibleReply,
          'Calculator reply is incompatible with the request: ${error.message}',
          exitCode: exitCode,
          diagnostics: diagnostics,
          cause: error,
        );
      }

      return reply;
    }

    try {
      return await exchange().timeout(timeout);
    } on TimeoutException catch (error) {
      await _terminate(process);
      final diagnostics = _tail(await _safeDiagnostics(stderrFuture));
      throw CalculatorProcessException(
        CalculatorProcessFailure.timeout,
        'Calculator process did not finish within '
        '${timeout.inMilliseconds} ms.',
        diagnostics: diagnostics,
        cause: error,
      );
    }
  }

  Future<void> _writeRequest(IOSink stdin, CalculatorRequest request) async {
    try {
      stdin.add(utf8.encode(request.toJsonString()));
      await stdin.flush();
    } catch (_) {
      // A process that exits early may close stdin; the exit status below
      // carries the failure instead.
    } finally {
      try {
        await stdin.close();
      } catch (_) {}
    }
  }

  Future<_StdoutReadResult> _readStdout(Stream<List<int>> stream) async {
    try {
      return _StdoutReadResult.ok(await stream.transform(utf8.decoder).join());
    } on FormatException catch (error) {
      return _StdoutReadResult.error(error);
    } catch (error) {
      return _StdoutReadResult.error(error);
    }
  }

  Future<String> _readDiagnostics(Stream<List<int>> stream) {
    return stream.transform(const Utf8Decoder(allowMalformed: true)).join();
  }

  Future<String> _safeDiagnostics(Future<String> future) async {
    try {
      return await future.timeout(const Duration(seconds: 2));
    } catch (_) {
      return '';
    }
  }

  Future<void> _terminate(Process process) async {
    if (Platform.isWindows) {
      final systemRoot = Platform.environment['SystemRoot'];
      final taskkill = systemRoot == null || systemRoot.isEmpty
          ? 'taskkill'
          : '$systemRoot\\System32\\taskkill.exe';
      try {
        await Process.run(taskkill, <String>[
          '/PID',
          '${process.pid}',
          '/T',
          '/F',
        ]).timeout(const Duration(seconds: 5));
      } catch (_) {
        // Fall back to terminating the process directly below.
      }
    }
    try {
      process.kill();
    } catch (_) {}
    try {
      await process.exitCode.timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  String _tail(String text, {int maxLength = 16384}) {
    if (text.length <= maxLength) {
      return text;
    }
    return text.substring(text.length - maxLength);
  }
}

final class _StdoutReadResult {
  const _StdoutReadResult._({required this.text, required this.error});

  const _StdoutReadResult.ok(String text) : this._(text: text, error: null);

  const _StdoutReadResult.error(Object error)
    : this._(text: null, error: error);

  final String? text;
  final Object? error;
}
