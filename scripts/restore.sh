#!/usr/bin/env bash
# restore.sh — ambil kembali backup dari user wfbackup ke folder UJI, lalu bandingkan dengan data asli.
# Pemakaian: restore.sh [folder_tujuan]    (default: $WF_HOME/tmp/restore-<RUN_ID>)
# Folder data asli ($WF_DATA_DIR) sengaja ditolak sebagai tujuan, supaya restore tidak menimpa data live.
# Output: folder_tujuan/clean/, folder_tujuan/archive/; hasil diff -r di stdout
# Exit  : 0 = restore berhasil (lihat baris DIFF untuk hasil perbandingan), 2 = tujuan ditolak, 6 = rsync/SSH gagal
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §7.2.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd rsync ssh diff awk

dest="${1:-$WF_HOME/tmp/restore-$RUN_ID}"
ensure_dir "$dest"
dest="$(cd "$dest" && pwd)"
live="$(cd "$WF_DATA_DIR" 2>/dev/null && pwd || true)"
[[ "$dest" != "$live" ]] || die "$E_CONFIG" "tujuan restore tidak boleh folder data asli ($WF_DATA_DIR)"

source_remote="$BACKUP_SSH_USER@$BACKUP_SSH_HOST:$BACKUP_DEST_DIR/"
log_info "restore dari $source_remote ke $dest"
rsync -az -e "ssh -i $BACKUP_SSH_KEY -o BatchMode=yes -o ConnectTimeout=10" "$source_remote" "$dest/" \
    || die "$E_BACKUP" "rsync restore gagal dari $source_remote"

# Bandingkan hasil restore dengan data asli. Perbedaan bisa wajar jika ada run baru setelah backup.
for part in clean archive; do
    if [[ ! -d "$WF_DATA_DIR/$part" ]]; then
        echo "DIFF $part: folder asli tidak ada, dilewati"
    elif diff_out="$(diff -r "$WF_DATA_DIR/$part" "$dest/$part" 2>&1)"; then
        echo "DIFF $part: IDENTIK"
        log_info "restore $part identik dengan data asli"
    else
        echo "DIFF $part: BERBEDA ($(grep -c '' <<< "$diff_out") baris perbedaan)"
        printf '%s\n' "$diff_out" | awk 'NR <= 10'
        log_warn "restore $part berbeda dengan data asli (wajar jika ada run baru setelah backup terakhir)"
    fi
done
echo "RESTORE_DIR=$dest"
