import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/planner.dart';

const String _fixtureCodePath = 'test/fixtures/pob2_workflow_fixture.sharecode';
const String _fixtureXmlPath = 'test/fixtures/pob2_workflow_fixture.xml';

String _encodeShareCode(String xml, {bool useGzip = false}) {
  final bytes = utf8.encode(xml);
  final compressed = useGzip ? gzip.encode(bytes) : zlib.encode(bytes);
  return base64Url.encode(compressed).replaceAll('=', '');
}

void main() {
  group('PoB2 share code decoder', () {
    test('decodes the matching fixture share code to the same XML', () {
      final expected = File(_fixtureXmlPath).readAsStringSync();
      final code = File(_fixtureCodePath).readAsStringSync();

      final decoded = const Pob2ShareCodeDecoder().decodeXml(code);

      expect(decoded, expected);
    });

    test('accepts zlib, gzip, valid padding, and whitespace', () {
      const xml = '<PathOfBuilding2><Build/></PathOfBuilding2>';
      final zlibCode = _encodeShareCode(xml);
      final gzipCode = _encodeShareCode(xml, useGzip: true);
      final padded = base64.encode(zlib.encode(utf8.encode(xml)));
      final wrapped = '${padded.substring(0, 8)}\n  ${padded.substring(8)}';

      expect(const Pob2ShareCodeDecoder().decodeXml(zlibCode), xml);
      expect(const Pob2ShareCodeDecoder().decodeXml(gzipCode), xml);
      expect(const Pob2ShareCodeDecoder().decodeXml(wrapped), xml);
    });

    test('rejects arbitrary trailing Base64 padding', () {
      const xml = '<PathOfBuilding2><Build/></PathOfBuilding2>';
      final code = _encodeShareCode(xml);
      const decoder = Pob2ShareCodeDecoder();

      expect(
        () => decoder.decodeXml('$code===='),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
      expect(
        () => decoder.decodeXml('$code=AAAA'),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
    });

    test('rejects truncated zlib and gzip streams', () {
      const xml = '<PathOfBuilding2><Build/></PathOfBuilding2>';
      final zlibBytes = zlib.encode(utf8.encode(xml));
      final gzipBytes = gzip.encode(utf8.encode(xml));
      final truncatedZlib = base64Url
          .encode(zlibBytes.sublist(0, zlibBytes.length - 1))
          .replaceAll('=', '');
      final truncatedGzip = base64Url
          .encode(gzipBytes.sublist(0, gzipBytes.length - 1))
          .replaceAll('=', '');
      const decoder = Pob2ShareCodeDecoder();

      expect(
        () => decoder.decodeXml(truncatedZlib),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
      expect(
        () => decoder.decodeXml(truncatedGzip),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
    });

    test('rejects zlib and gzip streams with duplicated trailers', () {
      const xml = '<PathOfBuilding2><Build/></PathOfBuilding2>';
      final zlibBytes = zlib.encode(utf8.encode(xml));
      final gzipBytes = gzip.encode(utf8.encode(xml));
      final duplicatedZlib = base64Url
          .encode(<int>[
            ...zlibBytes,
            ...zlibBytes.sublist(zlibBytes.length - 4),
          ])
          .replaceAll('=', '');
      final duplicatedGzip = base64Url
          .encode(<int>[
            ...gzipBytes,
            ...gzipBytes.sublist(gzipBytes.length - 8),
          ])
          .replaceAll('=', '');
      const decoder = Pob2ShareCodeDecoder();

      expect(
        () => decoder.decodeXml(duplicatedZlib),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
      expect(
        () => decoder.decodeXml(duplicatedGzip),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
    });

    test('rejects empty, link, and malformed input', () {
      const decoder = Pob2ShareCodeDecoder();

      expect(
        () => decoder.decodeXml('   '),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
      expect(
        () => decoder.decodeXml('https://pobb.in/abc123'),
        throwsA(isA<Pob2ShareCodeUnsupportedException>()),
      );
      expect(
        () => decoder.decodeXml('not+a+valid+share+code!'),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
      expect(
        () => decoder.decodeXml('AAAAA'),
        throwsA(isA<Pob2ShareCodeFormatException>()),
      );
    });

    test('enforces input and decoded-output limits', () {
      const xml = '<PathOfBuilding2><Build/></PathOfBuilding2>';
      final code = _encodeShareCode(xml);

      expect(
        () => const Pob2ShareCodeDecoder(maxCodeLength: 4).decodeXml(code),
        throwsA(isA<Pob2ShareCodeLimitException>()),
      );
      expect(
        () => const Pob2ShareCodeDecoder(maxDecodedBytes: 8).decodeXml(code),
        throwsA(isA<Pob2ShareCodeLimitException>()),
      );
    });
  });
}
