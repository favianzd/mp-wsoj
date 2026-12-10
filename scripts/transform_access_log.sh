#!/usr/bin/env bash
# transform_access_log.sh — hitung statistik akses web dari access log Apache (format combined).
# Input : file log (argumen 1). Default: $WF_DATA_DIR/raw/<RUN_DATE>/access.log
# Output: $WF_DATA_DIR/clean/<RUN_DATE>/access_summary.csv (§6.7; path dicetak ke stdout)
# Exit  : 0 = sukses (log kosong tetap menghasilkan CSV bernilai 0), 5 = file
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §6.7, §10.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd awk sort uniq cut wc

in_file="${1:-$WF_DATA_DIR/raw/$RUN_DATE/access.log}"
[[ -r "$in_file" ]] || die "$E_FILE" "access log tidak bisa dibaca: $in_file (jalankan fetch_access_log.sh dulu)"

out_dir="$WF_DATA_DIR/clean/$RUN_DATE"
ensure_dir "$out_dir"
out_file="$out_dir/access_summary.csv"
wf_tmpfile tmp_valid "$out_dir/access_valid"     # file kerja, tidak pernah disimpan
wf_tmpfile tmp_out "$out_file"

# ── 1. Saring baris valid → "ip status path" ────────────────────────────
# Format combined: $1 IP, $4 [waktu, $6 "METHOD, $7 path, $9 status.
# Baris yang tidak sesuai (rusak, atau request tanpa method seperti "-" 408) dilewati.
# Koma dan tanda kutip di path di-encode agar CSV tetap 3 kolom.
awk '
    NF >= 9 && $1 ~ /^[0-9A-Fa-f:.]+$/ && $4 ~ /^\[/ && $6 ~ /^"/ && $9 ~ /^[0-9][0-9][0-9]$/ {
        path = $7
        gsub(/,/, "%2C", path)
        gsub(/"/, "%22", path)
        print $1, $9, path
    }' "$in_file" > "$tmp_valid"

total_lines="$(wc -l < "$in_file")"
total_requests="$(wc -l < "$tmp_valid")"
skipped=$(( total_lines - total_requests ))
(( skipped == 0 )) || log_warn "$skipped baris tidak sesuai format combined, dilewati"

# ── 2. Statistik dengan cut | sort | uniq ───────────────────────────────
unique_ips="$(cut -d' ' -f1 "$tmp_valid" | sort -u | wc -l)"
{
    echo "metric,key,value"
    echo "total_requests,all,$total_requests"
    echo "unique_ips,all,$unique_ips"
    # Jumlah per kode status, urut kode naik.
    cut -d' ' -f2 "$tmp_valid" | sort | uniq -c | sort -k2,2n \
        | awk '{ print "status," $2 "," $1 }'
    # 5 path terbanyak; jumlah sama → urut abjad. awk NR<=5 dipakai, bukan head,
    # agar sort tidak terkena SIGPIPE (dengan pipefail, SIGPIPE menggagalkan script).
    cut -d' ' -f3 "$tmp_valid" | sort | uniq -c | sort -k1,1nr -k2,2 \
        | awk 'NR <= 5 { print "top_path," $2 "," $1 }'
} > "$tmp_out"

wf_commit "$tmp_out" "$out_file"
log_info "$total_requests request, $unique_ips IP unik dari $(basename "$in_file") -> access_summary.csv"
printf '%s\n' "$out_file"
