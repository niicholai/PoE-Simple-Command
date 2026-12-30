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
          normalized[close + 1] == '{') {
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
