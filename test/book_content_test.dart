import 'package:flutter_test/flutter_test.dart';
import 'package:mutalaa_reader/book_content.dart';

void main() {
  test('table of contents maps the original titles to their body lines', () {
    const source =
        'فهرست\nسريزه\t5\nلومړۍ برخه\t6\nعنوان\t7\n\n'
        'سريزه\nپېژندنه\nلومړۍ برخه\nعنوان\nد کتاب متن\n';

    final book = BookContent.fromText(source);

    expect(book.chapters.map((chapter) => chapter.title), [
      'سريزه',
      'لومړۍ برخه',
      'عنوان',
    ]);
    expect(book.chapters.map((chapter) => chapter.startLine), [5, 7, 8]);
    expect(book.endLineForChapter(1), 8);
    expect(book.chapterIndexAt(8), 2);
  });
}
