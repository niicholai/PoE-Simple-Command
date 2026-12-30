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
    final equalsIndex = normalized.indexOf('=');
    final unpadded = equalsIndex == -1
        ? normalized
        : normalized.substring(0, equalsIndex);
    final padding = equalsIndex == -1 ? '' : normalized.substring(equalsIndex);
    if (unpadded.isEmpty ||
        unpadded.contains('=') ||
        (padding.isNotEmpty && !RegExp(r'^=+$').hasMatch(padding))) {
      throw const Pob2ShareCodeFormatException(
        'Share code has invalid Base64 padding.',
      );
    }
    if (unpadded.length % 4 == 1) {
      throw const Pob2ShareCodeFormatException(
        'Share code has an invalid Base64 length.',
      );
    }
    final requiredPadding = (4 - (unpadded.length % 4)) % 4;
    if (padding.isNotEmpty && padding.length != requiredPadding) {
      throw const Pob2ShareCodeFormatException(
        'Share code has invalid Base64 padding.',
      );
    }
    final padded = unpadded + '=' * requiredPadding;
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
      final decoded = _decodeWithDecoder(
        ZLibDecoder(),
        compressed,
        maxDecodedBytes,
      );
      if (_isCompleteZlibStream(compressed, decoded)) {
        return decoded;
      }
      firstError = const FormatException('Incomplete zlib stream.');
    } on Pob2ShareCodeLimitException {
      rethrow;
    } on Pob2ShareCodeException {
      rethrow;
    } catch (error) {
      firstError = error;
    }
    try {
      final decoded = _decodeWithDecoder(
        gzip.decoder,
        compressed,
        maxDecodedBytes,
      );
      if (_isCompleteGzipStream(compressed, decoded)) {
        return decoded;
      }
      firstError = const FormatException('Incomplete gzip stream.');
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

  bool _isCompleteZlibStream(List<int> compressed, List<int> decoded) {
    if (compressed.length < 6) {
      return false;
    }
    final cmf = compressed[0];
    final flg = compressed[1];
    if ((cmf & 0x0f) != 8 || ((cmf << 8) | flg) % 31 != 0) {
      return false;
    }
    if ((flg & 0x20) != 0) {
      return false;
    }
    final expectedAdler = _adler32(decoded);
    var candidates = 0;
    for (var end = 6; end <= compressed.length; end += 1) {
      final offset = end - 4;
      final trailer =
          (compressed[offset] << 24) |
          (compressed[offset + 1] << 16) |
          (compressed[offset + 2] << 8) |
          compressed[offset + 3];
      if (trailer != expectedAdler) {
        continue;
      }
      candidates += 1;
      if (candidates > 64) {
        return false;
      }
      final List<int> candidateDecoded;
      try {
        candidateDecoded = _decodeWithDecoder(
          ZLibDecoder(),
          compressed.sublist(0, end),
          maxDecodedBytes,
        );
      } catch (_) {
        continue;
      }
      if (_sameBytes(candidateDecoded, decoded)) {
        return end == compressed.length;
      }
    }
    return false;
  }

  bool _isCompleteGzipStream(List<int> compressed, List<int> decoded) {
    if (compressed.length < 18) {
      return false;
    }
    if (compressed[0] != 0x1f ||
        compressed[1] != 0x8b ||
        compressed[2] != 8 ||
        (compressed[3] & 0xe0) != 0) {
      return false;
    }
    final expectedCrc = _crc32(decoded);
    final expectedSize = decoded.length & 0xffffffff;
    var candidates = 0;
    for (var end = 18; end <= compressed.length; end += 1) {
      final offset = end - 8;
      final crc =
          compressed[offset] |
          (compressed[offset + 1] << 8) |
          (compressed[offset + 2] << 16) |
          (compressed[offset + 3] << 24);
      final size =
          compressed[offset + 4] |
          (compressed[offset + 5] << 8) |
          (compressed[offset + 6] << 16) |
          (compressed[offset + 7] << 24);
      if (crc != expectedCrc || size != expectedSize) {
        continue;
      }
      candidates += 1;
      if (candidates > 64) {
        return false;
      }
      final List<int> candidateDecoded;
      try {
        candidateDecoded = _decodeWithDecoder(
          gzip.decoder,
          compressed.sublist(0, end),
          maxDecodedBytes,
        );
      } catch (_) {
        continue;
      }
      if (_sameBytes(candidateDecoded, decoded)) {
        return end == compressed.length;
      }
    }
    return false;
  }

  bool _sameBytes(List<int> left, List<int> right) {
    if (left.length != right.length) {
      return false;
    }
    for (var index = 0; index < left.length; index += 1) {
      if (left[index] != right[index]) {
        return false;
      }
    }
    return true;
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

int _adler32(List<int> data) {
  var a = 1;
  var b = 0;
  for (final byte in data) {
    a += byte;
    if (a >= 65521) {
      a -= 65521;
    }
    b += a;
    if (b >= 65521) {
      b -= 65521;
    }
  }
  return ((b << 16) | a) & 0xffffffff;
}

final List<int> _crc32Table = List<int>.unmodifiable(
  List<int>.generate(256, (index) {
    var value = index;
    for (var bit = 0; bit < 8; bit += 1) {
      value = (value & 1) != 0 ? 0xedb88320 ^ (value >> 1) : value >> 1;
    }
    return value & 0xffffffff;
  }),
);

int _crc32(List<int> data) {
  var crc = 0xffffffff;
  for (final byte in data) {
    crc = _crc32Table[(crc ^ byte) & 0xff] ^ (crc >> 8);
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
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
