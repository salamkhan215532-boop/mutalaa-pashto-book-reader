import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'book_content.dart';

const _nativeChannel = MethodChannel('org.pashto.reader/native');
final _messengerKey = GlobalKey<ScaffoldMessengerState>();

void main() {
  runApp(const MutalaaApp());
}

class MutalaaApp extends StatefulWidget {
  const MutalaaApp({super.key});

  @override
  State<MutalaaApp> createState() => _MutalaaAppState();
}

class _MutalaaAppState extends State<MutalaaApp> {
  BookContent? _book;
  String? _startupError;
  Timer? _saveTimer;
  bool _darkMode = false;
  double _fontSize = 21;
  int _lastLine = 83;
  List<int> _bookmarks = [];

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final book = BookContent.fromText(
        await rootBundle.loadString(BookContent.assetPath),
      );
      var darkMode = false;
      var fontSize = 21.0;
      var lastLine = book.bodyStartLine;
      var bookmarks = <int>[];
      String? storageError;
      try {
        final stored = await _loadPreferences();
        darkMode = stored['darkMode'] is bool
            ? stored['darkMode']! as bool
            : false;
        fontSize = stored['fontSize'] is num
            ? (stored['fontSize']! as num).toDouble().clamp(16, 32).toDouble()
            : 21;
        lastLine = stored['lastLine'] is int
            ? stored['lastLine']! as int
            : book.bodyStartLine;
        final storedBookmarks = stored['bookmarks'];
        if (storedBookmarks is List) {
          bookmarks = storedBookmarks.whereType<int>().toSet().toList()..sort();
        }
      } on PlatformException catch (error) {
        storageError = error.message ?? error.code;
      } on FormatException catch (error) {
        storageError = error.message;
      }

      if (!mounted) return;
      setState(() {
        _book = book;
        _darkMode = darkMode;
        _fontSize = fontSize;
        _lastLine = lastLine.clamp(0, book.lines.length - 1).toInt();
        _bookmarks = bookmarks
            .where((line) => line >= 0 && line < book.lines.length)
            .toList();
      });
      if (storageError != null) {
        _showMessage('د مطالعې د تنظیماتو لوستل ناکام شول: $storageError');
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _startupError = error.message);
    } on PlatformException catch (error) {
      if (mounted) setState(() => _startupError = error.message ?? error.code);
    }
  }

  Future<Map<String, dynamic>> _loadPreferences() async {
    final encoded = await _nativeChannel.invokeMethod<String>('loadState');
    if (encoded == null || encoded.isEmpty) return {};
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved reader settings are invalid.');
    }
    return decoded;
  }

  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), () async {
      try {
        await _nativeChannel.invokeMethod<void>(
          'saveState',
          jsonEncode({
            'darkMode': _darkMode,
            'fontSize': _fontSize,
            'lastLine': _lastLine,
            'bookmarks': _bookmarks,
          }),
        );
      } on PlatformException catch (error) {
        _showMessage(
          'د مطالعې د تنظیماتو خوندي کول ناکام شول: ${error.message ?? error.code}',
        );
      }
    });
  }

  void _showMessage(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(message)),
      );
    });
  }

  void _setDarkMode(bool value) {
    setState(() => _darkMode = value);
    _saveSoon();
  }

  void _setFontSize(double value) {
    setState(() => _fontSize = value);
    _saveSoon();
  }

  void _setLastLine(int value) {
    if (_lastLine == value) return;
    setState(() => _lastLine = value);
    _saveSoon();
  }

  void _toggleBookmark(int line) {
    setState(() {
      if (_bookmarks.contains(line)) {
        _bookmarks.remove(line);
      } else {
        _bookmarks.add(line);
        _bookmarks.sort();
      }
    });
    _saveSoon();
  }

  void _openReader(int startLine) {
    final book = _book;
    if (book == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          book: book,
          initialLine: startLine,
          darkMode: _darkMode,
          fontSize: _fontSize,
          bookmarks: _bookmarks,
          onPositionChanged: _setLastLine,
          onBookmarkChanged: _toggleBookmark,
          onDarkModeChanged: _setDarkMode,
          onFontSizeChanged: _setFontSize,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF285B4D),
      brightness: _darkMode ? Brightness.dark : Brightness.light,
    );
    final book = _book;
    return MaterialApp(
      title: 'مطالعه',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      theme: ThemeData(
        colorScheme: colorScheme,
        useMaterial3: true,
        scaffoldBackgroundColor: _darkMode
            ? const Color(0xFF121A17)
            : const Color(0xFFF7F4EC),
        appBarTheme: const AppBarTheme(centerTitle: true),
        cardTheme: CardThemeData(
          elevation: 0,
          color: _darkMode ? const Color(0xFF1C2924) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: book == null
          ? _StartupScreen(error: _startupError)
          : HomeScreen(
              book: book,
              lastLine: _lastLine,
              bookmarks: _bookmarks,
              darkMode: _darkMode,
              onDarkModeChanged: _setDarkMode,
              onOpenReader: _openReader,
            ),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen({required this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: error == null
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'د کتاب پرانیستل ناکام شول:\n$error',
                  textAlign: TextAlign.center,
                ),
              ),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.book,
    required this.lastLine,
    required this.bookmarks,
    required this.darkMode,
    required this.onDarkModeChanged,
    required this.onOpenReader,
    super.key,
  });

  final BookContent book;
  final int lastLine;
  final List<int> bookmarks;
  final bool darkMode;
  final ValueChanged<bool> onDarkModeChanged;
  final ValueChanged<int> onOpenReader;

  Future<void> _openContents(BuildContext context) async {
    final selectedLine = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => ContentsScreen(book: book),
      ),
    );

    if (selectedLine != null) {
      onOpenReader(selectedLine);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentChapter =
        book.chapters[book.chapterIndexAt(lastLine)];

    return Scaffold(
      appBar: AppBar(
        title: const Text('مطالعه'),
        actions: [
          IconButton(
            tooltip: darkMode ? 'رڼا بڼه' : 'تیاره بڼه',
            onPressed: () => onDarkModeChanged(!darkMode),
            icon: Icon(
              darkMode
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
          ),
          IconButton(
            tooltip: 'اپلیکیشن بندول',
            onPressed: SystemNavigator.pop,
            icon: const Icon(Icons.exit_to_app_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        children: [
          // د کتاب اصلي پېژندپاڼه
          Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color(0xFF164B3D),
                  Color(0xFF39735D),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF164B3D)
                      .withValues(alpha: 0.20),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.menu_book_rounded,
                  size: 62,
                  color: Color(0xFFE6C47B),
                ),
                const SizedBox(height: 18),
                const Text(
                  'د مطالعې اهميت او طريقه',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    height: 1.7,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'مؤلف: مولانا محمد اسحاق ملاخیل',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFE8EEE8),
                    fontSize: 17,
                    height: 1.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'د مطالعې، تکرار او وخت د ارزښت په اړه',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFE8EEE8),
                    fontSize: 16,
                    height: 1.8,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // د کتاب فهرست
          FilledButton.icon(
            onPressed: () => _openContents(context),
            icon: const Icon(
              Icons.format_list_bulleted_rounded,
            ),
            label: const Text('د فهرست پرانستل'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // دوامداره مطالعه
          OutlinedButton.icon(
            onPressed: () => onOpenReader(lastLine),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              'مطالعه روانه کړئ: ${currentChapter.title}',
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
          ),

          // د مطالعې نښه شوی ځای
          if (bookmarks.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.bookmark_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('نښه شوی ځای'),
                subtitle: Text(
                  book.lines[bookmarks.first],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(
                  Icons.chevron_left_rounded,
                ),
                onTap: () => onOpenReader(bookmarks.first),
              ),
            ),
          ],

          const SizedBox(height: 22),

          // د کتاب سريزه
          Text(
            'سريزه',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final line in book.introductionLines)
                    if (line.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: 14,
                        ),
                        child: SelectableText(
                          line,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 18,
                            height: 1.9,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // د کتاب د چمتو کوونکو معلومات
          Text(
            'د کتاب په اړه',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: const [
                  _BookInfoRow(
                    icon: Icons.person_rounded,
                    title: 'مؤلف',
                    value: 'مولانا محمد اسحاق ملاخیل',
                  ),
                  Divider(height: 24),
                  _BookInfoRow(
                    icon: Icons.fact_check_rounded,
                    title: 'نظرثاني',
                    value: 'مفتي رحیم الله احمدي',
                  ),
                  Divider(height: 24),
                  _BookInfoRow(
                    icon: Icons.account_balance_rounded,
                    title: 'ناشر',
                    value: 'جامعه تعلیم الاسلام، مارکو، ننګرهار',
                  ),
                  Divider(height: 24),
                  _BookInfoRow(
                    icon: Icons.design_services_rounded,
                    title: 'ډیزاینر',
                    value: 'رحیم الله احمدي',
                  ),
                  Divider(height: 24),
                  _BookInfoRow(
                    icon: Icons.phone_rounded,
                    title: 'د اړیکې شمېره',
                    value: '0775256211',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookInfoRow extends StatelessWidget {
  const _BookInfoRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: theme.colorScheme.primary,
          size: 23,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                textAlign: TextAlign.right,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
class ContentsScreen extends StatelessWidget {
  const ContentsScreen({required this.book, super.key});

  final BookContent book;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('فهرست')),
      body: ListView.separated(
        itemCount: book.chapters.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, indent: 18, endIndent: 18),
        itemBuilder: (context, index) {
          final chapter = book.chapters[index];
          return ListTile(
            title: Text(chapter.title, style: const TextStyle(height: 1.7)),
            trailing: Text('${chapter.page}'),
            onTap: () => Navigator.of(context).pop(chapter.startLine),
          );
        },
      ),
    );
  }
}

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    required this.book,
    required this.initialLine,
    required this.darkMode,
    required this.fontSize,
    required this.bookmarks,
    required this.onPositionChanged,
    required this.onBookmarkChanged,
    required this.onDarkModeChanged,
    required this.onFontSizeChanged,
    super.key,
  });

  final BookContent book;
  final int initialLine;
  final bool darkMode;
  final double fontSize;
  final List<int> bookmarks;
  final ValueChanged<int> onPositionChanged;
  final ValueChanged<int> onBookmarkChanged;
  final ValueChanged<bool> onDarkModeChanged;
  final ValueChanged<double> onFontSizeChanged;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final ScrollController _scrollController = ScrollController();
  List<double> _itemHeights = [];
  List<double> _itemOffsets = [];
  double _measuredWidth = 0;
  double _measuredFontSize = 0;
  int _currentLine = 0;
  String _selectedText = '';
  bool _initialJumpDone = false;

  @override
  void initState() {
    super.initState();
    _currentLine = widget.initialLine;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _measureItems(double width) {
    if (_measuredWidth == width && _measuredFontSize == widget.fontSize) return;
    _measuredWidth = width;
    _measuredFontSize = widget.fontSize;
    final style = TextStyle(fontSize: widget.fontSize, height: 1.85);
    final textWidth = math.max(80.0, width - 76).toDouble();
    final heights = <double>[];
    final offsets = <double>[];
    var offset = 0.0;
    for (final line in widget.book.lines) {
      offsets.add(offset);
      if (line.isEmpty) {
        heights.add(22);
        offset += 22;
        continue;
      }
      final painter = TextPainter(
        text: TextSpan(text: line, style: style),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
      )..layout(maxWidth: textWidth);
      final height = math.max(48.0, painter.height).toDouble() + 24;
      heights.add(height);
      offset += height;
    }
    _itemHeights = heights;
    _itemOffsets = offsets;
  }

  void _jumpTo(int line, {bool animate = true}) {
    if (_itemOffsets.isEmpty || !_scrollController.hasClients) return;
    final index = line.clamp(0, widget.book.lines.length - 1).toInt();
    final position = _scrollController.position;
    final offset = (_itemOffsets[index] - 16)
        .clamp(0.0, position.maxScrollExtent)
        .toDouble();
    if (animate) {
      _scrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(offset);
    }
    _setCurrentLine(index);
  }

  void _setCurrentLine(int line) {
    if (_currentLine == line) return;
    setState(() => _currentLine = line);
    widget.onPositionChanged(line);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is! ScrollUpdateNotification || _itemOffsets.isEmpty)
      return false;
    final offset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    var low = 0;
    var high = _itemOffsets.length - 1;
    var current = 0;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (_itemOffsets[middle] <= offset + 24) {
        current = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    _setCurrentLine(current);
    return false;
  }

  Future<void> _openSearch() async {
    final selectedLine = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => SearchScreen(
          book: widget.book,
          initialChapterIndex: widget.book.chapterIndexAt(_currentLine),
        ),
      ),
    );
    if (selectedLine != null && mounted) _jumpTo(selectedLine);
  }

  Future<void> _changeFontSize() async {
    var value = widget.fontSize;
    final updated = await showDialog<double>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('د لیک اندازه'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${value.round()}'),
              Slider(
                value: value,
                min: 16,
                max: 32,
                divisions: 8,
                label: value.round().toString(),
                onChanged: (next) => setDialogState(() => value = next),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('لغوه'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, value),
              child: const Text('خوندي کول'),
            ),
          ],
        ),
      ),
    );
    if (updated != null) {
      widget.onFontSizeChanged(updated);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _jumpTo(_currentLine, animate: false),
      );
    }
  }

  Future<void> _processSelectedText({required bool save}) async {
    if (_selectedText.trim().isEmpty) return;
    try {
      final image = await _makeQuoteImage(_selectedText);
      await _nativeChannel
          .invokeMethod<void>(save ? 'saveImage' : 'shareImage', {
            'bytes': image,
            'fileName': 'mutalaa-${DateTime.now().millisecondsSinceEpoch}.png',
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              save
                  ? 'انځور ګالري ته خوندي شو.'
                  : 'د انځور شریکولو مېنو پرانیستل شو.',
            ),
          ),
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'د انځور کار بشپړ نه شو: ${error.message ?? error.code}',
            ),
          ),
        );
      }
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<Uint8List> _makeQuoteImage(String quote) async {
    const width = 1080.0;
    const horizontal = 76.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    TextPainter makePainter(
      String text,
      double size,
      Color color, {
      FontWeight weight = FontWeight.normal,
    }) {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: size,
            color: color,
            height: 1.8,
            fontWeight: weight,
          ),
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
      )..layout(maxWidth: width - horizontal * 2);
    }

    final title = makePainter(
      'د مطالعې اهميت او طريقه',
      34,
      const Color(0xFF285B4D),
      weight: FontWeight.bold,
    );
    final quotePainter = makePainter(quote, 38, const Color(0xFF17231E));
    final author = makePainter(
      'د Word فایل د مؤلف معلومات: kamal',
      25,
      const Color(0xFF567267),
    );
    final height =
        (72 + title.height + 40 + quotePainter.height + 44 + author.height + 72)
            .ceil();

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, 10000),
      Paint()..color = const Color(0xFFF7F3E9),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, 16),
      Paint()..color = const Color(0xFF285B4D),
    );
    var top = 72.0;
    title.paint(canvas, Offset(horizontal, top));
    top += title.height + 40;
    quotePainter.paint(canvas, Offset(horizontal, top));
    top += quotePainter.height + 44;
    author.paint(canvas, Offset(horizontal, top));

    final image = await recorder.endRecording().toImage(width.toInt(), height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw StateError('د انځور جوړول ناکام شول.');
    return data.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final chapterIndex = widget.book.chapterIndexAt(_currentLine);
    final currentChapter = widget.book.chapters[chapterIndex];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          currentChapter.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'لټون',
            onPressed: _openSearch,
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'د لیک اندازه',
            onPressed: _changeFontSize,
            icon: const Icon(Icons.format_size_rounded),
          ),
          IconButton(
            tooltip: widget.bookmarks.contains(_currentLine)
                ? 'نښه لرې کول'
                : 'نښه کول',
            onPressed: () => widget.onBookmarkChanged(_currentLine),
            icon: Icon(
              widget.bookmarks.contains(_currentLine)
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_add_outlined,
            ),
          ),
          Builder(
            builder: (context) => IconButton(
              tooltip: 'مینو',
              onPressed: () => Scaffold.of(context).openDrawer(),
              icon: const Icon(Icons.menu_rounded),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              const ListTile(
                leading: Icon(Icons.menu_book_rounded),
                title: Text('د کتاب فهرست'),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.book.chapters.length,
                  itemBuilder: (context, index) {
                    final chapter = widget.book.chapters[index];
                    return ListTile(
                      selected: index == chapterIndex,
                      title: Text(
                        chapter.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text('${chapter.page}'),
                      onTap: () {
                        Navigator.pop(context);
                        _jumpTo(chapter.startLine);
                      },
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('تیاره بڼه'),
                value: widget.darkMode,
                onChanged: widget.onDarkModeChanged,
                secondary: const Icon(Icons.dark_mode_rounded),
              ),
              const ListTile(
                leading: const Icon(Icons.exit_to_app_rounded),
                title: const Text('اپلیکیشن بندول'),
                onTap: SystemNavigator.pop,
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            _measureItems(constraints.maxWidth);
            if (!_initialJumpDone) {
              _initialJumpDone = true;
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _jumpTo(widget.initialLine, animate: false),
              );
            }
            final style = TextStyle(fontSize: widget.fontSize, height: 1.85);
            return NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: ListView.builder(
                controller: _scrollController,
                itemCount: widget.book.lines.length,
                itemExtentBuilder: (index, _) => _itemHeights[index],
                itemBuilder: (context, index) {
                  final line = widget.book.lines[index];
                  if (line.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      14,
                      12,
                      8,
                      12,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: SelectableText(
                            line,
                            textAlign: TextAlign.right,
                            style: style,
                            onSelectionChanged: (selection, _) {
                              if (!selection.isValid || selection.isCollapsed) {
                                if (_selectedText.isNotEmpty)
                                  setState(() => _selectedText = '');
                                return;
                              }
                              final selected = line.substring(
                                selection.start,
                                selection.end,
                              );
                              if (selected != _selectedText)
                                setState(() => _selectedText = selected);
                            },
                          ),
                        ),
                        IconButton(
                          tooltip: 'دا پاراګراف کاپي کول',
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: line));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('پاراګراف کاپي شو.'),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.copy_rounded, size: 20),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: _selectedText.trim().isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ټاکل شوې عبارت: ${_selectedText.length} توري',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'د عبارت انځور شریکول',
                      onPressed: () => _processSelectedText(save: false),
                      icon: const Icon(Icons.share_rounded),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'انځور ګالري ته خوندي کول',
                      onPressed: () => _processSelectedText(save: true),
                      icon: const Icon(Icons.download_rounded),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    required this.book,
    required this.initialChapterIndex,
    super.key,
  });

  final BookContent book;
  final int initialChapterIndex;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    required this.book,
    required this.initialChapterIndex,
    super.key,
  });

  final BookContent book;
  final int initialChapterIndex;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _queryController =
      TextEditingController();

  int? _chapterIndex;

  @override
  void initState() {
    super.initState();

    _chapterIndex = widget.initialChapterIndex;
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  // د لټون پایلې
  List<int> get _results {
    final query = BookContent.normalizeForSearch(
      _queryController.text,
    );

    if (query.isEmpty) {
      return [];
    }

    final int start;
    final int end;

    if (_chapterIndex == null) {
      start = 0;
      end = widget.book.lines.length;
    } else {
      final chapterIndex = _chapterIndex!;

      if (chapterIndex < 0 ||
          chapterIndex >= widget.book.chapters.length) {
        return [];
      }

      start = widget.book.chapters[chapterIndex].startLine;
      end = widget.book.endLineForChapter(chapterIndex);
    }

    final matches = <int>[];

    for (var index = start; index < end; index++) {
      final normalizedLine =
          BookContent.normalizeForSearch(
        widget.book.lines[index],
      );

      if (normalizedLine.contains(query)) {
        matches.add(index);
      }
    }

    return matches;
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final hasQuery =
        _queryController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('په کتاب کې لټون'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              8,
              16,
              10,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _queryController,
                  autofocus: true,
                  textDirection: TextDirection.rtl,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'د لټون ټکی ولیکئ',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'پاکول',
                      onPressed: () {
                        _queryController.clear();
                        setState(() {});
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                      ),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) {
                    setState(() {});
                  },
                ),

                const SizedBox(height: 10),

                DropdownButtonFormField<int?>(
                  initialValue: _chapterIndex,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'د لټون ځای',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('ټول کتاب'),
                    ),
                    for (
                      var index = 0;
                      index < widget.book.chapters.length;
                      index++
                    )
                      DropdownMenuItem<int?>(
                        value: index,
                        child: Text(
                          widget.book.chapters[index].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _chapterIndex = value;
                    });
                  },
                ),
              ],
            ),
          ),

          // د موندل شويو پايلو شمېر
          if (hasQuery)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'موندل شوي پایلې: ${results.length}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context)
                        .colorScheme.primary,
                  ),
                ),
              ),
            ),

          // د لټون پايلې
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Text(
                      hasQuery
                          ? 'پایله ونه موندل شوه.'
                          : 'د لټون ټکی ولیکئ.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    itemCount: results.length,
                    separatorBuilder: (_, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final lineIndex = results[index];

                      final chapterIndex =
                          widget.book.chapterIndexAt(
                        lineIndex,
                      );

                      final chapter =
                          widget.book.chapters[chapterIndex];

                      return ListTile(
                        leading: const Icon(
                          Icons.menu_book_rounded,
                        ),
                        title: Text(
                          widget.book.lines[lineIndex],
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            height: 1.8,
                          ),
                        ),
                        subtitle: Text(
                          chapter.title,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                        ),
                        trailing: const Icon(
                          Icons.chevron_left_rounded,
                        ),
                        onTap: () {
                          Navigator.of(context).pop(
                            lineIndex,
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
