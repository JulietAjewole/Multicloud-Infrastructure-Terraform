import argparse
import shutil
from pathlib import Path


SOURCE_DIR = Path(__file__).resolve().parent.parent / "aws" / "app" / "static"


def build_site(source_dir, destination):
    html = (source_dir / "index.html").read_text(encoding="utf-8")
    replacements = {
        '<script src="/static/app.js" defer></script>': "",
        'href="/" aria-label="Northstar home"': 'href="./" aria-label="Northstar home"',
        "GREEN RELEASE ACTIVE": "STATIC SHOWCASE",
        "DATABASE CONNECTED": "LIVE STATUS ON AWS",
        '<span class="status-pulse" aria-hidden="true"></span>': "",
        "LIVE PLATFORM": "AWS PLATFORM OVERVIEW",
        'data-state="checking"': 'data-state="static"',
        'id="database-status" aria-live="polite">Checking': (
            'id="database-status" aria-live="polite">Static preview'
        ),
        "Contacting the application database.": (
            "Database health is not checked on this static page."
        ),
        "This live check confirms the application can reach its private database.": (
            'Visit the <a href="https://d2nnhqxwnjz85t.cloudfront.net/">'
            "live AWS application</a> to check database connectivity."
        ),
        "Back to live platform": "Back to platform",
    }
    for original, replacement in replacements.items():
        if html.count(original) != 1:
            raise ValueError(f"Expected exactly one occurrence of {original!r}")
        html = html.replace(original, replacement)

    html = html.replace('href="/static/', 'href="static/')
    html = html.replace('src="/static/', 'src="static/')

    destination.mkdir(parents=True, exist_ok=True)
    shutil.copytree(source_dir, destination / "static", dirs_exist_ok=True)
    (destination / "index.html").write_text(html, encoding="utf-8")
    with (destination / "static" / "styles.css").open("a", encoding="utf-8") as css:
        css.write(
            "\n.status-icon[data-state=\"static\"] { background: #edf0f4; }\n"
            ".status-icon[data-state=\"static\"] span { background: #78869b; }\n"
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build the static GitHub Pages showcase.")
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    build_site(SOURCE_DIR, args.destination)
