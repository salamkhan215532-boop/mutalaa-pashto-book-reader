import json
import sys
from pathlib import Path


EXPECTED_PAGES = 170


def main():
    if len(sys.argv) != 3:
        raise SystemExit(
            "Usage: python3 build_pdf_search_index.py INPUT.txt OUTPUT.json"
        )

    input_path = Path(sys.argv[1])
    output_path = Path(sys.argv[2])

    if not input_path.exists():
        raise SystemExit(f"Input file not found: {input_path}")

    raw_text = input_path.read_text(encoding="utf-8")

    # Form-feed separates physical PDF pages.
    page_texts = raw_text.split("\f")

    # pdftotext normally adds one final form-feed.
    if page_texts and not page_texts[-1].strip():
        page_texts.pop()

    if len(page_texts) != EXPECTED_PAGES:
        raise SystemExit(
            f"Expected {EXPECTED_PAGES} PDF pages, "
            f"but extracted {len(page_texts)} pages."
        )

    pages = []

    for page_number, text in enumerate(page_texts, start=1):
        pages.append({
            "page": page_number,
            "text": text.strip()
        })

    result = {
        "pageCount": len(pages),
        "pages": pages
    }

    output_path.parent.mkdir(parents=True, exist_ok=True)

    output_path.write_text(
        json.dumps(result, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8"
    )

    print(
        f"Successfully created search index "
        f"for {len(pages)} PDF pages."
    )


if __name__ == "__main__":
    main()
