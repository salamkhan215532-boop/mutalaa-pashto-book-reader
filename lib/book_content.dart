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

  /// د کتاب د متن اصلي فایل
  static const String assetPath = 'assets/books/book.txt';

  /// د کتاب ټولې کرښې
  final List<String> lines;

  /// د کتاب د فهرست فصلونه
  final List<BookChapter> chapters;

  /// د کتاب د اصلي متن د پیل کرښه
  final int bodyStartLine;

  // --------------------------------------------------
  // د لټون متن پاکول
  // --------------------------------------------------

  /// د عربي او پښتو متن اعراب لرې کوي.
  ///
  /// زبر، زیر، پېښ، تنوین، سکون، تشدید
  /// او نور قرآني حرکات د لټون پر مهال له پامه غورځوي.
  ///
  /// د کتاب اصلي متن نه بدلوي.
  static String normalizeForSearch(String value) {
    return value
        .replaceAll(
          RegExp(
            r'[\u0610-\u061A'
            r'\u064B-\u065F'
            r'\u0670'
            r'\u06D6-\u06ED'
            r'\u08D3-\u08FF]',
          ),
          '',
        )
        .replaceAll('\u0640', '')
        .replaceAll(
          RegExp(r'[\u200E\u200F\u202A-\u202E\u2066-\u2069]'),
          '',
        )
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  // --------------------------------------------------
  // د کتاب متن لوستل او فهرست جوړول
  // --------------------------------------------------

  factory BookContent.fromText(String source) {
    if (source.trim().isEmpty) {
      throw const FormatException(
        'د کتاب متن تش دی.',
      );
    }

    // د Windows او نورو متنونو کرښې یو شان کول.
    final lines = source
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceFirst('\uFEFF', '')
        .split('\n');

    // یوازې د فایل په پای کې د اضافي newline کرښه لرې کول.
    // نورې تشې کرښې د کتاب د اصلي متن برخه ګڼل کېږي.
    if (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }

    // د فهرست د پیل موندل.
    final contentsStart = lines.indexWhere(
      (line) => _normalizeHeading(line) == 'فهرست',
    );

    if (contentsStart < 0) {
      throw const FormatException(
        'د کتاب فهرست ونه موندل شو.',
      );
    }

    // د اصلي متن د سریزې موندل.
    final bodyStart = lines.indexWhere(
      (line) => _normalizeHeading(line) == 'سريزه',
      contentsStart + 1,
    );

    if (bodyStart < 0) {
      throw const FormatException(
        'د کتاب اصلي سریزه ونه موندل شوه.',
      );
    }

    final chapters = <BookChapter>[];

    // د فهرست هره کرښه لوستل.
    // د سرلیک او پاڼې شمېره د Tab له لارې جلا کېږي.
    var searchFromLine = bodyStart;

    for (final line in lines.sublist(
      contentsStart + 1,
      bodyStart,
    )) {
      final tabIndex = line.lastIndexOf('\t');

      if (tabIndex < 0) {
        continue;
      }

      final title = line.substring(0, tabIndex).trim();

      final pageText = line.substring(tabIndex + 1).trim();

      final page = int.tryParse(pageText);

      // تش سرلیک یا ناسمه پاڼه له فهرست څخه نه اخلو.
      if (title.isEmpty || page == null || page < 0) {
        continue;
      }

      final normalizedTitle = _normalizeHeading(title);

      if (normalizedTitle.isEmpty) {
        continue;
      }

      // سرلیک د اصلي متن په ترتیب کې لټول.
      // د پخواني سرلیک له کرښې وروسته لټون کېږي،
      // څو تکراري سرلیکونه له یو بل سره ګډ نه شي.
      final startLine = _findHeading(
        lines,
        normalizedTitle,
        searchFromLine,
      );

      if (startLine < 0) {
        throw FormatException(
          'د فهرست دا سرلیک په اصلي متن کې ونه موندل شو: $title',
        );
      }

      chapters.add(
        BookChapter(
          title: title,
          page: page,
          startLine: startLine,
        ),
      );

      searchFromLine = startLine + 1;
    }

    if (chapters.isEmpty) {
      throw const FormatException(
        'د کتاب په فهرست کې معتبر فصلونه ونه موندل شول.',
      );
    }

    // د فصلونو ترتیب باید د کتاب د اصلي متن له ترتیب سره برابر وي.
    for (var i = 1; i < chapters.length; i++) {
      if (chapters[i].startLine <= chapters[i - 1].startLine) {
        throw const FormatException(
          'د کتاب د فهرست د فصلونو ترتیب سم نه دی.',
        );
      }
    }

    return BookContent._(
      lines: List<String>.unmodifiable(lines),
      chapters: List<BookChapter>.unmodifiable(chapters),
      bodyStartLine: bodyStart,
    );
  }

  // --------------------------------------------------
  // د سرلیکونو د موندلو مرستندویه فنکشنونه
  // --------------------------------------------------

  static String _normalizeHeading(String value) {
    return normalizeForSearch(value);
  }

  static int _findHeading(
    List<String> lines,
    String normalizedTitle,
    int startFrom,
  ) {
    final safeStart = startFrom.clamp(0, lines.length).toInt();

    for (var i = safeStart; i < lines.length; i++) {
      final normalizedLine = _normalizeHeading(lines[i]);

      if (normalizedLine == normalizedTitle) {
        return i;
      }
    }

    return -1;
  }

  // --------------------------------------------------
  // د فصل پای موندل
  // --------------------------------------------------

  int endLineForChapter(int chapterIndex) {
    if (chapterIndex < 0 || chapterIndex >= chapters.length) {
      throw RangeError.index(
        chapterIndex,
        chapters,
        'chapterIndex',
      );
    }

    if (chapterIndex + 1 < chapters.length) {
      return chapters[chapterIndex + 1].startLine;
    }

    return lines.length;
  }

  // --------------------------------------------------
  // معلومول چې اوس کوم فصل لوستل کېږي
  // --------------------------------------------------

  int chapterIndexAt(int lineIndex) {
    if (chapters.isEmpty) {
      return 0;
    }

    final safeLine = lineIndex
        .clamp(0, lines.length - 1)
        .toInt();

    var low = 0;
    var high = chapters.length - 1;
    var result = 0;

    while (low <= high) {
      final middle = (low + high) ~/ 2;

      if (chapters[middle].startLine <= safeLine) {
        result = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }

    return result;
  }

  // --------------------------------------------------
  // د سریزې متن
  // --------------------------------------------------

  List<String> get introductionLines {
    final firstPartIndex = chapters.indexWhere(
      (chapter) => chapter.title == 'لومړۍ برخه',
    );

    final end = firstPartIndex < 0
        ? chapters.first.startLine
        : chapters[firstPartIndex].startLine;

    return List.unmodifiable(
      lines.sublist(
        bodyStartLine,
        end.clamp(bodyStartLine, lines.length).toInt(),
      ),
    );
  }

  // --------------------------------------------------
  // د لټون لپاره د یوې کرښې برابرول
  // --------------------------------------------------

  bool lineContainsSearchQuery(
    String line,
    String query,
  ) {
    final normalizedLine = normalizeForSearch(line);
    final normalizedQuery = normalizeForSearch(query);

    if (normalizedQuery.isEmpty) {
      return false;
    }

    return normalizedLine.contains(normalizedQuery);
  }
}
