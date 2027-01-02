import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'book_content.dart';
import 'pdf_reader_screen.dart';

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

  bool _darkMode = false;

  int _lastLine = 83;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final book = BookContent.fromText(
        await rootBundle.loadString(BookContent.assetPath),
      );

      final preferences = await SharedPreferences.getInstance();

      final darkMode = preferences.getBool('mutalaa_dark_mode') ?? false;

      final lastLine = preferences.getInt('mutalaa_last_line') ??
          book.bodyStartLine;

      if (!mounted) return;

      setState(() {
        _book = book;
        _darkMode = darkMode;
        _lastLine = lastLine
            .clamp(0, book.lines.length - 1)
            .toInt();
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _startupError = error.toString();
      });
    }
  }

  Future<void> _setDarkMode(bool value) async {
    setState(() {
      _darkMode = value;
    });

    final preferences = await SharedPreferences.getInstance();

    await preferences.setBool('mutalaa_dark_mode', value);
  }

  Future<void> _saveLastLine(int value) async {
    final book = _book;

    if (book == null) return;

    final safeLine = value.clamp(0, book.lines.length - 1).toInt();

    setState(() {
      _lastLine = safeLine;
    });

    final preferences = await SharedPreferences.getInstance();

    await preferences.setInt('mutalaa_last_line', safeLine);
  }

  // د PDF لوستونکي پرانیستل
  void _openReader(
    int startLine, {
    bool resume = false,
  }) {
    final book = _book;

    if (book == null) return;

    final safeLine = startLine
        .clamp(0, book.lines.length - 1)
        .toInt();

    final chapterIndex = book.chapterIndexAt(safeLine);

    final initialPage = book.chapters[chapterIndex].page;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(
          initialPage: initialPage,
          resumeLastPage: resume,
        ),
      ),
    );

    _saveLastLine(safeLine);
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
        appBarTheme: const AppBarTheme(
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: _darkMode
              ? const Color(0xFF1C2924)
              : Colors.white,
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
              darkMode: _darkMode,
              onDarkModeChanged: _setDarkMode,
              onOpenReader: _openReader,
            ),
    );
  }
}

// د پیل سکرین
class _StartupScreen extends StatelessWidget {
  const _StartupScreen({
    required this.error,
  });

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

// د کور سکرین
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.book,
    required this.lastLine,
    required this.darkMode,
    required this.onDarkModeChanged,
    required this.onOpenReader,
    super.key,
  });

  final BookContent book;

  final int lastLine;

  final bool darkMode;

  final ValueChanged<bool> onDarkModeChanged;

  final void Function(
    int, {
    bool resume,
  }) onOpenReader;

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
        padding: const EdgeInsets.fromLTRB(
          18,
          10,
          18,
          28,
        ),
        children: [
          // د کتاب پېژندنه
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
                    height: 1.7,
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
              padding: const EdgeInsets.symmetric(
                vertical: 16,
              ),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // د مطالعې دوام
          OutlinedButton.icon(
            onPressed: () {
              onOpenReader(
                lastLine,
                resume: true,
              );
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              'مطالعه روانه کړئ: ${currentChapter.title}',
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                vertical: 15,
              ),
            ),
          ),

          const SizedBox(height: 22),

          // سریزه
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

          // د کتاب معلومات
          Text(
            'د کتاب په اړه',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Card(
            child: Column(
              children: const [
                ListTile(
                  leading: Icon(Icons.person_rounded),
                  title: Text('مؤلف'),
                  subtitle: Text('مولانا محمد اسحاق ملاخیل'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.fact_check_rounded),
                  title: Text('نظرثاني'),
                  subtitle: Text('مفتي رحیم الله احمدي'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.account_balance_rounded),
                  title: Text('ناشر'),
                  subtitle: Text(
                    'جامعه تعلیم الاسلام، مارکو، ننګرهار',
                  ),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.design_services_rounded),
                  title: Text('ډیزاینر'),
                  subtitle: Text('رحیم الله احمدي'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.phone_rounded),
                  title: Text('د اړیکې شمېره'),
                  subtitle: Text('0775256211'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// د کتاب فهرست
class ContentsScreen extends StatelessWidget {
  const ContentsScreen({
    required this.book,
    super.key,
  });

  final BookContent book;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('فهرست'),
      ),
      body: ListView.separated(
        itemCount: book.chapters.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          indent: 18,
          endIndent: 18,
        ),
        itemBuilder: (context, index) {
          final chapter = book.chapters[index];

          return ListTile(
            title: Text(
              chapter.title,
              style: const TextStyle(height: 1.7),
            ),
            trailing: Text('${chapter.page}'),
            onTap: () {
              Navigator.of(context).pop(
                chapter.startLine,
              );
            },
          );
        },
      ),
    );
  }
}
