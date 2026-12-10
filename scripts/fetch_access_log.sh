#!/usr/bin/env bash
# fetch_access_log.sh — ambil semua baris access log Apache yang bertanggal RUN_DATE.
# Input : $WF_APACHE_LOG, ditambah $WF_APACHE_LOG.1 jika ada (log hari ini yang sudah dirotasi)
# Output: $WF_DATA_DIR/raw/<RUN_DATE>/access.log (ditimpa setiap run; path dicetak ke stdout)
# Exit  : 0 = sukses (boleh 0 baris), 2 = RUN_DATE salah format,
#         5 = log tidak ada / tidak bisa dibaca / folder tidak bisa ditulis
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §6.4, §10.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd grep date wc

[[ "$RUN_DATE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "$E_CONFIG" "RUN_DATE harus YYYY-MM-DD, bukan '$RUN_DATE'"

# ── Pola tanggal ────────────────────────────────────────────────────────
# Apache menulis waktu seperti [08/Dec/2026:10:15:02 +0700].
# LC_ALL=C membuat %b menghasilkan nama bulan Inggris (Dec), sama dengan Apache.
date_pattern="[$(date -d "$RUN_DATE" +%d/%b/%Y):"

# ── Sumber log ──────────────────────────────────────────────────────────
# logrotate memindahkan access.log ke access.log.1 setiap hari. Jika rotasi terjadi
# di tengah hari, sebagian baris RUN_DATE ada di .1. File .1 dibaca lebih dulu
# agar urutan baris tetap kronologis.
sources=()
for log_file in "$WF_APACHE_LOG.1" "$WF_APACHE_LOG"; do
    [[ -e "$log_file" ]] || continue
    [[ -r "$log_file" ]] || die "$E_FILE" "$log_file tidak bisa dibaca oleh user $(id -un) (masukkan user ke grup adm)"
    sources+=("$log_file")
done
(( ${#sources[@]} > 0 )) || die "$E_FILE" "access log tidak ditemukan: $WF_APACHE_LOG"

# ── Ambil baris tanggal RUN_DATE ────────────────────────────────────────
out_dir="$WF_DATA_DIR/raw/$RUN_DATE"
ensure_dir "$out_dir"
out_file="$out_dir/access.log"
wf_tmpfile tmp "$out_file"

# grep -F: pola dibaca sebagai teks biasa ("[" dan "/" tidak dianggap regex).
# grep -h: tanpa nama file di depan baris. Exit grep: 0 = ada, 1 = tidak ada, 2 = error.
grep_rc=0
grep -hF -- "$date_pattern" "${sources[@]}" > "$tmp" || grep_rc=$?
(( grep_rc <= 1 )) || die "$E_FILE" "grep gagal membaca access log (exit $grep_rc)"

wf_commit "$tmp" "$out_file"
line_count="$(wc -l < "$out_file")"
if (( line_count == 0 )); then
    log_warn "tidak ada request pada $RUN_DATE di ${sources[*]}"
else
    log_info "$line_count baris dari ${sources[*]} -> $out_file"
fi
printf '%s\n' "$out_file"
