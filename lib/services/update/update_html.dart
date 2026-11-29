/// GitHub 发布页的纯文本解析，与网络请求和更新状态分离。
String extractLatestReleaseTag(String html) {
  final routeMatch = RegExp(
    "/releases/tag/([^\"'<>?#]+)",
    caseSensitive: false,
  ).firstMatch(html);
  final tagFromRoute = routeMatch?.group(1)?.trim();
  if (tagFromRoute != null && tagFromRoute.isNotEmpty) {
    return tagFromRoute;
  }
  final titleMatch = RegExp(
    r'<title>\s*Release\s+([^<\s]+)',
    caseSensitive: false,
  ).firstMatch(html);
  final tagFromTitle = titleMatch?.group(1)?.trim();
  if (tagFromTitle != null && tagFromTitle.isNotEmpty) {
    return tagFromTitle;
  }
  throw const FormatException(
    'Unable to determine latest GitHub release tag.',
  );
}

String extractReleaseNotesFromHtml(String html) {
  final bodyMatch = RegExp(
    r'<div[^>]*data-test-selector="body-content"[^>]*class="[^"]*markdown-body[^"]*"[^>]*>([\s\S]*?)</div>',
    caseSensitive: false,
  ).firstMatch(html);
  if (bodyMatch == null) {
    return '';
  }
  var content = bodyMatch.group(1) ?? '';
  content = content.replaceAll(
    RegExp(r'<br\s*/?>', caseSensitive: false),
    '\n',
  );
  content = content.replaceAll(
    RegExp(r'<li[^>]*>', caseSensitive: false),
    '• ',
  );
  content = content.replaceAll(
    RegExp(
      r'</(p|div|h[1-6]|li|tr|table|thead|tbody|ul|ol)>',
      caseSensitive: false,
    ),
    '\n',
  );
  content = content.replaceAll(
    RegExp(r'</t[dh]>', caseSensitive: false),
    '  ',
  );
  content = content.replaceAll(RegExp(r'<[^>]+>'), '');
  content = _decodeHtmlEntities(content);

  final lines = content
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
      .toList();

  final normalizedLines = <String>[];
  var previousBlank = false;
  for (final line in lines) {
    if (line.isEmpty) {
      if (normalizedLines.isEmpty || previousBlank) {
        continue;
      }
      normalizedLines.add('');
      previousBlank = true;
      continue;
    }
    normalizedLines.add(line);
    previousBlank = false;
  }
  return normalizedLines.join('\n').trim();
}

String _decodeHtmlEntities(String input) {
  final numericEntityPattern = RegExp(r'&#(x?[0-9A-Fa-f]+);');
  var result = input.replaceAllMapped(numericEntityPattern, (match) {
    final rawValue = match.group(1);
    if (rawValue == null || rawValue.isEmpty) {
      return match.group(0) ?? '';
    }
    final isHex = rawValue.startsWith('x') || rawValue.startsWith('X');
    final codePoint = int.tryParse(
      isHex ? rawValue.substring(1) : rawValue,
      radix: isHex ? 16 : 10,
    );
    if (codePoint == null) {
      return match.group(0) ?? '';
    }
    return String.fromCharCode(codePoint);
  });

  const replacements = <String, String>{
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
    '&nbsp;': ' ',
  };
  replacements.forEach((entity, value) {
    result = result.replaceAll(entity, value);
  });
  return result;
}
