class BookChapter {
  const BookChapter({
    required this.title,
    required this.page,
    required this.startLine,
  });

  final String title;
  final int page;
  final int startLine;
}

class BookContent {
  BookContent._({
    required this.lines,
    required this.chapters,
    required this.bodyStartLine,
  });

  static const assetPath = 'assets/books/book.txt';

  final List<String> lines;
  final List<BookChapter> chapters;
  final int bodyStartLine;

  /// د عربي او پښتو متن د لټون لپاره د اعرابو لرې کول.
  static String normalizeForSearch(String value) {
    return value
        .replaceAll(
          RegExp(
            r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]',
          ),
          '',
        )
        .replaceAll('\u0640', '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  factory BookContent.fromText(String source) {
    final lines = source.replaceAll('\r\n', '\n').split('\n');

    if (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }

    final contentsStart =
        lines.indexWhere((line) => line.trim() == 'فهرست');

    if (contentsStart < 0) {
      throw const FormatException(
        'The manuscript table of contents was not found.',
      );
    }

    final bodyStart = lines.indexWhere(
      (line) => line.trim() == 'سريزه',
      contentsStart + 1,
    );

    if (bodyStart < 0) {
      throw const FormatException(
        'The manuscript introduction was not found.',
      );
    }

    final chapters = <BookChapter>[];

    for (final line in lines.sublist(contentsStart + 1, bodyStart)) {
      final tabIndex = line.lastIndexOf('\t');

      if (tabIndex < 0) continue;

      final title = line.substring(0, tabIndex).trim();
      final page = int.tryParse(
        line.substring(tabIndex + 1).trim(),
      );

      if (title.isEmpty || page == null) continue;

      final normalizedTitle = _normalize(title);

      final startLine = lines.indexWhere(
        (candidate) => _normalize(candidate) == normalizedTitle,
        bodyStart,
      );

      if (startLine < 0) {
        throw FormatException(
          'Could not locate the contents entry: $title',
        );
      }

      chapters.add(
        BookChapter(
          title: title,
          page: page,
          startLine: startLine,
        ),
      );
    }

    if (chapters.isEmpty) {
      throw const FormatException(
        'The manuscript table of contents is empty.',
      );
    }

    return BookContent._(
      lines: List.unmodifiable(lines),
      chapters: List.unmodifiable(chapters),
      bodyStartLine: bodyStart,
    );
  }

  int endLineForChapter(int chapterIndex) {
    if (chapterIndex + 1 < chapters.length) {
      return chapters[chapterIndex + 1].startLine;
    }

    return lines.length;
  }

  int chapterIndexAt(int lineIndex) {
    var low = 0;
    var high = chapters.length - 1;
    var result = 0;

    while (low <= high) {
      final middle = (low + high) ~/ 2;

      if (chapters[middle].startLine <= lineIndex) {
        result = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }

    return result;
  }

  List<String> get introductionLines {
    final firstPartIndex = chapters.indexWhere(
      (chapter) => chapter.title == 'لومړۍ برخه',
    );

    final end = firstPartIndex < 0
        ? chapters.first.startLine
        : chapters[firstPartIndex].startLine;

    return lines.sublist(bodyStartLine, end);
  }

  static String _normalize(String value) {
    return value.trim().replaceAll(RegExp(r'\s+'), ' ');
  }
}
