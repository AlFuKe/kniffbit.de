<?php
// Einstiegspunkt des Kontaktformulars. Logik und config.php (Zugangsdaten) liegen im privaten Ordner
// außerhalb des Web-Roots. deploy.sh setzt den Pfad beim Deploy auf den relativen Pfad zum privaten Ordner.
declare(strict_types=1);

const PRIVATE_DIR = __DIR__ . '/../private';

require PRIVATE_DIR . '/kontakt-handler.php';
