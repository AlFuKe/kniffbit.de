# Vor dem Livegang klären

Nicht Teil der Testseite. Erst wenn alles geklärt ist: `NOINDEX=0` in deploy.sh, Platzhalter in `tools/build.py` (`SITE`) ersetzen, alle gelben Markierungen auflösen.

## Rechtliches und Organisation

- [ ] **Gewerbeanmeldung** (Stadt Kempten), Art der Tätigkeit sauber beschreiben.
- [ ] **Abgrenzung:** IT-Service/Technik-Hilfe ist zulassungsfrei. Grenze zur Elektroinstallation einhalten (nur steckerfertige Geräte, keine Arbeiten an der Hausinstallation, auch bei Smart Home). Kleine Reparaturen (Abfluss, Siphon) als einfache Tätigkeiten; Trinkwasserseite (Armaturen, Eckventile) mit der Handwerkskammer klären.
- [ ] **Elektriker als Partner** in Kempten suchen (Anschluss/Installation macht er, Technik/Einrichtung Kniffbit). Danach auf der Website unter „Was ich nicht mache“ ergänzen: „Dafür arbeite ich mit einem Elektrofachbetrieb aus der Region zusammen.“ Selbst keine Arbeiten an der Hausinstallation, auch nicht „mal eben“ (Bußgeld, Abmahnung, vor allem kein Versicherungsschutz im Schadensfall).
- [ ] **Telefonannahme:** Start mit Kette Handy → Mutter → Mailbox (eigene Kniffbit-Nummer, VoIP). Später Telefonservice (z. B. phonea, Büroservice24, EVE Office, ebuero) oder KI-Assistent. Für Mutter: Spickzettel und Vertraulichkeitserklärung.
- [ ] **Betriebs- bzw. IT-Haftpflicht** (Vermögensschäden, z. B. Datenverlust beim Kunden; Sachschäden an Geräten).
- [ ] **Datenschutz beim Kunden:** Umgang mit Zugriff auf fremde Daten/Geräte; für Betriebe ggf. AV-Vertrag (Art. 28 DSGVO) als Vorlage bereithalten. Fernwartung nur mit DSGVO-tauglichem Werkzeug.
- [ ] **Nebentätigkeit:** Vereinbarkeit mit Hauptberuf und F.C (Arbeitsvertrag, Wettbewerb, Zeitumfang).
- [ ] **Umsatzsteuer:** Kleinunternehmerregelung (§ 19 UStG) ja/nein; Angabe im Impressum und bei den Preisen.
- [ ] **Preise und Anfahrt:** Stundensatz, Taktung, Mindestdauer, Anfahrtspauschale, Einzugsgebiet/Radius.
- [ ] **Zahlungsweg** und Rechnungsvorlage.

## Technik

- [ ] Name festlegen (Favorit: Kniffbit, kniffbit.de/.com am 11.12.2026 frei; DPMA-Markenrecherche) → `SITE["name"]`, `SITE_NAME_IS_WORKING_TITLE = False`, Logo-Text, ggf. Icon.
- [ ] Domain registrieren (netcup), in Plesk anlegen, SSL (Let's Encrypt), PHP 8.5, open_basedir.
- [ ] `WEB_DIR`, `SITE_URL` in deploy.sh; `base_url` in build.py; www-Regel in `public/.htaccess` aktivieren.
- [ ] Postfach der Domain anlegen; Versandweg entscheiden (`mail` oder `graph`); `config.php` auf dem Server.
- [ ] Plesk-Aufgabe Selbsttest einrichten.
- [ ] Telefonnummer (eigene Nummer für den Service?) und E-Mail eintragen.
- [ ] **KI-Telefonassistent** (Anrufe annehmen, Anliegen aufnehmen, Zusammenfassung per E-Mail/SMS, Rückruf abends). Recherche 12/2026: Einstieg ca. 39–120 € netto/Monat, z. B. IONOS (ab 39 € für 30 Anrufe, dann ca. 0,49 €/Anruf), Placetel AI (69 €/24 Mon. bzw. 79 € monatlich, 750 Min.), fonio Solo (ca. 99–119 €, 1.000 Min., Setup-Paket optional). Preise vor Abschluss direkt beim Anbieter bestätigen lassen.
  - Pflicht: Hinweis zu Gesprächsbeginn, dass eine KI spricht (EU AI Act Art. 50, seit 08/2026), AVV mit dem Anbieter, Server in der EU, Datenschutzerklärung um Abschnitt „Telefonannahme durch KI-Assistenten“ ergänzen.
  - Kurze Laufzeit wählen (monatlich kündbar), Testphase nutzen, Kündigungs- und Überziehungsregeln schriftlich.
  - Kein Chat-Widget auf der Website (externe Ressource, widerspricht CSP/DSGVO-Regeln); dort übernimmt das Formular die strukturierte Aufnahme.
- [ ] Datenschutz: AVV netcup prüfen, Ziffer 7 an Versandweg anpassen, Stand-Datum.
- [ ] Optional: Google-Unternehmensprofil (Servicegebiet ohne Adresse möglich).
