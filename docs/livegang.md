# Vor dem Livegang klären

Nicht Teil der Testseite. Erst wenn alles geklärt ist: `NOINDEX=0` in deploy.sh, Platzhalter in `tools/build.py` (`SITE`) ersetzen, alle gelben Markierungen auflösen.

## Rechtliches und Organisation

- [ ] **Gewerbeanmeldung** (Stadt Kempten), Art der Tätigkeit sauber beschreiben.
- [ ] **Abgrenzung zum Handwerk:** welche Tätigkeiten zulassungsfrei sind (Anlage B HwO bzw. handwerksähnlich, „Minderhandwerk“/einfache Tätigkeiten) und was zulassungspflichtig wäre (Anlage A, z. B. Elektro, Installateur). Bei der Handwerkskammer Schwaben nachfragen. Danach Liste „Was ich nicht mache“ und Karte „Anbringen und Montieren“ (Lampen) anpassen.
- [ ] **Betriebshaftpflicht** (inkl. Schäden an fremden Sachen / Bearbeitungsschäden, Schlüsselverlust).
- [ ] **Nebentätigkeit:** Vereinbarkeit mit Hauptberuf und F.C (Arbeitsvertrag, Wettbewerb, Zeitumfang).
- [ ] **Umsatzsteuer:** Kleinunternehmerregelung (§ 19 UStG) ja/nein; Angabe im Impressum und bei den Preisen.
- [ ] **Preise und Anfahrt:** Stundensatz, Taktung, Mindestdauer, Anfahrtspauschale, Einzugsgebiet/Radius.
- [ ] **Zahlungsweg** und Rechnungsvorlage.

## Technik

- [ ] Name festlegen → `SITE["name"]`, `SITE_NAME_IS_WORKING_TITLE = False`, Logo-Text, ggf. Icon.
- [ ] Domain registrieren (netcup), in Plesk anlegen, SSL (Let's Encrypt), PHP 8.5, open_basedir.
- [ ] `WEB_DIR`, `SITE_URL` in deploy.sh; `base_url` in build.py; www-Regel in `public/.htaccess` aktivieren.
- [ ] Postfach der Domain anlegen; Versandweg entscheiden (`mail` oder `graph`); `config.php` auf dem Server.
- [ ] Plesk-Aufgabe Selbsttest einrichten.
- [ ] Telefonnummer (eigene Nummer für den Service?) und E-Mail eintragen.
- [ ] Datenschutz: AVV netcup prüfen, Ziffer 7 an Versandweg anpassen, Stand-Datum.
- [ ] Optional: Google-Unternehmensprofil (Servicegebiet ohne Adresse möglich).
