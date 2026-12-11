<?php
/**
 * Verarbeitet Kontaktanfragen und versendet sie per E-Mail. Versandweg laut config.php ('transport'):
 *   'mail'  – PHP mail() über den Mailserver des Webhostings (netcup), Absender = Postfach der Domain
 *   'graph' – Microsoft Graph (Microsoft 365, App-Anmeldung per Zertifikat, Senderecht nur für das Website-Postfach)
 * Wird von public/kontakt.php eingebunden. Liegt außerhalb des Web-Roots.
 *
 * Spamschutz: Honeypot-Feld, Zeit-Check (per JS gesetzter Zeitstempel), Ratenbegrenzung je gesalzenem IP-Hash.
 * Bei Bot-Verdacht wird Erfolg vorgetäuscht. Keine Cookies, keine Speicherung der Anfragen auf dem Server.
 */

declare(strict_types=1);

const SLOTS = [
    'werktag-abend'      => 'Werktags abends',
    'samstag-vormittag'  => 'Samstag vormittags',
    'samstag-nachmittag' => 'Samstag nachmittags',
    'werktag-tag'        => 'Werktags tagsüber',
];

const TOPICS = [
    'allgemein' => 'Etwas anderes',
    'netzwerk'  => 'WLAN und Netzwerk',
    'pc'        => 'PC und Laptop',
    'handy'     => 'Handy und Tablet',
    'geraete'   => 'Drucker, Fernseher, Smart Home',
    'betrieb'   => 'Büro oder Betrieb',
    'reparatur' => 'Kleine Reparatur',
    'challenge' => 'Challenge',
];

function redirect_to(string $page): never
{
    header('Location: ' . $page, true, 303);
    header('Cache-Control: no-store');
    exit;
}

/** Einzeilige Eingabe: trimmen, Steuerzeichen (inkl. CR/LF gegen Header-Injection) entfernen, kürzen. */
function line(string $key, int $max): string
{
    $v = is_string($_POST[$key] ?? null) ? $_POST[$key] : '';
    $v = preg_replace('/[\x00-\x1F\x7F]+/u', ' ', $v) ?? '';
    return mb_substr(trim($v), 0, $max);
}

/** Mehrzeilige Eingabe: Zeilenumbrüche erlaubt, sonstige Steuerzeichen raus. */
function text(string $key, int $max): string
{
    $v = is_string($_POST[$key] ?? null) ? $_POST[$key] : '';
    $v = str_replace(["\r\n", "\r"], "\n", $v);
    $v = preg_replace('/[\x00-\x08\x0B-\x1F\x7F]+/u', '', $v) ?? '';
    return mb_substr(trim($v), 0, $max);
}

/** Einfache Ratenbegrenzung: Zeitstempel je gesalzenem IP-Hash in private/var/ratelimit. */
function rate_limited(array $cfg): bool
{
    $dir = __DIR__ . '/var/ratelimit';
    if (!is_dir($dir) && !@mkdir($dir, 0700, true)) {
        return false; // im Zweifel nicht blockieren
    }
    $ip   = $_SERVER['REMOTE_ADDR'] ?? '0.0.0.0';
    $file = $dir . '/' . hash('sha256', $cfg['salt'] . '|' . $ip);
    $now  = time();
    $win  = (int) $cfg['rate_limit']['window'];

    $fh = @fopen($file, 'c+');
    if (!$fh) {
        return false;
    }
    flock($fh, LOCK_EX);
    $hits = array_filter(
        array_map('intval', explode(',', (string) stream_get_contents($fh))),
        static fn (int $t): bool => $t > $now - $win
    );
    $blocked = count($hits) >= (int) $cfg['rate_limit']['max'];
    if (!$blocked) {
        $hits[] = $now;
    }
    ftruncate($fh, 0);
    rewind($fh);
    fwrite($fh, implode(',', $hits));
    flock($fh, LOCK_UN);
    fclose($fh);

    // Gelegentlich alte Einträge aufräumen
    if (random_int(1, 50) === 1) {
        foreach (glob($dir . '/*') ?: [] as $f) {
            if (filemtime($f) < $now - $win) {
                @unlink($f);
            }
        }
    }
    return $blocked;
}

// ---------------------------------------------------------------------------
// Versand über PHP mail() (Mailserver des Webhostings)
// ---------------------------------------------------------------------------

function mail_send(array $cfg, string $subject, string $body, string $replyTo): void
{
    $from = (string) $cfg['from'];
    if (filter_var($from, FILTER_VALIDATE_EMAIL) === false) {
        throw new RuntimeException('config: from ungültig');
    }
    $headers = [
        'From'                      => $from,
        'MIME-Version'              => '1.0',
        'Content-Type'              => 'text/plain; charset=UTF-8',
        'Content-Transfer-Encoding' => '8bit',
        'X-Mailer'                  => 'Website-Kontaktformular',
    ];
    if ($replyTo !== '') {
        $headers['Reply-To'] = $replyTo; // bereits per FILTER_VALIDATE_EMAIL geprüft, ohne CR/LF
    }
    $ok = mail(
        (string) $cfg['to'],
        mb_encode_mimeheader($subject, 'UTF-8', 'Q'),
        $body,
        $headers,
        '-f' . $from // Envelope-Absender = Postfach der Domain (SPF)
    );
    if (!$ok) {
        throw new RuntimeException('mail() fehlgeschlagen');
    }
}

// ---------------------------------------------------------------------------
// Versand über Microsoft Graph (übernommen von der F.C-Seite)
// ---------------------------------------------------------------------------

/** Base64url ohne Padding (für JWT). */
function b64url(string $data): string
{
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

/** HTTPS-POST, liefert [Statuscode, Antworttext]. */
function http_post(string $url, string $body, array $headers): array
{
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_POST           => true,
        CURLOPT_POSTFIELDS     => $body,
        CURLOPT_HTTPHEADER     => $headers,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT        => 15,
    ]);
    $res  = curl_exec($ch);
    $code = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
    $err  = curl_error($ch);
    curl_close($ch);
    if ($res === false) {
        throw new RuntimeException('HTTP-Fehler: ' . $err);
    }
    return [$code, (string) $res];
}

/** Zugriffstoken für Microsoft Graph per Client-Credentials mit Zertifikat (signierte Client-Assertion). */
function graph_token(array $g): string
{
    $der = base64_decode(preg_replace('/-----[^-]+-----|\s+/', '', $g['cert']) ?? '');
    $tokenUrl = 'https://login.microsoftonline.com/' . $g['tenant'] . '/oauth2/v2.0/token';
    $now = time();
    $header  = ['alg' => 'RS256', 'typ' => 'JWT', 'x5t' => b64url(sha1($der, true))];
    $payload = [
        'aud' => $tokenUrl, 'iss' => $g['client_id'], 'sub' => $g['client_id'],
        'jti' => bin2hex(random_bytes(16)), 'nbf' => $now - 60, 'exp' => $now + 300,
    ];
    $unsigned = b64url(json_encode($header)) . '.' . b64url(json_encode($payload));
    if (!openssl_sign($unsigned, $sig, $g['key'], OPENSSL_ALGO_SHA256)) {
        throw new RuntimeException('Signatur fehlgeschlagen');
    }
    [$code, $res] = http_post($tokenUrl, http_build_query([
        'client_id'             => $g['client_id'],
        'scope'                 => 'https://graph.microsoft.com/.default',
        'grant_type'            => 'client_credentials',
        'client_assertion_type' => 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer',
        'client_assertion'      => $unsigned . '.' . b64url($sig),
    ]), ['Content-Type: application/x-www-form-urlencoded']);
    $data = json_decode($res, true);
    if ($code !== 200 || empty($data['access_token'])) {
        throw new RuntimeException('Token-Fehler ' . $code . ': ' . ($data['error'] ?? '') . ' ' . substr((string) ($data['error_description'] ?? ''), 0, 200));
    }
    return $data['access_token'];
}

/** Sendet eine Text-Mail aus dem Website-Postfach. */
function graph_send(array $cfg, string $subject, string $body, string $replyTo, string $replyName): void
{
    $g = $cfg['graph'];
    $msg = [
        'message' => [
            'subject'      => $subject,
            'body'         => ['contentType' => 'Text', 'content' => $body],
            'toRecipients' => [['emailAddress' => ['address' => $cfg['to']]]],
        ],
        'saveToSentItems' => false,
    ];
    if ($replyTo !== '') {
        $msg['message']['replyTo'] = [['emailAddress' => ['address' => $replyTo, 'name' => $replyName]]];
    }
    [$code, $res] = http_post(
        'https://graph.microsoft.com/v1.0/users/' . rawurlencode($g['mailbox']) . '/sendMail',
        json_encode($msg, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE | JSON_THROW_ON_ERROR),
        ['Authorization: Bearer ' . graph_token($g), 'Content-Type: application/json']
    );
    if ($code !== 202) {
        $data = json_decode($res, true);
        throw new RuntimeException('sendMail-Fehler ' . $code . ': ' . ($data['error']['code'] ?? '') . ' ' . substr((string) ($data['error']['message'] ?? ''), 0, 200));
    }
}

// ---------------------------------------------------------------------------

if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    redirect_to('kontakt');
}

$configFile = __DIR__ . '/config.php';
if (!is_file($configFile)) {
    error_log('kontakt: config.php fehlt');
    redirect_to('kontakt-fehler');
}
$cfg = require $configFile;

// 1) Honeypot: ausgefüllt = Bot. Erfolg vortäuschen, nichts senden.
if (line('website', 200) !== '') {
    redirect_to('danke');
}

// 2) Zeit-Check: nur wenn JS den Zeitstempel gesetzt hat (ohne JS bleibt das Formular nutzbar).
$ts = line('ts', 20);
if ($ts !== '' && ctype_digit($ts) && (time() - (int) $ts) < (int) $cfg['min_seconds']) {
    redirect_to('danke');
}

// 3) Validierung: Name, Nachricht, Einwilligung und mindestens Telefon oder gültige E-Mail
$name     = line('name', 120);
$email    = line('email', 200);
$phone    = line('telefon', 50);
$place    = line('ort', 80);
$topicKey = line('thema', 50);
$message  = text('nachricht', 5000);
$slot     = SLOTS[line('zeitfenster', 30)] ?? 'egal, bald';
$wishDay  = line('wunschtag', 80);
$consent  = line('datenschutz', 5) === '1';

$emailValid = $email !== '' && filter_var($email, FILTER_VALIDATE_EMAIL) !== false;
$topic = TOPICS[$topicKey] ?? TOPICS['allgemein'];

$valid = $name !== ''
    && $message !== ''
    && $consent
    && ($emailValid || ($email === '' && preg_match('/\d{4,}/', preg_replace('/\D+/', '', $phone) ?? '')));

if (!$valid) {
    redirect_to('kontakt-fehler');
}

// 4) Ratenbegrenzung
if (rate_limited($cfg)) {
    redirect_to('kontakt-fehler');
}

// 5) Mail zusammenbauen
// Wöchentlicher Selbsttest (private/selbsttest.php) weist sich mit einem aus dem Salt abgeleiteten Wert aus.
$selftest = hash_equals(hash_hmac('sha256', 'selbsttest', (string) $cfg['salt']), line('selbsttest', 64));
$host = (string) parse_url((string) $cfg['site_url'], PHP_URL_HOST);
$lines = [
    ($selftest ? '[TEST] ' : '') . 'Neue Anfrage über ' . $host,
    '',
    'Thema:     ' . $topic,
    'Name:      ' . $name,
    'Telefon:   ' . ($phone !== '' ? $phone : '–'),
    'E-Mail:    ' . ($email !== '' ? $email : '–'),
    'Ort:       ' . ($place !== '' ? $place : '–'),
    'Wunsch:    ' . $slot . ($wishDay !== '' ? ', ' . $wishDay : ''),
    'Zeitpunkt: ' . date('d.m.Y H:i'),
    '',
    'Was funktioniert nicht:',
    $message,
];

$subject = $selftest
    ? '[TEST] Wöchentlicher Selbsttest Kontaktformular – kann gelöscht werden'
    : '[Website] ' . $topic . ' – ' . $name . ($place !== '' ? ' (' . $place . ')' : '');

// 6) Versand
try {
    $replyTo = $emailValid ? $email : '';
    if (($cfg['transport'] ?? 'mail') === 'graph') {
        graph_send($cfg, $subject, implode("\n", $lines), $replyTo, $name);
    } else {
        mail_send($cfg, $subject, implode("\n", $lines), $replyTo);
    }
} catch (Throwable $e) {
    // Nur technische Fehlermeldung loggen, keine Formularinhalte
    error_log('kontakt: Versand fehlgeschlagen: ' . $e->getMessage());
    redirect_to('kontakt-fehler');
}

redirect_to('danke');
