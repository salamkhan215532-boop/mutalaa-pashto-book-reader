import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PdfReaderScreen extends StatefulWidget {
  const PdfReaderScreen({
    super.key,
    this.initialPage = 1,
    this.resumeLastPage = true,
  });

  final int initialPage;
  final bool resumeLastPage;

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  static const String _lastPageKey = 'mutalaa_pdf_last_page';
  static const String _bookmarksKey = 'mutalaa_pdf_bookmarks';

  static const int _expectedPages = 170;

  PdfControllerPinch? _controller;

  int _currentPage = 1;
  int _totalPages = _expectedPages;

  List<int> _bookmarks = [];

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializeReader();
  }

  // د PDF لوستونکي پیلول
  Future<void> _initializeReader() async {
    try {
      final preferences = await SharedPreferences.getInstance();

      // د وروستۍ پاڼې پرانیستل یوازې هغه وخت چې resumeLastPage فعال وي.
      final savedPage = widget.resumeLastPage
          ? preferences.getInt(_lastPageKey) ?? widget.initialPage
          : widget.initialPage;

      final savedBookmarks =
          preferences.getStringList(_bookmarksKey) ?? [];

      _currentPage = savedPage.clamp(1, _expectedPages).toInt();

      _bookmarks = savedBookmarks
          .map((value) => int.tryParse(value))
          .whereType<int>()
          .where(
            (page) => page >= 1 && page <= _expectedPages,
          )
          .toSet()
          .toList()
        ..sort();

      final controller = PdfControllerPinch(
        document: PdfDocument.openAsset(
          'assets/books/mutalea.pdf',
        ),
        initialPage: _currentPage,
      );

      if (!mounted) {
        controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  // د وروستۍ لوستل شوې پاڼې خوندي کول
  Future<void> _savePage(int page) async {
    final safePage = page.clamp(1, _totalPages).toInt();

    _currentPage = safePage;

    final preferences = await SharedPreferences.getInstance();

    await preferences.setInt(_lastPageKey, safePage);
  }

  // د نښه شویو پاڼو خوندي کول
  Future<void> _saveBookmarks() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setStringList(
      _bookmarksKey,
      _bookmarks.map((page) => page.toString()).toList(),
    );
  }

  // د پاڼې بدلون
  void _onPageChanged(int page) {
    if (!mounted) return;

    setState(() {
      _currentPage = page.clamp(1, _totalPages).toInt();
    });

    _savePage(page);
  }

  // د پاڼې نښه کول یا لرې کول
  Future<void> _toggleBookmark() async {
    final page = _currentPage;
    final isMarked = _bookmarks.contains(page);

    setState(() {
      if (isMarked) {
        _bookmarks.remove(page);
      } else {
        _bookmarks.add(page);
        _bookmarks.sort();
      }
    });

    await _saveBookmarks();

    if (!mounted) return;

    _showMessage(
      isMarked
          ? 'د پاڼې نښه لرې شوه.'
          : 'پاڼه په نښه شوه.',
    );
  }

  // ټاکلې پاڼې ته تلل
  void _goToPage(int page) {
    if (page < 1 || page > _totalPages) return;

    _controller?.jumpToPage(page);

    _onPageChanged(page);
  }

  // د پاڼې شمېرې لیکلو کړکۍ
  Future<void> _showPageDialog() async {
    final textController = TextEditingController();

    final page = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('پاڼې ته تلل'),
        content: TextField(
          controller: textController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'د پاڼې شمېره ولیکئ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('لغوه'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(textController.text);
              Navigator.pop(context, value);
            },
            child: const Text('تلل'),
          ),
        ],
      ),
    );

    textController.dispose();

    if (!mounted || page == null) return;

    if (page < 1 || page > _totalPages) {
      _showMessage('د پاڼې شمېره سمه نه ده.');
      return;
    }

    _goToPage(page);
  }

  // پیغام ښودل
  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // د نښه شویو پاڼو لېست
  void _showBookmarks() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 350,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'نښه‌ځایونه',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _bookmarks.isEmpty
                    ? const Center(
                        child: Text(
                          'تر اوسه کومه پاڼه نه ده نښه شوې.',
                        ),
                      )
                    : ListView.builder(
                        itemCount: _bookmarks.length,
                        itemBuilder: (context, index) {
                          final page = _bookmarks[index];

                          return ListTile(
                            leading: const Icon(
                              Icons.bookmark_rounded,
                            ),
                            title: Text('نښه شوی مخ: $page'),
                            trailing: const Icon(
                              Icons.chevron_left_rounded,
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              _goToPage(page);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(
        title: const Text('د مطالعې اهميت او طريقه'),
        actions: [
          IconButton(
            tooltip: 'نښه‌ځایونه',
            onPressed: _showBookmarks,
            icon: const Icon(Icons.bookmarks_rounded),
          ),
          IconButton(
            tooltip: 'پاڼې ته تلل',
            onPressed: _showPageDialog,
            icon: const Icon(Icons.find_in_page_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'PDF پرانیستل ناکام شول:\n$_error',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : controller == null
                  ? const Center(
                      child: Text('PDF دستیاب نه دی.'),
                    )
                  : PdfViewPinch(
                      controller: controller,
                      scrollDirection: Axis.horizontal,
                      minScale: 1,
                      maxScale: 5,
                      onPageChanged: _onPageChanged,
                      onDocumentLoaded: (document) {
                        if (!mounted) return;

                        final total = document.pagesCount;

                        if (total <= 0) return;

                        setState(() {
                          _totalPages = total;

                          _currentPage = _currentPage
                              .clamp(1, total)
                              .toInt();

                          _bookmarks = _bookmarks
                              .where(
                                (page) => page >= 1 && page <= total,
                              )
                              .toList();
                        });

                        _saveBookmarks();
                      },
                      onDocumentError: (error) {
                        if (!mounted) return;

                        setState(() {
                          _error = error.toString();
                        });
                      },
                    ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton.filledTonal(
                tooltip: 'مخکینۍ پاڼه',
                onPressed: _currentPage > 1
                    ? () => _goToPage(_currentPage - 1)
                    : null,
                icon: const Icon(
                  Icons.chevron_right_rounded,
                ),
              ),
              TextButton(
                onPressed: _showPageDialog,
                child: Text(
                  '$_currentPage / $_totalPages',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'راتلونکې پاڼه',
                onPressed: _currentPage < _totalPages
                    ? () => _goToPage(_currentPage + 1)
                    : null,
                icon: const Icon(
                  Icons.chevron_left_rounded,
                ),
              ),
              IconButton(
                tooltip: _bookmarks.contains(_currentPage)
                    ? 'نښه لرې کول'
                    : 'نښه کول',
                onPressed: _toggleBookmark,
                icon: Icon(
                  _bookmarks.contains(_currentPage)
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_add_outlined,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
