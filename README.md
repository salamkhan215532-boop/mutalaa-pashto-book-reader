# مطالعه — Pashto Offline Book Reader

A Flutter Android reader for the supplied manuscript **د مطالعې اهميت او طريقه**. The reading content is bundled locally; searching, bookmarks, reading progress, font sizing, and theme selection do not require an internet connection.

## Source manuscript

The supplied file is a legacy Microsoft Word `.doc` document, not a `.docx` file. The exact original file is retained at `assets/books/source/original-book.doc`. `assets/books/book.txt` is its UTF-8 text extraction used by the app. The book text is not edited, summarized, or translated; the original binary remains the source of truth.

The Word document contains 78 table-of-contents entries, which the app maps to matching text positions. Its document properties list the author as `kamal`; the cover and shared quote image identify this as Word-file metadata. The provided file does not separately identify the researcher or publisher, so those credits are not invented.

## Run locally

Install Flutter stable and Android SDK, then run:

```sh
flutter pub get
flutter run
```

## Build APK

GitHub Actions builds a release APK on pushes, pull requests, and manual dispatch. The workflow uploads `app-release.apk` as an artifact. It is suitable for testing and direct installation; publishing through Google Play requires a production signing key and corresponding protected GitHub secrets.

The app targets Android 10 or newer so selected quote images can be saved through scoped gallery storage without broad storage permissions. It uses Android's built-in Arabic-script font fallback and native Android storage/share APIs. Sharing a quote also writes its image to the gallery. The app has no third-party runtime Dart dependencies or internet permission; `flutter_test` is used for development tests.
