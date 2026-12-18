"""Fetch the approved Wikipedia articles into knowledge/ and write knowledge/manifest.yaml.

Owner decision C3 (2026-12-19): English + Telugu Wikipedia, CC BY-SA 4.0.
Each file records its source URL, revision id, retrieval date and licence, so a reviewer
can check exactly what was ingested. Re-running fetches the latest revisions and rewrites
the manifest checksums; review the diff before ingesting.

Usage (from the repository root):  python scripts/knowledge/fetch_wikipedia.py
Only the standard library is used. Article text is plain text from the MediaWiki
"extracts" API; nothing is executed from the downloaded content.
"""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "knowledge"
USER_AGENT = "AgriGenius-knowledge-fetch/1.0 (non-commercial farm advisory prototype)"
LICENCE = "CC-BY-SA-4.0"
MIN_CHARS = 1500  # skip stubs: too little text to help a farmer

# (English title, file slug, crops (codes from the crops table), topics, Telugu title or None)
ARTICLES = [
    ("Rice", "rice", ["rice"], ["crop-basics"], "బియ్యం"),
    ("Paddy field", "paddy-field", ["rice"], ["cultivation", "water"], "మాగాణి"),
    ("Magnaporthe grisea", "rice-blast", ["rice"], ["diseases"], None),
    ("Brown planthopper", "brown-planthopper", ["rice"], ["pests"], "సుడిదోమ"),
    ("Cotton", "cotton", ["cotton"], ["crop-basics"], "పత్తి"),
    ("Pink bollworm", "pink-bollworm", ["cotton"], ["pests"], None),
    ("Maize", "maize", ["maize"], ["crop-basics"], "మొక్కజొన్న"),
    ("Fall armyworm", "fall-armyworm", ["maize"], ["pests"], "కత్తెర తెగులు"),
    ("Chickpea", "chickpea", ["chickpea"], ["crop-basics"], "శనగలు"),
    ("Pigeon pea", "pigeon-pea", ["pigeonpeas"], ["crop-basics"], "కందులు"),
    ("Peanut", "groundnut", [], ["crop-basics"], None),
    ("Agriculture in India", "agriculture-in-india", [], ["overview", "seasons"], "భారతదేశంలో వ్యవసాయం"),
    ("Kharif crop", "kharif-crop", [], ["seasons"], "ఖరీఫ్ పంట"),
    ("Rabi crop", "rabi-crop", [], ["seasons"], "రబీ పంట"),
    ("Irrigation in India", "irrigation-in-india", [], ["irrigation"], None),
    ("Drip irrigation", "drip-irrigation", [], ["irrigation"], "బిందు సేద్యం"),
    ("Integrated pest management", "integrated-pest-management", [], ["pests"], None),
    ("Soil health", "soil-health", [], ["soil"], None),
    ("Soil pH", "soil-ph", [], ["soil"], None),
    ("Fertilizer", "fertilizer", [], ["soil", "nutrients"], "ఎరువు"),
    ("Green manure", "green-manure", [], ["soil", "nutrients"], "పచ్చి రొట్ట ఎరువు"),
    ("Crop rotation", "crop-rotation", [], ["soil", "cultivation"], None),
    ("Mulch", "mulch", [], ["soil", "water"], "మల్చింగ్"),
    ("Vermicompost", "vermicompost", [], ["soil", "nutrients"], None),
    ("Organic farming", "organic-farming", [], ["cultivation"], "ప్రాకృతిక వ్యవసాయం"),
]

# Sections with no farming value (citations, link lists, galleries).
DROP_SECTIONS = re.compile(
    r"^(see also|references|notes|footnotes|citations|sources|further reading|external links|bibliography|"
    r"gallery|in culture|in popular culture|etymology|"
    r"ఇవి కూడా చూడండి|మూలాలు|వనరులు|బయటి లింకులు|బయటి లంకెలు|ఇతర లింకులు)\s*$",
    re.IGNORECASE,
)


# Unrendered wiki templates that sometimes leak into plain-text extracts.
TEMPLATE_JUNK = re.compile(r"^\s*\{\{|safesubst:|#invoke:|__DATE__")


def fetch(lang: str, title: str) -> dict:
    params = {
        "action": "query", "format": "json", "formatversion": "2", "redirects": "1",
        "prop": "extracts|revisions|info", "explaintext": "1", "exsectionformat": "wiki",
        "rvprop": "ids", "inprop": "url", "titles": title,
    }
    url = f"https://{lang}.wikipedia.org/w/api.php?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    for attempt in range(6):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                page = json.load(r)["query"]["pages"][0]
            break
        except urllib.error.HTTPError as e:
            if e.code != 429 or attempt == 5:
                raise
            wait = int(e.headers.get("Retry-After") or 0) or 10 * (attempt + 1)
            print(f"rate limited, waiting {wait}s", flush=True)
            time.sleep(wait)
    if page.get("missing"):
        raise RuntimeError(f"{lang}:{title} not found")
    return page


def to_markdown(extract: str) -> str:
    """Turn '== Heading ==' markers into Markdown headings and drop non-farming sections."""
    out, skip_level = [], None
    for line in extract.splitlines():
        m = re.match(r"^(=+)\s*(.*?)\s*=+\s*$", line)
        if m:
            level = len(m.group(1))
            if skip_level is not None and level > skip_level:
                continue
            skip_level = level if DROP_SECTIONS.match(m.group(2)) else None
            if skip_level is None and m.group(2):
                out.append("")
                out.append("#" * min(level, 6) + " " + m.group(2))
            continue
        if skip_level is None and not TEMPLATE_JUNK.search(line):
            out.append(line)
    text = "\n".join(out)
    return re.sub(r"\n{3,}", "\n\n", text).strip()


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    OUT.mkdir(exist_ok=True)
    today = dt.date.today().isoformat()
    entries, skipped = [], []
    for en_title, slug, crops, topics, te_title in ARTICLES:
        for lang, title in (("en", en_title), ("te", te_title)):
            if not title:
                continue
            page = fetch(lang, title)
            body = to_markdown(page.get("extract", ""))
            if len(body) < MIN_CHARS:
                skipped.append(f"{lang}:{page['title']} ({len(body)} chars)")
                continue
            revid = page["revisions"][0]["revid"]
            url = page["fullurl"]
            file_name = f"wikipedia-{lang}/{slug}.md"
            header = (
                f"# {page['title']}\n\n"
                f"> Source: Wikipedia ({lang}), \"{page['title']}\", revision {revid}, retrieved {today}. "
                f"{url}\n"
                f"> Licence: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/). "
                f"Text by Wikipedia contributors; converted to plain text and shortened (reference and link "
                f"sections removed) by AgriGenius.\n"
                f"> General reference text, not an official package of practices: confirm with your local KVK.\n\n"
            )
            content = (header + body + "\n").encode("utf-8")
            path = OUT / file_name
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(content)
            entries.append({
                "title": f"{page['title']} (Wikipedia)",
                "publisher": f"Wikipedia contributors ({lang}.wikipedia.org)",
                "url": url, "licence": LICENCE, "language": lang,
                "crops": crops, "topics": topics, "file": file_name,
                "sha256": hashlib.sha256(content).hexdigest(),
                "_revision": revid, "_chars": len(body),
            })
            time.sleep(2)  # be polite to the API

    lines = [
        "# Approved knowledge documents (owner decision C3, 2026-12-19: English + Telugu Wikipedia).",
        "# Generated by scripts/knowledge/fetch_wikipedia.py; review the diff before ingesting.",
        f"# Retrieved {today}. Licence CC BY-SA 4.0: answers cite the article and its URL.",
        "documents:",
    ]
    for e in entries:
        lines += [
            f"  - title: {json.dumps(e['title'], ensure_ascii=False)}",
            f"    publisher: {json.dumps(e['publisher'])}",
            f"    url: {json.dumps(e['url'], ensure_ascii=False)}",
            f"    licence: \"{e['licence']}\"",
            f"    language: \"{e['language']}\"",
            f"    crops: {json.dumps(e['crops'])}",
            f"    topics: {json.dumps(e['topics'])}",
            f"    file: \"{e['file']}\"",
            f"    sha256: \"{e['sha256']}\"    # revision {e['_revision']}, {e['_chars']} chars",
        ]
    (OUT / "manifest.yaml").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {len(entries)} documents; skipped stubs: {', '.join(skipped) or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
