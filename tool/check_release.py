"""Validate the planned build and local site. Does not publish anything."""
import argparse
import json
import os
import re
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import urlopen


SITE = Path(__file__).resolve().parents[1] / "website"
PAGES = ("index.html", "datenschutz.html", "privacy.html", "kontakt.html")
# Version 1.0 goes out without postal address and Impressum (Diyar, 2026-12-23).
# The draft waits in docs/impressum-entwurf.html.


PUBLIC = "https://mr-dzzs21.github.io/food-tracker/"
CONTACT = PUBLIC + "kontakt.html"
NOTICES = SITE.parent / "assets/data/notices.json"


class NoticeText(HTMLParser):
    """Package the website's main content as native sections."""

    def __init__(self):
        super().__init__()
        self.active = self.omit = self.draft = self.contact = False
        self.sections = [{"title": "", "text": [], "links": []}]
        self.parts = []
        self.headers = []
        self.cells = []

    def handle_starttag(self, tag, attrs):
        if tag == "main":
            self.active = True
        if not self.active:
            return
        attrs = dict(attrs)
        if "todo" in attrs.get("class", "").split():
            self.omit = self.draft = True
        if tag == "br":
            self.parts.append("\n")
        if tag == "a":
            href = attrs.get("href", "")
            if href == "kontakt.html":
                self.contact = True
            if href.startswith(("https://", "mailto:")):
                self.sections[-1]["links"].append(href)

    def handle_data(self, text):
        if self.active and not self.omit:
            self.parts.append(text)

    def handle_endtag(self, tag):
        if tag == "main":
            self.active = False
        if not self.active:
            return
        if tag == "span":
            self.omit = False
        if tag not in ("h2", "h3", "li", "p", "th", "td", "tr"):
            return
        lines = [" ".join(line.split()) for line in "".join(self.parts).splitlines()]
        self.parts.clear()
        text = "\n".join(line for line in lines if line)
        if tag == "h2":
            self.sections.append({"title": text, "text": [], "links": []})
        elif tag == "th":
            self.headers.append(text)
        elif tag == "td":
            self.cells.append(text)
        elif tag == "tr" and self.cells:
            if len(self.headers) != len(self.cells):
                raise ValueError("Missing or extra notice table cell")
            self.sections[-1]["text"].append("\n".join(
                f"{k} · {v}" for k, v in zip(self.headers, self.cells)))
            self.cells.clear()
        elif text:
            self.sections[-1]["text"].append(text)
        if self.contact and tag in ("p", "li"):
            self.contact = False
            self.sections[-1]["links"].append(CONTACT)


def notice_bundle():
    output = {}
    for name in ("datenschutz", "privacy", "kontakt"):
        page = NoticeText()
        page.feed((SITE / (name + ".html")).read_text(encoding="utf-8"))
        page.close()
        if len(page.sections) < 2 or not page.sections[-1]["text"]:
            raise ValueError(f"Missing content in {name}")
        if page.draft:
            # Not published yet: the contact page would answer 404.
            for section in page.sections:
                section["links"] = [u for u in section["links"] if u != CONTACT]
        output[name] = {"draft": page.draft, "sections": page.sections}
    return json.dumps(output, ensure_ascii=False, indent=2) + "\n"


class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.lang = None
        self.links = []
        self.pending = False
        self.forms = []

    def handle_starttag(self, tag, attrs):
        values = dict(attrs)
        if tag == "html":
            self.lang = values.get("lang")
        if "todo" in (values.get("class") or "").split():
            self.pending = True
        if tag == "form":
            self.forms.append((values.get("method", "").upper(), values.get("action", "")))
        for key in ("href", "src"):
            if key in values:
                self.links.append(values[key])


def check(name, html, draft):
    page = Page()
    page.feed(html)
    page.close()
    if page.lang != ("en" if name == "privacy.html" else "de"):
        raise ValueError("Wrong page language")
    # Apple requires real contact details on the support page.
    if name == "kontakt.html" and not any(u.startswith("mailto:") for u in page.links):
        raise ValueError("Expected an email address")
    if page.forms:
        raise ValueError("Unexpected form")
    if page.pending and not draft:
        raise ValueError("Missing operator address or contract")
    for link in page.links:
        url = urlsplit(link)
        if url.scheme in ("https", "mailto"):
            continue
        if url.scheme or url.netloc:
            raise ValueError(f"Unexpected URL {link}")
        path = (SITE / url.path).resolve()
        if path.is_dir():
            path /= "index.html"
        if path.parent != SITE or not path.is_file():
            raise ValueError(f"Unknown link {link}")


def check_origin(value, draft):
    # Reject malformed origins here instead of shipping a non-working client.
    try:
        if any(c.isspace() for c in value):
            raise ValueError
        url = urlsplit(value)
        host = url.hostname or ""
        if (url.scheme != "https" or not host or url.username is not None
                or url.path not in ("", "/") or "?" in value or "#" in value
                or url.netloc.endswith(":") or url.port == 0
                or host in ("localhost", "127.0.0.1", "::1")):
            raise ValueError
        if ":" not in host:
            labels = host.encode("idna").decode("ascii").split(".")
            if len(labels) < 2 or not all(
                re.fullmatch(r"[a-z0-9](?:[a-z0-9-]*[a-z0-9])?", label)
                for label in labels
            ):
                raise ValueError
    except ValueError:
        raise ValueError("Set MEAL_AI_URL to the HTTPS server base URL") from None
    if not draft and (host.endswith((".invalid", ".example", ".test", ".localhost"))
                      or host in ("example.com", "example.org", "example.net")):
        raise ValueError("Use a production server address")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("ios", "android"), required=True)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--draft", action="store_true", help="Allow unfilled address locally")
    mode.add_argument("--live", action="store_true", help="Also compare the public pages")
    parser.add_argument("--refresh-notices", action="store_true", help="Update the offline text bundle")
    args = parser.parse_args()
    bundle = notice_bundle()
    if args.refresh_notices:
        NOTICES.write_text(bundle, encoding="utf-8")
    elif not NOTICES.exists() or NOTICES.read_text(encoding="utf-8") != bundle:
        parser.error("Stale offline text. Run with --draft --refresh-notices")
    ai = os.environ.get("MEAL_AI", "off")
    if ai not in ("off", "server") or (args.platform == "android" and ai != "off"):
        parser.error("Use MEAL_AI=off, or MEAL_AI=server on iOS")
    if ai == "server":
        try:
            check_origin(os.environ.get("MEAL_AI_URL", ""), args.draft)
        except ValueError as exc:
            parser.error(str(exc))
    for name in PAGES:
        html = (SITE / name).read_text(encoding="utf-8")
        try:
            check(name, html, args.draft)
        except ValueError as exc:
            parser.error(f"{name} — {exc}")
        if args.live:
            with urlopen(PUBLIC + name, timeout=10) as response:
                if response.status != 200 or response.read().decode("utf-8").strip() != html.strip():
                    parser.error(f"Unexpected public content for {name}")
    if not (SITE / "impressum.html").exists():
        print("Note: no Impressum and no postal address on the site yet")
    print(f"Checked {len(PAGES)} pages, {args.platform}, AI {ai}, draft={args.draft}, live={args.live}")


if __name__ == "__main__":
    main()
