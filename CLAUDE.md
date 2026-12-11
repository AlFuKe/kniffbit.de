# Kniffbit – Testseite

Statische Website für einen Technik-Service vor Ort in Kempten und Umgebung: Technikprobleme lösen für Privatleute und kleine Betriebe (WLAN/Netzwerk, PC, Handy/Tablet, Drucker, TV, Smart Home, kleine Büros), dazu kleine Reparaturen nebenbei (Abfluss frei machen, Siphon, TV-Wandmontage). **Kein Möbelaufbau, keine Elektro-, Gas-, Heizungs- oder Trinkwasserinstallation.** Zeiten flexibel (nicht nur abends), der Name soll das nicht festlegen. Stand: Testseite, Inhalte sind Platzhalter. Hosting: netcup Webhosting (Plesk, Apache, PHP 8.5, SSH chroot). Sprache: Deutsch.

Technische Vorlage ist die F.C-Website im Nachbarordner `../F.C Website` (build.py, serve.py, deploy.sh, .htaccess, Kontaktformular). Von dort **nichts Inhaltliches** übernehmen (Texte, Leistungen, Farben, Logo, Bilder, Animationen).

## Grundregeln

- **Statisch.** HTML/CSS plus minimales Vanilla-JS (`public/js/main.js`: Menü, Formular). PHP nur für das Kontaktformular.
- **Quelle in `src/`, generiert in `public/*.html`.** Generierte HTML-Dateien nie direkt bearbeiten. Nach jeder Änderung `python tools/build.py`.
- **DSGVO:** keine externen Ressourcen (keine CDNs, Google Fonts, YouTube, Maps, Analytics), keine Cookies, kein reCAPTCHA. Fonts lokal unter `public/fonts/` (Open Sans, OFL).
- **CSP** in `public/.htaccess` mit `'self'`: **kein Inline-JS, keine `style=`-Attribute, keine `<style>`-Blöcke, keine `on…=`-Handler**. JSON-LD als reiner Datenblock ist erlaubt. build.py prüft das und bricht sonst ab.
- **Mobil zuerst:** Zielgruppe sucht am Handy. Telefonnummer klickbar im Kopf und in der Anrufleiste unten (mobil), keine Animationen, keine schweren Bilder.
- **Barrierearm:** semantisches HTML, Alt-Texte, Kontrast mind. WCAG AA (Farben in `style.css` geprüft), Skip-Link, Tastaturbedienung, Fokus sichtbar.
- **Keine erfundenen Bewertungen, Kundenstimmen oder Zahlen.** Fehlendes als `<mark class="todo">…</mark>` markieren (gelb). `grep -r 'class="todo"' src/`
- **Zugangsdaten** nur in `private/config.php` (gitignored, nur auf dem Server, nie committen, nie in `public/`).
- **GitHub:** privates Repo `AlFuKe/kniffbit.de` als Sicherung (Remote `origin`). Zugriff nur per **Deploy-Key** `~/.ssh/kniffbit_github_ed25519` (SSH-Alias `github-kniffbit` in `~/.ssh/config`, Schreibrecht nur für dieses Repo), bewusst kein `gh auth login`. Nach jedem Commit `git push origin main`; deploy.sh pusht zusätzlich.
- **Andere Seiten im netcup-Paket nie anfassen** (F.C, Esther, Max, alexander-fusz.de). deploy.sh sperrt deren Ordner (`FOREIGN_DIRS`) und schreibt die Projektmarke `.projekt` in den Web-Ordner.
- **Deploy nur nach ausdrücklicher Bestätigung** durch den Nutzer.
- **Commits:** Nach jedem gutgeheißenen Schritt ein Commit mit deutscher Beschreibung, vorher `python tools/build.py`. Der Nutzer arbeitet nicht selbst mit Git – „zurück zu Stand X“ heißt: passenden Commit suchen, zeigen, auf Wunsch per neuem Commit wiederherstellen (kein `reset --hard`). Git-Identität ist lokal im Repo gesetzt.
- **Benennung:** Ordner und Dateien ohne Umlaute und Leerzeichen.
- **Design:** eigenes, schlichtes Design. Petrol (`--ink`) für Text und dunkle Flächen, Sonnengelb (`--btn`, dunkle Schrift `--on-btn`) für Hauptbuttons, Wortmarke und Challenge-Block, dunkles Petrol (`--link`) für Links und Icons. Wortmarke kniff`bit` (Partial `wortmarke.html`, „bit“ als gelber Chip in Monospace-Systemschrift). Startseite: dunkler Kopfbereich `.hero`; Unterseiten `.page-head` bzw. `.hero-sub`. Icons als Inline-SVG, keine Stockfotos. Bewegung (12/2026): Startseiten-Kopf mit Karte „So kann ich helfen“ (`.helpcard`: wechselt ruhig zwischen Beispiel-Problem und Lösung, Liste in `main.js`, nur Beispiele, keine echten Fälle; normale Schrift und klare Sprache wegen älterer Zielgruppe; hält bei Maus/Fokus an, Knopf „Anhalten“ für WCAG 2.2.2), Punktraster und aufsteigende Bits (`partials/hero-bits.html`, reines CSS), schräge Unterkante; Code-Kicker über den H2 (`.kicker`); Kacheln heben sich, ganze Kachel klickbar; Einblenden beim Scrollen (`main.js`, nur Elemente unterhalb des sichtbaren Bereichs); Streifen im Challenge-Block. Alles nur `transform`/`opacity`, bei „Bewegung reduzieren“ aus. Farben nur über die Variablen in `:root` ändern, Kontrast WCAG AA prüfen. (Variante gewählt 12/2026 nach Vergleich: Anthrazit/Orange wirkte zu sehr nach Handwerk.)

## Struktur

```
src/                    Quelle der HTML-Seiten (hier editieren!)
  layout.html           Grundgerüst: <head>, Header mit Telefon, Footer, Anrufleiste (mobil)
  partials/             Bausteine, eingebunden per <!-- include: name -->
    kontakt-bereich.html  Kontaktdaten + Formular (Startseite und Kontaktseite)
    kontakt-form.html     Formular (Themen müssen zu TOPICS im Handler passen)
    hinweis-arbeitstitel.html  gelber Testseiten-Hinweis im Footer
  pages/*.html          Seiten: Front-Matter (title, description, nav, robots, script, body, base) + '---' + Inhalt
tools/build.py          Baut src/ → public/*.html, sitemap.xml, robots.txt; prüft Links, Sprungziele, CSP; Adressen ohne .html; JSON-LD; ?v=… an CSS/JS
tools/serve.py          Lokale Vorschau mit Adressen ohne .html: http://localhost:8000
public/                 = Web-Root auf dem Server
  *.html, sitemap.xml, robots.txt   GENERIERT – nicht direkt bearbeiten
  css/ js/ img/ fonts/  Assets (direkt bearbeiten)
  img/og-bild.jpg       Vorschaubild 1200×630 für geteilte Links
  kontakt.php           Einstieg Formular, bindet private/kontakt-handler.php ein
  .htaccess             GENERIERT aus src/htaccess: HTTPS, Adressen ohne .html, Security-Header, CSP, Caching
private/                = privater Ordner auf dem Server (außerhalb Web-Root)
  kontakt-handler.php   Validierung, Spamschutz, Versand per PHP mail() oder Microsoft Graph
  selbsttest.php        wöchentlicher Selbsttest (Plesk-Aufgabe)
  config.example.php    Vorlage für config.php
docs/livegang.md        Was vor dem Livegang zu klären ist (Gewerbe, Haftpflicht, Nebentätigkeit, Preise, Name/Domain)
deploy.sh               Deploy-Skript (Git Bash)
```

**Betriebsdaten** (Name, Domain, Telefon, E-Mail, Einzugsgebiet) stehen zentral in `SITE` in `tools/build.py` und werden über `{{site_name}}`, `{{phone}}`, `{{phone_href}}`, `{{email}}`, `{{area}}`, `{{base_url}}` überall eingesetzt (auch in Partials und Seiten). Platzhalter dort erkennt `python tools/build.py --live-check`. Navigation: `NAV` in build.py.

**Terminwunsch und Online-Buchung:** Das Formular fragt Zeitfenster (`zeitfenster`, Werte = `SLOTS` im Handler) und Wunschtag ab; Termine werden persönlich bestätigt. Online-Buchung über **Microsoft Bookings** (eigener M365-Zugang für Kniffbit, nicht der F.C-Tenant) ist vorbereitet: `SITE["bookings_url"]` in build.py eintragen, dann erscheinen Button (Kontaktbereich) und Datenschutz-Abschnitt 7a. Bedingte Blöcke in Seiten/Partials: `<!-- if: bookings --> … <!-- endif -->`. Bookings nur **verlinken** (neues Fenster), nie per iframe einbetten (CSP, Cookies). Empfohlene Bookings-Einstellungen: Pflichtfragen (Problem, Gerät, Ort), Mindestvorlauf 24 h, nur feste Zeitfenster, 2 h Dauer + 30 min Puffer. Erst einschalten, wenn klar ist, dass Anfragen kommen.

**Strukturierte Daten:** Startseite als `LocalBusiness` mit Einzugsgebiet (GeoCircle um Kempten + Orte). Bewusst ohne Straße, Öffnungszeiten und Preise, bis diese feststehen; dann in `render_jsonld` ergänzen.

## Workflow

```bash
python tools/build.py        # nach jeder Änderung in src/
python tools/serve.py        # Vorschau: http://localhost:8000/kniffbit/
git add -A && git commit -m "…"
./deploy.sh                  # fragt vor dem Deploy nach (nur nach Bestätigung durch den Nutzer)
```

Adressen ohne .html: in `src/` Links als `seite.html` schreiben (build.py prüft sie und macht `seite` bzw. `./` daraus). `file://` funktioniert deshalb nicht, Vorschau über serve.py. Lokal gibt es kein PHP, das Formular lässt sich nur auf dem Server testen. `404.html` nutzt `base: /`.

## Deploy (`deploy.sh`)

Server: netcup Webhosting 2000 (Plesk), geteiltes Paket. SSH wie bei F.C: `hosting176462@ae894.netcup.net`, Schlüssel `~/.ssh/fc_netcup_ed25519`. SSH ist chroot (`/` = Basisverzeichnis des Webhostings). Kein rsync, Abgleich über git (Bare-Repo, `git archive`, gelöschte Dateien per `git diff`).

| Zweck | Pfad (chroot) |
|---|---|
| Bare-Repo | `/git/Kniffbit-Website.git` |
| Web-Ordner (Test) | `/test.fusz-consulting.de/httpdocs/kniffbit` → https://test.fusz-consulting.de/kniffbit/ (Unterordner der F.C-Testdomain, dort liegen auch die Rosskopf-Entwürfe; robots.txt und X-Robots-Tag der Testdomain sperren Suchmaschinen) |
| Privat (Handler, config.php) | `/private/Kniffbit-Website` |
| Backups lokal | `../Kniffbit-Website-Backups` |

- **Unterpfad:** `base_url` in build.py enthält den Unterpfad (`/kniffbit`). build.py erzeugt daraus `public/.htaccess` (Quelle `src/htaccess`, RewriteBase, ErrorDocument) und `<base>` der 404-Seite; serve.py zeigt die Vorschau ebenfalls unter `/kniffbit/`. Beim Livegang `base_url` auf die eigene Domain ohne Unterpfad, `WEB_DIR`/`SITE_URL` in deploy.sh anpassen.
- Im F.C-Testordner darf deploy.sh nur genau `TEST_SUBDIR` und nur mit `NOINDEX=1` beschreiben.
- `NOINDEX=1` (Standard, Testseite): robots.txt „Disallow“ + `X-Robots-Tag: noindex`; offene Punkte nur als Warnung.
- `NOINDEX=0` (Livegang): offene Punkte (`class="todo"`) und Platzhalter in `SITE` blockieren; `SITE_URL` muss `base_url` in build.py entsprechen.
- `FOREIGN_DIRS` in deploy.sh: Ordner der anderen Seiten (Stand 12/2026: F.C, Esther, Max, alexander-fusz.de, mep-training.de, Rosskopf). Kommen Seiten dazu, ergänzen.
- PHP der Domain in Plesk auf 8.5, **open_basedir** wie bei F.C auf `{WEBSPACEROOT}{/}{:}{TMP}{/}{:}{/}var{/}lib{/}php{/}sessions` (sonst 500, weil der private Ordner außerhalb des Docroots liegt).

## Kontaktformular

- Postet an `kontakt.php` → `private/kontakt-handler.php`. Pflicht: Name, Nachricht, Datenschutz-Haken und **Telefon oder E-Mail** (JS prüft vorab, der Handler serverseitig).
- Spamschutz: Honeypot `website`, Zeit-Check über `ts` (unter 3 s = Bot), Ratenbegrenzung 5/Stunde je gesalzenem IP-Hash in `private/var/ratelimit/`. Bei Bot-Verdacht Erfolg vortäuschen.
- Ergebnis-Redirects: `danke` / `kontakt-fehler`.
- **Versandweg offen** (`transport` in config.php): `mail` = PHP mail() über netcup mit Postfach der Domain als Absender (einfach, kein M365 nötig) oder `graph` = Microsoft Graph wie bei F.C (eigenes Postfach, eigene App-Registrierung mit Zertifikat, RBAC for Applications nur für dieses Postfach). Datenschutz Ziffer 7 entsprechend anpassen.
- **Wöchentlicher Selbsttest:** Plesk → Geplante Aufgaben → PHP-Skript, Pfad **ohne** führenden Schrägstrich: `private/Kniffbit-Website/selbsttest.php`, Benachrichtigung nur bei Fehlern. Betreff „[TEST] Wöchentlicher Selbsttest …“, erkannt per HMAC mit `salt`.
- Benötigt PHP ≥ 8.1 mit mbstring (bei `graph` zusätzlich curl, openssl).

## Offene Punkte

- Name, Domain, Telefon, E-Mail, Preise, Zeiten: Platzhalter (siehe `SITE` und gelbe Markierungen).
- Impressum/Datenschutz: Angaben zur Person, Umsatzsteuer, ggf. Handwerkskammer, Versandweg.
- Klärungen vor dem Livegang: `docs/livegang.md`.
