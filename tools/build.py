#!/usr/bin/env python3
"""Baut die statischen HTML-Seiten aus src/ nach public/.

    python tools/build.py               # bauen
    python tools/build.py --check       # bauen und prüfen, ob public/ danach unverändert ist (für deploy.sh)
    python tools/build.py --live-check  # nur prüfen, ob in SITE noch Platzhalter stehen (für deploy.sh, Livegang)

Aufbau:
  src/layout.html        Grundgerüst (Header, Navigation, Footer)
  src/partials/*.html    Bausteine, eingebunden per <!-- include: name -->
  src/pages/*.html       Seiten: Front-Matter (key: value) bis '---', danach HTML-Inhalt

Front-Matter-Schlüssel:
  title        <title> (Pflicht)
  description  Meta-Description (Pflicht)
  nav          ID des aktiven Navigationspunkts (siehe NAV)
  robots       optional, z. B. "noindex"
  script       optional, zusätzliches JS unter /js/
  body         optional, CSS-Klasse für <body> (Startseite: "home")
  base         optional, <base href>; "auto" = Wurzel der Seite inkl. Unterpfad (nur 404.html – wird auch unter tiefen URLs ausgeliefert)

Seitenweite Platzhalter in Layout, Partials und Seiten (Werte aus SITE):
  {{site_name}} {{phone}} {{phone_href}} {{email}} {{area}} {{base_url}} {{base_path}}

src/htaccess wird mit {{base_path}} nach public/.htaccess geschrieben (Seite an der Wurzel oder in einem Unterordner).

Nur Standardbibliothek, keine Abhängigkeiten.
"""
from __future__ import annotations

import hashlib
import html
import json
import re
import sys
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
OUT = ROOT / "public"

# ---------------------------------------------------------------------------
# Betriebsdaten – zentral, hier pflegen. Alles mit PLATZHALTER / example.com / 0000 ist noch offen;
# deploy.sh verweigert den Livegang (NOINDEX=0), solange --live-check etwas findet.
# ---------------------------------------------------------------------------
SITE = {
    "name": "Kniffbit",                             # Name (Marken-/DPMA-Prüfung vor Livegang)
    # Öffentliche Adresse inkl. Unterpfad, ohne / am Ende. Testseite liegt als Unterordner auf der F.C-Testdomain;
    # beim Livegang z. B. "https://www.kniffbit.de" (dann ohne Unterpfad).
    "base_url": "https://test.fusz-consulting.de/kniffbit",
    "phone": "+49 000 0000000",                     # PLATZHALTER: Anzeige
    "phone_e164": "+490000000000",                  # PLATZHALTER: für tel:-Links und JSON-LD
    "email": "kontakt@example.com",                 # PLATZHALTER
    "area": "Kempten und Umgebung",                 # Einzugsgebiet (Kurzform für Texte)
    # Einzugsgebiet für Suchmaschinen: Mittelpunkt Kempten, Radius in Metern (PLATZHALTER: Radius klären)
    "geo": {"lat": 47.7267, "lon": 10.3139, "radius_m": 15000},
    "places": ["Kempten (Allgäu)", "Waltenhofen", "Sulzberg", "Durach", "Wiggensbach",
               "Buchenberg", "Altusried", "Dietmannsried", "Lauben", "Betzigau", "Haldenwang"],
    # Online-Terminbuchung (Microsoft Bookings, eigener M365-Zugang für Kniffbit). Leer = Button und
    # Datenschutz-Abschnitt ausgeblendet (Blöcke <!-- if: bookings --> … <!-- endif -->).
    "bookings_url": "",
}
SITE_PLACEHOLDER_MARKERS = ("PLATZHALTER", "example.com", "0000000", "test.fusz-consulting.de")
SITE_NAME_IS_WORKING_TITLE = True   # auf False setzen nach DPMA-Recherche und Domain-Registrierung

BASE_URL = SITE["base_url"]
BASE_PATH = urlparse(BASE_URL).path.rstrip("/")   # "" an der Domain-Wurzel, sonst z. B. "/kniffbit"

# (id, Label, Datei)
NAV = [
    ("leistungen", "Leistungen", "index.html#leistungen"),
    ("ablauf", "So läuft es ab", "index.html#ablauf"),
    ("preise", "Preise", "index.html#preise"),
    ("challenge", "Ihre Challenge", "challenge.html"),
]


def open_placeholders() -> list[str]:
    """Liste der Betriebsdaten, die noch Platzhalter sind (für den Livegang)."""
    found = [k for k, v in SITE.items() if isinstance(v, str) and any(m in v for m in SITE_PLACEHOLDER_MARKERS)]
    if SITE_NAME_IS_WORKING_TITLE:
        found.append("name (Arbeitstitel)")
    return found


def render_jsonld(out_name: str, meta: dict) -> str:
    """Strukturierte Daten (JSON-LD) für die Startseite: lokaler Technik-Service mit Einzugsgebiet.
    Reiner Datenblock, kein ausführbares Skript, daher mit der CSP (script-src 'self') vereinbar.
    Bewusst ohne Adresse, Öffnungszeiten und Preise, solange diese nicht feststehen."""
    if out_name != "index.html":
        return ""
    geo = SITE["geo"]
    data = {
        "@context": "https://schema.org",
        "@type": "LocalBusiness",
        "@id": BASE_URL + "/#betrieb",
        "name": SITE["name"],
        "description": meta["description"],
        "url": BASE_URL + "/",
        "image": BASE_URL + "/img/og-bild.jpg",
        "telephone": SITE["phone_e164"],
        "email": SITE["email"],
        "address": {"@type": "PostalAddress", "addressLocality": "Kempten (Allgäu)",
                    "addressRegion": "Bayern", "addressCountry": "DE"},
        "areaServed": [
            {"@type": "GeoCircle",
             "geoMidpoint": {"@type": "GeoCoordinates", "latitude": geo["lat"], "longitude": geo["lon"]},
             "geoRadius": geo["radius_m"]},
            *({"@type": "City", "name": p} for p in SITE["places"]),
        ],
        "knowsAbout": ["WLAN", "Heimnetzwerk", "Mesh-WLAN", "PC-Hilfe", "Laptop einrichten", "Datensicherung",
                       "Smartphone einrichten", "Tablet", "Drucker einrichten", "Fernseher einrichten", "Streaming",
                       "Smart Home", "IT-Service für kleine Betriebe", "Abfluss reinigen", "Siphon tauschen", "TV-Wandmontage"],
    }
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    return f'<script type="application/ld+json">{text}</script>'


def render_nav(active: str) -> str:
    out = ['<ul>']
    for nav_id, label, href in NAV:
        cur = ' aria-current="page"' if nav_id == active else ""
        out.append(f'<li><a href="{href}"{cur}>{html.escape(label)}</a></li>')
    cur = ' aria-current="page"' if active == "kontakt" else ""
    out.append(f'<li class="nav-cta"><a href="kontakt.html"{cur}>Kontakt</a></li>')
    out.append("</ul>")
    return "\n".join(out)


def parse_page(path: Path) -> tuple[dict, str]:
    raw = path.read_text(encoding="utf-8")
    head, sep, body = raw.partition("\n---\n")
    if not sep:
        sys.exit(f"{path.name}: Front-Matter fehlt ('---' als Trenner)")
    meta = {}
    for line in head.splitlines():
        if line.strip():
            k, _, v = line.partition(":")
            meta[k.strip()] = v.strip()
    for key in ("title", "description"):
        if key not in meta:
            sys.exit(f"{path.name}: '{key}' fehlt im Front-Matter")
    return meta, body


def include_partials(text: str, depth: int = 0) -> str:
    if depth > 5:
        sys.exit("Partials zu tief verschachtelt")

    def repl(m: re.Match) -> str:
        p = SRC / "partials" / f"{m.group(1)}.html"
        if not p.exists():
            sys.exit(f"Partial nicht gefunden: {m.group(1)}")
        return include_partials(p.read_text(encoding="utf-8"), depth + 1)

    return re.sub(r"<!--\s*include:\s*([\w-]+)\s*-->", repl, text)


def apply_conditions(text: str) -> str:
    """Bedingte Blöcke: <!-- if: bookings --> … <!-- endif --> nur, wenn SITE["bookings_url"] gesetzt ist."""
    flags = {"bookings": bool(SITE["bookings_url"])}

    def repl(m: re.Match) -> str:
        name = m.group(1)
        if name not in flags:
            sys.exit(f"Unbekannte Bedingung: {name}")
        return m.group(2) if flags[name] else ""

    return re.sub(r"<!--\s*if:\s*(\w+)\s*-->(.*?)<!--\s*endif\s*-->", repl, text, flags=re.S)


def site_tokens() -> dict[str, str]:
    return {
        "{{site_name}}": html.escape(SITE["name"]),
        "{{phone}}": html.escape(SITE["phone"]),
        "{{phone_href}}": "tel:" + SITE["phone_e164"],
        "{{email}}": html.escape(SITE["email"]),
        "{{area}}": html.escape(SITE["area"]),
        "{{base_url}}": BASE_URL,
        "{{base_path}}": BASE_PATH,
        "{{bookings_url}}": html.escape(SITE["bookings_url"]),
    }


def page_url(name: str) -> str:
    """Öffentliche Adresse einer Seite: ohne .html, Startseite = Wurzel."""
    return BASE_URL + "/" + ("" if name == "index.html" else name.removesuffix(".html"))


def clean_links(doc: str) -> str:
    """Interne Seitenlinks ohne .html: 'seite.html#x' → 'seite#x', 'index.html' → './'.
    In src/ bleiben die Links mit .html, damit build.py sie prüfen kann; der Server (.htaccess) liefert
    /seite als seite.html aus, lokal übernimmt das tools/serve.py."""
    def repl(m: re.Match) -> str:
        slug = "./" if m.group(2) == "index" else m.group(2)
        return f'{m.group(1)}="{slug}{m.group(3) or ""}"'
    return re.sub(r'(href)="([a-z0-9-]+)\.html([#?][^"]*)?"', repl, doc)


def check_links(pages: dict[str, str]) -> list[str]:
    errors = []
    for name, content in pages.items():
        for ref in re.findall(r'(?:href|src|srcset)="([^"#?]+)', content):
            ref = ref.split(" ")[0]
            if re.match(r"^(https?:|mailto:|tel:|data:)", ref) or ref in ("", "/", "./", BASE_PATH + "/"):
                continue
            if re.fullmatch(r"[a-z0-9-]+", ref):
                ref += ".html"
            if not (OUT / ref).exists():
                errors.append(f"{name}: Verweis auf fehlende Datei '{ref}'")
        # Sprungziele auf der Startseite prüfen (index.html#x → id="x")
        for anchor in re.findall(r'href="\./#([\w-]+)"', content):
            if f'id="{anchor}"' not in pages.get("index.html", ""):
                errors.append(f"{name}: Sprungziel '#{anchor}' fehlt auf der Startseite")
    return errors


def check_csp(pages: dict[str, str]) -> list[str]:
    """CSP 'self': kein Inline-JS, keine style-Attribute, keine <style>-Blöcke (JSON-LD ist erlaubt)."""
    errors = []
    for name, content in pages.items():
        if re.search(r"<style[\s>]", content):
            errors.append(f"{name}: <style>-Block (CSP)")
        if re.search(r'\sstyle="', content):
            errors.append(f"{name}: style-Attribut (CSP)")
        if re.search(r"\son[a-z]+=\"", content):
            errors.append(f"{name}: Inline-Eventhandler (CSP)")
        for attrs in re.findall(r"<script([^>]*)>", content):
            if "src=" not in attrs and 'type="application/ld+json"' not in attrs:
                errors.append(f"{name}: Inline-Skript (CSP)")
    return errors


def render_sitemap(pages: dict[str, str]) -> str:
    urls = []
    for name, content in pages.items():
        if 'name="robots" content="noindex' in content:
            continue
        urls.append(f"  <url><loc>{page_url(name)}</loc></url>")
    return ('<?xml version="1.0" encoding="UTF-8"?>\n'
            '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
            + "\n".join(urls) + "\n</urlset>\n")


def render_robots() -> str:
    return f"User-agent: *\nAllow: /\n\nSitemap: {BASE_URL}/sitemap.xml\n"


def add_asset_versions(doc: str) -> str:
    """Hängt an CSS/JS-Verweise eine Kennung aus dem Dateiinhalt an (?v=…),
    damit Browser nach einer Änderung sofort die neue Datei laden (Cache 7 Tage)."""
    def repl(m: re.Match) -> str:
        path = OUT / m.group(2)
        if not path.exists():
            return m.group(0)
        v = hashlib.sha1(path.read_bytes()).hexdigest()[:8]
        return f'{m.group(1)}="{m.group(2)}?v={v}"'
    return re.sub(r'(href|src)="((?:css|js)/[^"?#]+\.(?:css|js))"', repl, doc)


def build() -> dict[str, str]:
    layout = (SRC / "layout.html").read_text(encoding="utf-8")
    tokens = site_tokens()
    results = {}
    for page in sorted((SRC / "pages").glob("*.html")):
        meta, body = parse_page(page)
        out_name = page.name
        script = meta.get("script", "")
        replacements = {
            "{{title}}": html.escape(meta["title"]),
            "{{description}}": html.escape(meta["description"]),
            "{{canonical}}": page_url(out_name),
            "{{robots}}": meta.get("robots", "index, follow"),
            "{{body_class}}": meta.get("body", ""),
            "{{base}}": f'<base href="{BASE_PATH + "/" if meta["base"] == "auto" else meta["base"]}">' if "base" in meta else "",
            "{{nav}}": render_nav(meta.get("nav", "")),
            "{{extra_js}}": f'<script src="js/{script}" defer></script>' if script else "",
            "{{jsonld}}": render_jsonld(out_name, meta),
            "{{content}}": include_partials(body),
        }
        doc = include_partials(layout)
        for k, v in replacements.items():
            if k == "{{content}}":
                v = apply_conditions(v)
            doc = doc.replace(k, v)
        for k, v in tokens.items():  # zweiter Durchgang: seitenweite Werte, auch in Seiteninhalt und Partials
            doc = doc.replace(k, v)
        if "{{" in doc:
            sys.exit(f"{out_name}: unersetzter Platzhalter: {re.search(r'{{[^}]*}}', doc).group(0)}")
        results[out_name] = clean_links(add_asset_versions(doc))
    return results


def write_if_changed(path: Path, content: str, changed: list[str]) -> None:
    if not path.exists() or path.read_text(encoding="utf-8") != content:
        changed.append(path.name)
        path.write_text(content, encoding="utf-8", newline="\n")


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    if "--live-check" in sys.argv:
        found = open_placeholders()
        if found:
            print("Noch Platzhalter in den Betriebsdaten (tools/build.py, SITE):", ", ".join(found))
            sys.exit(3)
        print("Betriebsdaten vollständig.")
        return
    check = "--check" in sys.argv
    pages = build()
    changed: list[str] = []
    for name, content in pages.items():
        write_if_changed(OUT / name, content, changed)
    write_if_changed(OUT / "sitemap.xml", render_sitemap(pages), changed)
    write_if_changed(OUT / "robots.txt", render_robots(), changed)
    write_if_changed(OUT / ".htaccess", (SRC / "htaccess").read_text(encoding="utf-8").replace("{{base_path}}", BASE_PATH), changed)
    errors = check_links(pages) + check_csp(pages)
    for e in errors:
        print("FEHLER:", e)
    todos = sum(c.count('class="todo"') for c in pages.values())
    print(f"{len(pages)} Seiten gebaut, {len(changed)} geändert. Offene Punkte (todo): {todos}.")
    if errors:
        sys.exit(1)
    if check and changed:
        print("Geänderte Dateien:", ", ".join(changed))
        sys.exit(2)


if __name__ == "__main__":
    main()
