import tempfile
import unittest
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit

from build_pages import SOURCE_DIR, build_site


class AssetParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.urls = []

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if tag in ("img", "script") and "src" in attributes:
            self.urls.append(attributes["src"])
        if tag == "link" and "href" in attributes:
            self.urls.append(attributes["href"])


class BuildPagesTests(unittest.TestCase):
    def test_build_works_under_project_path_without_live_health_claim(self):
        with tempfile.TemporaryDirectory() as temporary:
            destination = Path(temporary) / "showcase"
            build_site(SOURCE_DIR, destination)
            html = (destination / "index.html").read_text(encoding="utf-8")

            self.assertIn("Static preview", html)
            self.assertIn("Database health is not checked on this static page.", html)
            self.assertIn('href="https://d2nnhqxwnjz85t.cloudfront.net/"', html)
            self.assertIn('href="./" aria-label="Northstar home"', html)
            self.assertNotIn("DATABASE CONNECTED", html)
            self.assertNotIn("/static/app.js", html)
            self.assertIn('data-state="static"', html)

            parser = AssetParser()
            parser.feed(html)
            self.assertTrue(parser.urls)
            for url in parser.urls:
                path = urlsplit(url).path
                self.assertFalse(path.startswith("/"), url)
                self.assertTrue((destination / path).is_file(), url)

    def test_missing_expected_markup_fails_build(self):
        with tempfile.TemporaryDirectory() as temporary:
            source = Path(temporary) / "source"
            source.mkdir()
            (source / "index.html").write_text("<html></html>", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Expected exactly one occurrence"):
                build_site(source, Path(temporary) / "site")


if __name__ == "__main__":
    unittest.main()
