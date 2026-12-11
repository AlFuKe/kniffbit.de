<?php
/**
 * Vorlage für config.php – NICHT die echten Zugangsdaten hier eintragen.
 *
 * Auf dem Server: Kopie als config.php in den privaten Ordner (außerhalb des Web-Roots)
 * legen, Werte eintragen, Rechte auf 600 setzen. config.php ist per .gitignore vom Repo
 * ausgeschlossen und wird von deploy.sh nie übertragen oder überschrieben.
 */
return [
    // Öffentliche Adresse der Seite (für Betreff und Selbsttest), ohne / am Ende
    'site_url' => 'https://www.example.com',

    // Versandweg: 'mail' = PHP mail() über den netcup-Mailserver (Postfach der Domain bei netcup),
    //             'graph' = Microsoft Graph (Microsoft 365, eigene App-Registrierung, wie bei F.C)
    'transport' => 'mail',

    // Nur für 'mail': Absender, ein echtes Postfach der Domain bei netcup (SPF/DKIM der Domain passen dann)
    'from' => 'website@example.com',

    // Nur für 'graph': App-Registrierung in Entra ID mit Zertifikat;
    // Senderecht per Exchange "RBAC for Applications" nur für das Website-Postfach.
    'graph' => [
        'tenant'    => '00000000-0000-0000-0000-000000000000',
        'client_id' => '00000000-0000-0000-0000-000000000000',
        'mailbox'   => 'website@example.com',
        'cert'      => "-----BEGIN CERTIFICATE-----\n...\n-----END CERTIFICATE-----",
        'key'       => "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----",
    ],

    // Empfänger der Anfragen
    'to' => 'kontakt@example.com',

    // Spamschutz
    'min_seconds' => 3,                                // Formular schneller abgeschickt = Bot
    'rate_limit'  => ['max' => 5, 'window' => 3600],   // max. Anfragen je IP und Zeitfenster (Sekunden)
    'salt'        => 'CHANGE_ME_RANDOM_STRING',        // für IP-Hash und Selbsttest, z. B.: openssl rand -hex 32
];
