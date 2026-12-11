<?php
/**
 * Wöchentlicher Selbsttest des Kontaktformulars (Plesk-Aufgabe, z. B. dienstags 10:00 Uhr).
 * Plesk → Geplante Aufgaben → PHP-Skript, Pfad OHNE führenden Schrägstrich:
 *   private/Reparatur-Website/selbsttest.php
 *
 * Schickt eine echte Anfrage über <site_url>/kontakt.php – also genau den Weg, den Besucher nehmen
 * (Webserver → PHP → Versand → Postfach laut config.php 'to').
 * Kommt keine Mail „[TEST] Wöchentlicher Selbsttest …“ an, stimmt etwas nicht.
 * Bei einem erkennbaren Fehler endet das Skript mit Code 1, dann meldet Plesk den Fehler zusätzlich.
 */
declare(strict_types=1);

$cfg  = require __DIR__ . '/config.php';
$url  = rtrim((string) $cfg['site_url'], '/') . '/kontakt.php';
$data = [
    'selbsttest'  => hash_hmac('sha256', 'selbsttest', (string) $cfg['salt']), // Betreff „[TEST] …“
    'thema'       => 'allgemein',
    'name'        => 'Wöchentlicher Selbsttest',
    'email'       => (string) $cfg['to'],
    'datenschutz' => '1',
    'website'     => '',
    'nachricht'   => "Automatischer Test des Kontaktformulars auf " . $cfg['site_url'] . ".\n"
                   . "Wenn diese Mail ankommt, funktioniert das Formular. Sie kann gelöscht werden.",
];

$ch = curl_init($url);
curl_setopt_array($ch, [
    CURLOPT_POST           => true,
    CURLOPT_POSTFIELDS     => http_build_query($data),
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_FOLLOWLOCATION => false,
    CURLOPT_TIMEOUT        => 30,
    CURLOPT_USERAGENT      => 'Website-Selbsttest',
]);
curl_exec($ch);
$code     = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
$location = (string) curl_getinfo($ch, CURLINFO_REDIRECT_URL);
$err      = curl_error($ch);
curl_close($ch);

if ($code === 303 && str_ends_with($location, '/danke')) {
    echo 'OK: Testanfrage gesendet (' . date('d.m.Y H:i') . ")\n";
    exit(0);
}

fwrite(STDERR, 'FEHLER: Kontaktformular-Selbsttest fehlgeschlagen. HTTP ' . $code
    . ($location !== '' ? ' → ' . $location : '') . ($err !== '' ? ' (' . $err . ')' : '') . "\n");
exit(1);
