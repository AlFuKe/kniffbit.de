#!/usr/bin/env bash
# Deployment Kniffbit-Website → netcup Webhosting (Plesk, chroot-SSH)
# Vorlage: deploy.sh der F.C-Website, angepasst (Schutz der anderen Seiten im Paket, Testmodus).
#
#   ./deploy.sh --setup   Einmalig: Bare-Repo und Ordner auf dem Server anlegen, Git-Remote eintragen
#   ./deploy.sh           Deploy (mit Rückfrage)
#   ./deploy.sh --yes     Deploy ohne Rückfrage
#
# Ablauf Deploy:
#   1. Prüfungen lokal: Branch, sauberer Arbeitsstand, Build aktuell, keine Zugangsdaten im Repo
#   2. git push ins Bare-Repo auf dem Server (außerhalb des Web-Ordners)
#   3. Auf dem Server: Export des Commits in ein Temp-Verzeichnis, public/ → Web-Ordner,
#      private/ → privater Ordner (config.php wird nie angefasst). Dateien, die seit dem
#      letzten Deploy aus dem Repo entfernt wurden, werden auch auf dem Server gelöscht –
#      alle anderen Dateien im Web-Ordner bleiben unberührt.
#   4. Git-Bundle mit Datum lokal (nur die letzten KEEP_BUNDLES), zusätzlich push zu GitHub (origin), falls eingerichtet
#
# Schutz der anderen Seiten im Paket (F.C, Esther, Max, alexander-fusz.de):
#   - WEB_DIR/PRIVATE_DIR/REMOTE_REPO dürfen keine Platzhalter und keine fremden Ordner sein (FOREIGN_DIRS)
#   - Der Web-Ordner bekommt beim ersten Deploy die Marke .projekt; steht dort ein anderes Projekt, Abbruch.
#
# NOINDEX=1 (Testseite): Suchmaschinen ausgesperrt, offene Punkte (class="todo") nur als Warnung.
# NOINDEX=0 (Livegang):  offene Punkte und Platzhalter in den Betriebsdaten blockieren den Deploy.
#
# Warum kein rsync: netcups chroot-SSH stellt kein rsync bereit (rsync braucht beide Seiten).
# Stattdessen übernimmt git den Abgleich (Löschen per git diff zwischen altem und neuem Stand).
# Lokal werden nur git, ssh und python benötigt.

set -euo pipefail

# ---------------------------------------------------------------------------
# Konfiguration
# ---------------------------------------------------------------------------
SSH_USER="hosting176462"
SSH_HOST="ae894.netcup.net"
SSH_PORT="22"
SSH_KEY="$HOME/.ssh/fc_netcup_ed25519"      # gleicher Hosting-Zugang wie F.C; öffentlicher Teil liegt in /.ssh/authorized_keys

# Pfade in der chroot-SSH-Umgebung (/ = Basisverzeichnis des Webhostings, nicht öffentlich)
PROJECT="Kniffbit-Website"                 # Projektname (Ordner, Repo, Bundles, Marke .projekt)
REMOTE_REPO="/git/${PROJECT}.git"           # Bare-Repo
WEB_DIR="/test.fusz-consulting.de/httpdocs/kniffbit"   # Testseite: Unterordner der F.C-Testdomain (Livegang: eigene Domain)
PRIVATE_DIR="/private/${PROJECT}"           # Handler, config.php
LOCAL_BACKUP_DIR="../${PROJECT}-Backups"    # Git-Bundles lokal (außerhalb des Repos)
KEEP_BUNDLES=10
BRANCH="main"
REMOTE_NAME="server"
SITE_URL="https://test.fusz-consulting.de/kniffbit"     # muss zu base_url in tools/build.py passen
NOINDEX=1                                   # 1 = Test-Seite: Suchmaschinen aussperren. Beim Livegang auf 0 setzen.

# Einzige erlaubte Ausnahme: der eigene Unterordner auf der F.C-Testdomain (nur Testmodus, nur dieser Ordner)
TEST_SUBDIR="/test.fusz-consulting.de/httpdocs/kniffbit"

# Ordner der anderen Seiten im Paket – hier wird nie hineingeschrieben
FOREIGN_DIRS=(/fusz-consulting.de /test.fusz-consulting.de /esther-fusz.de /alexander-fusz.de /max-fusz.de /mep-training.de
              /git/F.C-Website.git /git/Dr-Rosskopf-Website.git
              /private/F.C-Website /private/Dr-Rosskopf-Website /private/Esther-Website)   # Stand Server 12/2026
# ---------------------------------------------------------------------------

cd "$(dirname "$0")"

red()   { printf '\033[31m%s\033[0m\n' "$*"; }
green() { printf '\033[32m%s\033[0m\n' "$*"; }
bold()  { printf '\033[1m%s\033[0m\n' "$*"; }
die()   { red "FEHLER: $*"; exit 1; }

[[ -f "$SSH_KEY" ]] || die "SSH-Schlüssel $SSH_KEY fehlt."
PY=$(command -v python || command -v python3 || true)
[[ -n "$PY" ]] || die "Python nicht gefunden (für tools/build.py benötigt)."

# Ziele prüfen: keine Platzhalter, keine fremden Ordner
for v in WEB_DIR PRIVATE_DIR REMOTE_REPO SITE_URL; do
  [[ "${!v}" == *PLATZHALTER* ]] && die "$v ist noch ein Platzhalter (${!v}). Erst Domain/Ordner festlegen."
done
if [[ "$WEB_DIR" == "$TEST_SUBDIR" && "$NOINDEX" != "1" ]]; then
  die "Im F.C-Testordner nur im Testmodus (NOINDEX=1). Für den Livegang eigene Domain eintragen."
fi
for f in "${FOREIGN_DIRS[@]}"; do
  for v in WEB_DIR PRIVATE_DIR REMOTE_REPO; do
    [[ "$v" == WEB_DIR && "$WEB_DIR" == "$TEST_SUBDIR" ]] && continue
    [[ "${!v}" == "$f" || "${!v}" == "$f"/* ]] && die "$v ($(printf %s "${!v}")) liegt im Ordner einer anderen Seite ($f)."
  done
done
case "$WEB_DIR" in /*/httpdocs|/*/httpdocs/*) ;; *) die "WEB_DIR sieht nicht nach einem Plesk-Web-Ordner aus: $WEB_DIR" ;; esac

SSH_TARGET="${SSH_USER}@${SSH_HOST}"
SSH=(ssh -i "$SSH_KEY" -o IdentitiesOnly=yes -p "$SSH_PORT" -o BatchMode=yes -o ConnectTimeout=15 "$SSH_TARGET")
export GIT_SSH_COMMAND="ssh -i \"$SSH_KEY\" -o IdentitiesOnly=yes -o BatchMode=yes"
REMOTE_URL="ssh://${SSH_TARGET}:${SSH_PORT}${REMOTE_REPO}"

# Pfad vom Web-Ordner zum privaten Ordner, relativ – PHP läuft nicht im chroot und sieht andere absolute Pfade
PRIVATE_REL=$("$PY" -c "import posixpath,sys; print(posixpath.relpath(sys.argv[1], sys.argv[2]))" "$PRIVATE_DIR" "$WEB_DIR")

# Variablen sicher an das Remote-Skript übergeben
remote_env() {
  printf 'PROJECT=%q REMOTE_REPO=%q WEB_DIR=%q PRIVATE_DIR=%q PRIVATE_REL=%q BRANCH=%q NOINDEX=%q' \
    "$PROJECT" "$REMOTE_REPO" "$WEB_DIR" "$PRIVATE_DIR" "$PRIVATE_REL" "$BRANCH" "$NOINDEX"
}

# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------
if [[ "${1:-}" == "--setup" ]]; then
  bold "Setup auf $SSH_TARGET"
  "${SSH[@]}" "$(remote_env) bash -s" <<'REMOTE'
set -euo pipefail
command -v git >/dev/null || { echo "git fehlt auf dem Server"; exit 1; }
if [[ ! -d "$REMOTE_REPO" ]]; then
  mkdir -p "$REMOTE_REPO"
  git init --bare "$REMOTE_REPO" >/dev/null
  git --git-dir="$REMOTE_REPO" symbolic-ref HEAD "refs/heads/$BRANCH"
  echo "Bare-Repo angelegt: $REMOTE_REPO"
else
  echo "Bare-Repo existiert bereits: $REMOTE_REPO"
fi
[[ -d "$(dirname "$WEB_DIR")" ]] || { echo "Domain-Ordner $(dirname "$WEB_DIR") fehlt – erst die (Sub-)Domain in Plesk anlegen."; exit 1; }
if [[ -f "$WEB_DIR/.projekt" && "$(cat "$WEB_DIR/.projekt")" != "$PROJECT" ]]; then
  echo "ABBRUCH: $WEB_DIR gehört zu Projekt '$(cat "$WEB_DIR/.projekt")'."; exit 1
fi
mkdir -p "$PRIVATE_DIR" "$WEB_DIR"
chmod 700 "$PRIVATE_DIR" "$(dirname "$REMOTE_REPO")"
echo "Inhalt von $WEB_DIR (Plesk-Standarddateien werden beim ersten Deploy überschrieben bzw. bleiben liegen):"
ls -la "$WEB_DIR"
echo "Ordner bereit: $PRIVATE_DIR, $WEB_DIR"
[[ -f "$PRIVATE_DIR/config.php" ]] || echo "HINWEIS: $PRIVATE_DIR/config.php fehlt noch (Zugangsdaten Mailversand)."
REMOTE
  if git remote get-url "$REMOTE_NAME" >/dev/null 2>&1; then
    git remote set-url "$REMOTE_NAME" "$REMOTE_URL"
  else
    git remote add "$REMOTE_NAME" "$REMOTE_URL"
  fi
  green "Git-Remote '$REMOTE_NAME' → $REMOTE_URL"
  exit 0
fi

# ---------------------------------------------------------------------------
# Prüfungen
# ---------------------------------------------------------------------------
bold "Prüfungen"

current_branch=$(git rev-parse --abbrev-ref HEAD)
[[ "$current_branch" == "$BRANCH" ]] || die "Aktueller Branch ist '$current_branch', erwartet '$BRANCH'."

git ls-files --error-unmatch private/config.php >/dev/null 2>&1 \
  && die "private/config.php ist im Repo! Mit 'git rm --cached private/config.php' entfernen."
if git grep -nE "'pass'[[:space:]]*=>" -- private/ | grep -v "CHANGE_ME" >/dev/null; then
  die "Möglicherweise echtes Passwort in einer versionierten Datei unter private/ gefunden."
fi

"$PY" tools/build.py --check >/dev/null || die "public/ ist nicht aktuell. 'python tools/build.py' ausführen und committen."

# Offene Punkte (gelbe <mark class="todo">) und Platzhalter dürfen nie live gehen; im Testmodus nur Warnung
if grep -l 'class="todo"' public/*.html >/dev/null 2>&1; then
  if [[ "$NOINDEX" == "1" ]]; then
    red "Hinweis: offene Punkte (todo) in $(grep -l 'class="todo"' public/*.html | wc -l) Seite(n) – im Testmodus erlaubt."
  else
    grep -l 'class="todo"' public/*.html
    die "Offene Punkte (class=\"todo\") in den Seiten – erst klären, dann live gehen."
  fi
fi
if [[ "$NOINDEX" != "1" ]]; then
  "$PY" tools/build.py --live-check || die "Betriebsdaten unvollständig (siehe oben)."
fi
grep -q "\"base_url\": \"$SITE_URL\"" tools/build.py || die "SITE_URL ($SITE_URL) passt nicht zu base_url in tools/build.py."

[[ -z "$(git status --porcelain)" ]] || { git status --short; die "Arbeitsverzeichnis nicht sauber. Erst committen."; }

git remote get-url "$REMOTE_NAME" >/dev/null 2>&1 || die "Git-Remote '$REMOTE_NAME' fehlt. Erst './deploy.sh --setup' ausführen."

commit=$(git rev-parse --short HEAD)
green "OK – Commit $commit: $(git log -1 --format=%s)"

echo
bold "Deploy-Ziel"
echo "  Server:       $SSH_TARGET (Port $SSH_PORT)"
echo "  Repo:         $REMOTE_REPO"
echo "  Web-Ordner:   $WEB_DIR  → $SITE_URL"
echo "  Privat:       $PRIVATE_DIR"
echo "  Backups:      lokal $LOCAL_BACKUP_DIR (letzte $KEEP_BUNDLES) + GitHub (origin)"
[[ "$NOINDEX" == "1" ]] && echo "  Modus:        TEST (Suchmaschinen ausgesperrt)"
echo

if [[ "${1:-}" != "--yes" ]]; then
  read -r -p "Jetzt deployen? [j/N] " answer
  [[ "$answer" =~ ^[jJyY]$ ]] || { echo "Abgebrochen."; exit 0; }
fi

# ---------------------------------------------------------------------------
# 1. Push
# ---------------------------------------------------------------------------
bold "1/2 git push → $REMOTE_NAME"
git push "$REMOTE_NAME" "$BRANCH"

# ---------------------------------------------------------------------------
# 2. Auf dem Server: Dateien abgleichen
# ---------------------------------------------------------------------------
bold "2/2 Dateien auf dem Server abgleichen"
"${SSH[@]}" "$(remote_env) bash -s" <<'REMOTE'
set -euo pipefail
GIT=(git --git-dir="$REMOTE_REPO")
NEW=$("${GIT[@]}" rev-parse "$BRANCH")
STATE="$PRIVATE_DIR/.deployed-commit"
OLD=$(cat "$STATE" 2>/dev/null || true)

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
"${GIT[@]}" archive "$BRANCH" public private | tar -x -C "$TMP"

# Projektmarke: nie in den Web-Ordner eines anderen Projekts schreiben
if [[ -f "$WEB_DIR/.projekt" && "$(cat "$WEB_DIR/.projekt")" != "$PROJECT" ]]; then
  echo "ABBRUCH: $WEB_DIR gehört zu Projekt '$(cat "$WEB_DIR/.projekt")'."; exit 1
fi

# Neue und geänderte Dateien übernehmen
mkdir -p "$WEB_DIR" "$PRIVATE_DIR"
echo "$PROJECT" > "$WEB_DIR/.projekt"
cp -R "$TMP/public/." "$WEB_DIR/"
cp -R "$TMP/private/." "$PRIVATE_DIR/"

# Seit dem letzten Deploy gelöschte bzw. umbenannte Dateien entfernen (nur eigene, config.php nie)
removed=0
if [[ -n "$OLD" ]] && "${GIT[@]}" cat-file -e "$OLD^{commit}" 2>/dev/null; then
  # Liste in eine Datei (kein /dev/fd im chroot, daher keine Prozess-Substitution)
  "${GIT[@]}" diff --no-renames --name-only --diff-filter=D "$OLD" "$NEW" -- public private > "$TMP/.deleted"
  while IFS= read -r f; do
    case "$f" in
      public/*)  target="$WEB_DIR/${f#public/}" ;;
      private/config.php) continue ;;
      private/*) target="$PRIVATE_DIR/${f#private/}" ;;
      *) continue ;;
    esac
    if [[ -f "$target" ]]; then rm -f -- "$target"; echo "Entfernt: $target"; removed=$((removed + 1)); fi
  done < "$TMP/.deleted"
fi

# kontakt.php: relativer Pfad zum privaten Ordner (PHP sieht andere absolute Pfade als die SSH-Umgebung)
sed -i "s#^const PRIVATE_DIR = .*#const PRIVATE_DIR = __DIR__ . '/${PRIVATE_REL}';#" "$WEB_DIR/kontakt.php"

# Test-Modus: Suchmaschinen aussperren
if [[ "$NOINDEX" == "1" ]]; then
  printf 'User-agent: *\nDisallow: /\n' > "$WEB_DIR/robots.txt"
  printf '\n# Test-Seite: nicht indexieren (von deploy.sh gesetzt)\n<IfModule mod_headers.c>\n  Header always set X-Robots-Tag "noindex, nofollow"\n</IfModule>\n' >> "$WEB_DIR/.htaccess"
fi

# Rechte
find "$WEB_DIR" -path "$WEB_DIR/.well-known" -prune -o -type d -exec chmod 755 {} + -o -type f -exec chmod 644 {} +
chmod 700 "$PRIVATE_DIR"
if [[ -f "$PRIVATE_DIR/config.php" ]]; then chmod 600 "$PRIVATE_DIR/config.php"
else echo "WARNUNG: $PRIVATE_DIR/config.php fehlt – Kontaktformular funktioniert erst danach."; fi

echo "$NEW" > "$STATE"
echo "Übernommen: $("${GIT[@]}" log -1 --format='%h %s' "$NEW") ($removed Datei(en) entfernt)"
REMOTE

# ---------------------------------------------------------------------------
# Lokales Backup-Bundle
# ---------------------------------------------------------------------------
mkdir -p "$LOCAL_BACKUP_DIR"
lbundle="$LOCAL_BACKUP_DIR/${PROJECT}_$(date +%Y-%m-%d_%H%M%S).bundle"
git bundle create "$lbundle" --all 2>/dev/null
git bundle verify "$lbundle" >/dev/null 2>&1 || die "Lokale Bundle-Prüfung fehlgeschlagen: $lbundle"
echo "Bundle (lokal): $lbundle"
ls -1t "$LOCAL_BACKUP_DIR"/"${PROJECT}"_*.bundle 2>/dev/null | tail -n +"$((KEEP_BUNDLES + 1))" | while read -r old; do
  rm -f -- "$old" && echo "Entfernt (lokal): $(basename "$old")"
done

# Sicherung auf GitHub (eigener Deploy-Key über SSH-Alias, daher ohne den netcup-Schlüssel)
if git remote get-url origin >/dev/null 2>&1; then
  if env -u GIT_SSH_COMMAND git push -q origin "$BRANCH" --tags; then echo "GitHub (origin): aktuell"
  else red "WARNUNG: Push zu GitHub fehlgeschlagen (Deploy selbst ist erfolgt)."; fi
fi

# ---------------------------------------------------------------------------
# Abschluss
# ---------------------------------------------------------------------------
if command -v curl >/dev/null; then
  status=$(curl -s -o /dev/null -w '%{http_code}' "$SITE_URL/" || true)
  echo "HTTP-Status $SITE_URL/: $status"
fi
green "Deploy von $commit abgeschlossen."
