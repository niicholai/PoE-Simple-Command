import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const int maxPob2ShareCodeLength = 512 * 1024;
const int maxPob2DecodedBuildBytes = 4 * 1024 * 1024;

class Pob2ShareCodeException implements Exception {
  const Pob2ShareCodeException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'Pob2ShareCodeException: $message';
}

final class Pob2ShareCodeFormatException extends Pob2ShareCodeException {
  const Pob2ShareCodeFormatException(super.message, {super.cause});
}

final class Pob2ShareCodeUnsupportedException extends Pob2ShareCodeException {
  const Pob2ShareCodeUnsupportedException(super.message, {super.cause});
}

final class Pob2ShareCodeLimitException extends Pob2ShareCodeException {
  const Pob2ShareCodeLimitException(super.message, {super.cause});
}

final class Pob2ShareCodeDecoder {
  const Pob2ShareCodeDecoder({
    this.maxCodeLength = maxPob2ShareCodeLength,
    this.maxDecodedBytes = maxPob2DecodedBuildBytes,
  });

  final int maxCodeLength;
  final int maxDecodedBytes;

  String decodeXml(String code) {
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      throw const Pob2ShareCodeFormatException(
        'Paste a PoB2 share code before importing.',
      );
    }
    if (trimmed.length > maxCodeLength) {
      throw Pob2ShareCodeLimitException(
        'Share code is too long (${trimmed.length} characters; limit '
        '$maxCodeLength).',
      );
    }
    final lowered = trimmed.toLowerCase();
    if (lowered.startsWith('http://') ||
        lowered.startsWith('https://') ||
        lowered.contains('pobb.in/')) {
      throw const Pob2ShareCodeUnsupportedException(
        'Share links and gallery URLs are not supported. Paste the PoB2 '
        'share code text instead.',
      );
    }

    final compact = trimmed.replaceAll(RegExp(r'\s+'), '');
    final normalized = compact.replaceAll('-', '+').replaceAll('_', '/');
    if (!RegExp(r'^[A-Za-z0-9+/=]+$').hasMatch(normalized)) {
      throw const Pob2ShareCodeFormatException(
        'Share code contains invalid characters.',
      );
    }
    final unpadded = normalized.replaceFirst(RegExp(r'=+$'), '');
    if (unpadded.isEmpty || unpadded.contains('=')) {
      throw const Pob2ShareCodeFormatException(
        'Share code has invalid Base64 padding.',
      );
    }
    if (unpadded.length % 4 == 1) {
      throw const Pob2ShareCodeFormatException(
        'Share code has an invalid Base64 length.',
      );
    }
    final padded = unpadded + '=' * ((4 - (unpadded.length % 4)) % 4);
    final List<int> compressed;
    try {
      compressed = base64.decode(padded);
    } on FormatException catch (error) {
      throw Pob2ShareCodeFormatException(
        'Share code is not valid Base64.',
        cause: error,
      );
    }

    final bytes = _decodeCompressed(compressed);
    final String xml;
    try {
      xml = utf8.decode(bytes);
    } on FormatException catch (error) {
      throw Pob2ShareCodeFormatException(
        'Decoded share code is not valid UTF-8 text.',
        cause: error,
      );
    }
    if (xml.trim().isEmpty) {
      throw const Pob2ShareCodeFormatException('Decoded share code is empty.');
    }
    return xml;
  }

  List<int> _decodeCompressed(List<int> compressed) {
    Object? firstError;
    try {
      return _decodeWithDecoder(ZLibDecoder(), compressed, maxDecodedBytes);
    } on Pob2ShareCodeLimitException {
      rethrow;
    } on Pob2ShareCodeException {
      rethrow;
    } catch (error) {
      firstError = error;
    }
    try {
      return _decodeWithDecoder(gzip.decoder, compressed, maxDecodedBytes);
    } on Pob2ShareCodeLimitException {
      rethrow;
    } on Pob2ShareCodeException {
      rethrow;
    } catch (error) {
      firstError = error;
    }
    throw Pob2ShareCodeFormatException(
      'Share code could not be decompressed as zlib or gzip data.',
      cause: firstError,
    );
  }

  List<int> _decodeWithDecoder(
    Converter<List<int>, List<int>> decoder,
    List<int> compressed,
    int limitBytes,
  ) {
    final sink = _LimitedBytesSink(limitBytes);
    final conversion = decoder.startChunkedConversion(sink);
    conversion.add(compressed);
    conversion.close();
    return sink.takeBytes();
  }
}

final class _LimitedBytesSink implements Sink<List<int>> {
  _LimitedBytesSink(this.limitBytes);

  final int limitBytes;
  final BytesBuilder _builder = BytesBuilder(copy: false);
  int length = 0;

  @override
  void add(List<int> data) {
    length += data.length;
    if (length > limitBytes) {
      throw Pob2ShareCodeLimitException(
        'Decoded share code exceeds the limit of $limitBytes bytes.',
      );
    }
    _builder.add(data);
  }

  @override
  void close() {}

  List<int> takeBytes() => _builder.takeBytes();
}
