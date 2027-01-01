import 'dart:io';

import '../lib/book_content.dart';

void main() {
  const fixture =
      'فهرست\nسريزه\t5\nلومړۍ برخه\t6\nعنوان\t7\n\n'
      'سريزه\nپېژندنه\nلومړۍ برخه\nعنوان\nد کتاب متن\n';
  final fixtureBook = BookContent.fromText(fixture);
  if (fixtureBook.chapters.map((chapter) => chapter.startLine).join(',') !=
          '5,7,8' ||
      fixtureBook.endLineForChapter(1) != 8 ||
      fixtureBook.chapterIndexAt(8) != 2) {
    throw StateError(
      'Contents-to-body navigation failed on the parser fixture.',
    );
  }

  final book = BookContent.fromText(
    File('assets/books/book.txt').readAsStringSync(),
  );
  if (book.chapters.length != 78) {
    throw StateError(
      'Expected 78 original contents entries; found ${book.chapters.length}.',
    );
  }
  if (book.lines.length != 1418) {
    throw StateError(
      'Expected 1418 extracted source lines; found ${book.lines.length}.',
    );
  }
  stdout.writeln(
    'Verified ${book.chapters.length} contents entries and ${book.lines.length} source lines.',
  );
}
