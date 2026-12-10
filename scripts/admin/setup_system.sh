#!/usr/bin/env bash
# setup_system.sh — siapkan VM untuk menjalankan WeatherFlow: user, grup, folder, permission, SSH backup.
# Pemakaian (dengan sudo, dari root repo):
#   sudo ./scripts/admin/setup_system.sh               → clone branch main ke /opt/weatherflow (VM integrasi)
#   sudo ./scripts/admin/setup_system.sh --branch dev  → untuk uji di VM pengembangan
# Aman dijalankan ulang (idempoten): langkah yang sudah beres hanya dicek, tidak dibuat ulang.
# Exit: 0 = sukses, 2 = bukan root / argumen salah / paket kurang, 5 = file/permission, 6 = SSH backup gagal
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §3 (K3), §7.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Nilai default config (K3, §4, §7). Variabel override dari environment sengaja dihapus,
# agar setup selalu memakai lokasi produksi walaupun dijalankan dari sesi pengembangan.
unset WF_HOME WF_DATA_DIR WF_LOG_DIR WF_WEB_ROOT WF_APACHE_LOG BACKUP_SSH_USER BACKUP_DEST_DIR
source "$SCRIPT_DIR/../../config/weatherflow.conf"

APP_USER="weatherflow"
BACKUP_USER="$BACKUP_SSH_USER"
REPO_URL="https://github.com/favianzd/mp-wsoj.git"
BRANCH="main"
APP_HOME="/home/$APP_USER"
KEY_FILE="$APP_HOME/.ssh/wf_backup_ed25519"

step() { printf '\n== %s\n' "$*"; }
ok()   { printf '  [OK]    %s\n' "$*"; }
info() { printf '  [INFO]  %s\n' "$*"; }
fail() { local code="$1"; shift; printf '  [GAGAL] %s\n' "$*" >&2; exit "$code"; }
as_app() { sudo -H -u "$APP_USER" "$@"; }    # jalankan perintah sebagai user weatherflow

while (( $# > 0 )); do
    case "$1" in
        --branch) BRANCH="${2:?--branch butuh nama branch}"; shift 2 ;;
        *) fail 2 "argumen tidak dikenal: $1 (pemakaian: sudo $0 [--branch main|dev])" ;;
    esac
done

# ── 0. Prasyarat ────────────────────────────────────────────────────────
step "0. Prasyarat"
(( EUID == 0 )) || fail 2 "jalankan dengan sudo: sudo $0"
# Pindah ke / agar perintah 'sudo -u weatherflow' tidak gagal membaca folder home user lain.
cd /

missing=()
for cmd in git curl jq rsync ssh ssh-keygen ssh-keyscan nc flock top ps tar crontab apache2ctl; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
(( ${#missing[@]} == 0 )) || fail 2 "perintah belum ada: ${missing[*]} (lihat FASE2_SETUP_VM.md Langkah 4)"
systemctl is-active --quiet ssh || fail 6 "service ssh tidak aktif (sudo systemctl enable --now ssh)"
ok "paket lengkap, service ssh aktif"

# ── 1. User pipeline dan user backup ────────────────────────────────────
step "1. User"
if id "$APP_USER" >/dev/null 2>&1; then
    ok "user $APP_USER sudah ada"
else
    # --system: user layanan (UID < 1000). nologin: tidak bisa login interaktif.
    useradd --system --create-home --home-dir "$APP_HOME" --shell /usr/sbin/nologin "$APP_USER"
    ok "user $APP_USER dibuat (shell nologin)"
fi
# Grup adm boleh membaca /var/log/apache2/access.log (root:adm 640).
usermod -aG adm "$APP_USER"
ok "$APP_USER anggota grup adm"

if id "$BACKUP_USER" >/dev/null 2>&1; then
    ok "user $BACKUP_USER sudah ada"
else
    # Shell bash dibutuhkan karena rsync via SSH menjalankan perintah di shell user tujuan.
    useradd --create-home --shell /bin/bash "$BACKUP_USER"
    ok "user $BACKUP_USER dibuat"
fi
# '*' = tidak ada password yang cocok. Login hanya lewat SSH key.
usermod -p '*' "$BACKUP_USER"
chmod 700 "/home/$BACKUP_USER"
ok "$BACKUP_USER tanpa password, home 700"

# ── 2. Repo di /opt/weatherflow ─────────────────────────────────────────
step "2. Repo $WF_HOME (branch $BRANCH)"
if [[ -d "$WF_HOME/.git" ]]; then
    ok "repo sudah ada, branch aktif: $(as_app git -C "$WF_HOME" rev-parse --abbrev-ref HEAD)"
else
    if [[ -e "$WF_HOME" && -n "$(ls -A "$WF_HOME")" ]]; then
        fail 5 "$WF_HOME sudah ada dan tidak kosong, tetapi bukan repo Git. Periksa isinya dulu."
    fi
    install -d -o "$APP_USER" -g "$APP_USER" -m 755 "$WF_HOME"
    as_app git clone --quiet --branch "$BRANCH" "$REPO_URL" "$WF_HOME"
    ok "clone $REPO_URL ($BRANCH) selesai"
fi
# Hook repo (post-merge → deploy) dan abaikan perubahan mode file (700 tidak dianggap perubahan).
as_app git -C "$WF_HOME" config core.hooksPath hooks
as_app git -C "$WF_HOME" config core.fileMode false
ok "core.hooksPath=hooks, core.fileMode=false"

# ── 3. Folder runtime dan permission (§7.1) ─────────────────────────────
step "3. Folder dan permission"
for dir in data data/raw data/clean data/archive logs; do
    install -d -o "$APP_USER" -g "$APP_USER" -m 750 "$WF_HOME/$dir"
done
chown -R "$APP_USER:$APP_USER" "$WF_HOME"
# Script yang executable → 700 (hanya weatherflow yang boleh menjalankan).
# File script yang di-source (lib/common.sh) → 600 (hanya weatherflow yang boleh membaca).
find "$WF_HOME/scripts" "$WF_HOME/hooks" -type f -perm -u+x -exec chmod 700 {} +
find "$WF_HOME/scripts" -type f ! -perm -u+x -exec chmod 600 {} +
find "$WF_HOME/data" "$WF_HOME/logs" -type d -exec chmod 750 {} +
find "$WF_HOME/data" "$WF_HOME/logs" -type f -exec chmod 640 {} +
ok "script 700, lib 600, data/logs 750/640, pemilik $APP_USER"

# Web root: weatherflow menulis, Apache (www-data) hanya membaca.
chown -R "$APP_USER:www-data" "$WF_WEB_ROOT"
find "$WF_WEB_ROOT" -type d -exec chmod 755 {} +
find "$WF_WEB_ROOT" -type f -exec chmod 644 {} +
ok "$WF_WEB_ROOT milik $APP_USER:www-data, 755/644"

# ── 4. SSH key untuk backup (§7.2) ──────────────────────────────────────
step "4. SSH key backup"
install -d -o "$APP_USER" -g "$APP_USER" -m 700 "$APP_HOME/.ssh"
if [[ -f "$KEY_FILE" ]]; then
    ok "kunci sudah ada: $KEY_FILE"
else
    # Tanpa passphrase (-N ""), karena cron tidak bisa mengetik passphrase.
    as_app ssh-keygen -q -t ed25519 -N "" -C "weatherflow-backup" -f "$KEY_FILE"
    ok "kunci ed25519 dibuat: $KEY_FILE"
fi

backup_ssh="/home/$BACKUP_USER/.ssh"
auth_keys="$backup_ssh/authorized_keys"
install -d -o "$BACKUP_USER" -g "$BACKUP_USER" -m 700 "$backup_ssh"
touch "$auth_keys"
chown "$BACKUP_USER:$BACKUP_USER" "$auth_keys"
chmod 600 "$auth_keys"
key_body="$(awk '{ print $2 }' "$KEY_FILE.pub")"
if grep -qF -- "$key_body" "$auth_keys"; then
    ok "kunci publik sudah terdaftar di $auth_keys"
else
    # from=: kunci hanya berlaku dari mesin ini. restrict: tanpa terminal dan forwarding.
    printf 'from="127.0.0.1,::1",restrict %s\n' "$(cat "$KEY_FILE.pub")" >> "$auth_keys"
    ok "kunci publik didaftarkan dengan from=\"127.0.0.1,::1\",restrict"
fi
install -d -o "$BACKUP_USER" -g "$BACKUP_USER" -m 700 "/home/$BACKUP_USER/$BACKUP_DEST_DIR"
ok "folder tujuan backup: /home/$BACKUP_USER/$BACKUP_DEST_DIR"

# Simpan host key localhost agar SSH dari cron tidak bertanya "Are you sure...?".
known_hosts="$APP_HOME/.ssh/known_hosts"
if as_app ssh-keygen -F "$BACKUP_SSH_HOST" -f "$known_hosts" >/dev/null 2>&1; then
    ok "host key $BACKUP_SSH_HOST sudah dikenal"
else
    ssh-keyscan -t ed25519 "$BACKUP_SSH_HOST" 2>/dev/null >> "$known_hosts"
    chown "$APP_USER:$APP_USER" "$known_hosts"
    chmod 644 "$known_hosts"
    ok "host key $BACKUP_SSH_HOST ditambahkan ke known_hosts"
fi

# ── 5. Verifikasi akhir ─────────────────────────────────────────────────
step "5. Verifikasi"
as_app ssh -i "$KEY_FILE" -o BatchMode=yes -o ConnectTimeout=5 "$BACKUP_USER@$BACKUP_SSH_HOST" true \
    || fail 6 "SSH $APP_USER → $BACKUP_USER@$BACKUP_SSH_HOST gagal tanpa password. Cek: sudo tail /var/log/auth.log"
ok "SSH $APP_USER → $BACKUP_USER@$BACKUP_SSH_HOST tanpa password"

if [[ -e "$WF_APACHE_LOG" ]]; then
    as_app test -r "$WF_APACHE_LOG" || fail 5 "$APP_USER tidak bisa membaca $WF_APACHE_LOG"
    ok "$APP_USER bisa membaca $WF_APACHE_LOG"
else
    info "$WF_APACHE_LOG belum ada (Apache belum menerima request)"
fi

as_app test -w "$WF_HOME/data" || fail 5 "$APP_USER tidak bisa menulis $WF_HOME/data"
as_app test -w "$WF_WEB_ROOT" || fail 5 "$APP_USER tidak bisa menulis $WF_WEB_ROOT"
ok "$APP_USER bisa menulis data/ dan web root"

printf '\nSetup selesai.\n'
id "$APP_USER"
ls -ld "$WF_HOME" "$WF_HOME/data" "$WF_HOME/logs" "$WF_WEB_ROOT"
