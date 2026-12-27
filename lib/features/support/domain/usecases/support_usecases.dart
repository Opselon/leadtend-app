/// Minimal, safe markdown-to-plain-text for legal documents: headings and
/// bullets become readable lines; no HTML is ever rendered.
List<String> legalPlainLines(String markdown) {
  final lines = <String>[];
  for (final raw in markdown.split('\n')) {
    var line = raw.trim();
    if (line.isEmpty) {
      if (lines.isNotEmpty && lines.last.isNotEmpty) lines.add('');
      continue;
    }
    line = line
        .replaceAll(RegExp(r'^#{1,6}\s*'), '')
        .replaceAll(RegExp(r'^[-*]\s+'), '• ')
        .replaceAll('**', '')
        .replaceAll('__', '')
        .replaceAll('`', '');
    // [text](url) -> text (url)
    line = line.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
      (m) => '${m[1]} (${m[2]})',
    );
    lines.add(line);
  }
  while (lines.isNotEmpty && lines.last.isEmpty) {
    lines.removeLast();
  }
  return lines;
}
