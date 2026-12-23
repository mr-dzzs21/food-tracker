"""Local-only release checks. No request goes to a network service."""
import json
import unittest

from check_release import NOTICES, PAGES, SITE, check, check_origin, notice_bundle


class ReleaseChecks(unittest.TestCase):
    def test_bad_origins(self):
        for origin in (
            "", "http://host.example", "https://localhost", "https://127.0.0.1",
            "https://host.example/app", "https://a.example?x=y", "https://a.example#",
            "https://me@host.example", "https://a.example:abc", "https://host.example:0",
            "https://host.example:99999", "https://bad host.example", "https://bad..example",
            "https://host.example:", "https://[::1]", "https://[", "https://bad-.example",
        ):
            with self.subTest(origin=origin), self.assertRaises(ValueError):
                check_origin(origin, draft=True)

    def test_examples_are_draft_only(self):
        for origin in ("https://example.invalid", "https://host.test:8443/", "https://example.org"):
            check_origin(origin, draft=True)
            with self.assertRaises(ValueError):
                check_origin(origin, draft=False)

    def test_offline_notices_match_the_local_site(self):
        self.assertEqual(NOTICES.read_text(encoding="utf-8"), notice_bundle())
        for name, notice in json.loads(notice_bundle()).items():
            text = (SITE / (name + ".html")).read_text(encoding="utf-8")
            self.assertEqual(len(notice["sections"]), text.count("<h2") + 1)
            self.assertEqual(notice["draft"], 'class="todo"' in text)
            self.assertNotIn("PLZ Ort", str(notice))
            if name != "kontakt":
                self.assertIn("Anthropic", str(notice))
                self.assertIn("Cloudflare", str(notice))

    def test_site_links(self):
        for name in PAGES:
            check(name, (SITE / name).read_text(encoding="utf-8"), draft=True)

    def test_contact_page_needs_an_email_and_no_form(self):
        mail = '<html lang="de"><a href="mailto:a@b.example">Mail</a>{}</html>'
        check("kontakt.html", mail.format(""), draft=False)
        for html in (
            '<html lang="de"></html>',
            mail.format('<form method="POST" action="https://formspree.io/f/abcdefgh"></form>'),
        ):
            with self.subTest(html=html), self.assertRaises(ValueError):
                check("kontakt.html", html, draft=True)

    def test_site_is_ready_to_publish(self):
        for name in PAGES:
            html = (SITE / name).read_text(encoding="utf-8")
            check(name, html, draft=False)
            self.assertNotIn("ormspree", html)
            self.assertNotIn("mpressum", html)

    def test_unfinished_page_is_blocked(self):
        sample = '<html lang="de"><p class="todo">Address</p></html>'
        check("datenschutz.html", sample, draft=True)
        with self.assertRaisesRegex(ValueError, "Missing operator"):
            check("datenschutz.html", sample, draft=False)


if __name__ == "__main__":
    unittest.main()
