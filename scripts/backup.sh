#!/usr/bin/env bash
# backup.sh — salin data bersih dan arsip ke user lain lewat rsync + SSH key (tanpa password).
# Input : $WF_DATA_DIR/clean/, $WF_DATA_DIR/archive/, kunci $BACKUP_SSH_KEY
# Output: <BACKUP_SSH_USER>@<BACKUP_SSH_HOST>:<BACKUP_DEST_DIR>/clean/ dan .../archive/,
#         $WF_LOG_DIR/backup.status (§6.3)
# Exit  : 0 = sukses, 2 = dependency, 6 = backup/SSH gagal
# Dijalankan sebagai user weatherflow (cron tiap 6 jam, K11):
#   sudo -u weatherflow /opt/weatherflow/scripts/backup.sh
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §7.2.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd rsync ssh date

target="$BACKUP_SSH_USER@$BACKUP_SSH_HOST:$BACKUP_DEST_DIR/"

# write_backup_status <OK|FAIL>: tulis logs/backup.status secara atomik.
write_backup_status() {
    local tmp
    wf_tmpfile tmp "$WF_LOG_DIR/backup.status"
    printf 'BACKUP_STATUS=%s\nBACKUP_AT=%s\nBACKUP_TARGET=%s\n' \
        "$1" "$(date +%Y-%m-%dT%H:%M:%S%:z)" "${target%/}" > "$tmp"
    wf_commit "$tmp" "$WF_LOG_DIR/backup.status"
}

# backup_fail <pesan>: catat FAIL di status dan log, lalu keluar dengan exit 6.
backup_fail() {
    write_backup_status FAIL
    die "$E_BACKUP" "$1"
}

[[ -r "$BACKUP_SSH_KEY" ]] || backup_fail "kunci SSH tidak bisa dibaca: $BACKUP_SSH_KEY (jalankan sebagai weatherflow)"

# Folder sumber harus ada; rsync gagal jika sumber tidak ditemukan.
ensure_dir "$WF_DATA_DIR/clean"
ensure_dir "$WF_DATA_DIR/archive"

log_info "backup ke $target dimulai"
# -a  : arsip (rekursif, pertahankan waktu dan permission)
# -z  : kompres saat transfer
# Sumber TANPA "/" di akhir → tujuan berisi folder clean/ dan archive/ (tidak tercampur).
# Tanpa --delete: data yang sudah diarsipkan/dihapus di sumber tetap aman di backup.
# BatchMode=yes: jika kunci ditolak, SSH langsung gagal, tidak menunggu password.
rsync_rc=0
rsync_stats="$(rsync -az --stats \
    -e "ssh -i $BACKUP_SSH_KEY -o BatchMode=yes -o ConnectTimeout=10" \
    "$WF_DATA_DIR/clean" "$WF_DATA_DIR/archive" "$target" 2>&1)" || rsync_rc=$?

if (( rsync_rc != 0 )); then
    log_error "rsync: $(tail -1 <<< "$rsync_stats")"
    backup_fail "rsync gagal (exit $rsync_rc). Cek: sudo -u weatherflow ssh -i $BACKUP_SSH_KEY -o BatchMode=yes $BACKUP_SSH_USER@$BACKUP_SSH_HOST true"
fi

sent_files="$(awk -F': ' '/Number of regular files transferred/ { print $2 }' <<< "$rsync_stats")"
write_backup_status OK
log_info "backup OK: ${sent_files:-0} file baru/berubah dikirim ke ${target%/}"
echo "BACKUP_STATUS=OK files_transferred=${sent_files:-0} target=${target%/}"
