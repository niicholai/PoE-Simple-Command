const Set<String> _supportedGuideMarkupTags = <String>{
  'r',
  'b',
  'i',
  'u',
  's',
  'm',
  'l',
  'red',
  'orange',
  'yellow',
  'green',
  'blue',
  'indigo',
  'violet',
  'black',
  'white',
  'grey',
  'bronze',
  'silver',
  'gold',
  'unique',
};

final RegExp _rgbGuideMarkupTag = RegExp(
  r'^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$',
);

bool _isSupportedGuideMarkupTag(String tag) {
  final normalized = tag.toLowerCase();
  if (_supportedGuideMarkupTags.contains(normalized)) {
    return true;
  }
  final match = _rgbGuideMarkupTag.firstMatch(normalized);
  if (match == null) {
    return false;
  }
  for (var group = 1; group <= 3; group += 1) {
    final value = int.tryParse(match.group(group)!);
    if (value == null || value > 255) {
      return false;
    }
  }
  return true;
}

String renderGuideMarkup(String source) {
  final normalized = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final out = StringBuffer();
  var depth = 0;
  var index = 0;
  while (index < normalized.length) {
    final char = normalized[index];
    if (char == '<') {
      final close = normalized.indexOf('>', index + 1);
      if (close != -1 &&
          close + 1 < normalized.length &&
          normalized[close + 1] == '{' &&
          _isSupportedGuideMarkupTag(normalized.substring(index + 1, close))) {
        depth += 1;
        index = close + 2;
        continue;
      }
      out.write(char);
      index += 1;
      continue;
    }
    if (char == '}' && depth > 0) {
      depth -= 1;
      index += 1;
      continue;
    }
    out.write(char);
    index += 1;
  }
  return out.toString();
}
