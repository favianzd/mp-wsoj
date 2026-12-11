#!/usr/bin/env bash
# preview_template.sh — isi web/template.html dengan DATA CONTOH untuk mengecek tampilan,
# tanpa menunggu pipeline. Juga menjadi contoh format potongan HTML yang harus dibuat
# render_dashboard.sh (ARCHITECTURE.md §6.10).
# Pemakaian (dari root repo):
#   ./tests/preview_template.sh              → hasil di tmp/preview/index.html
#   ./tests/preview_template.sh <folder>     → hasil di <folder>/index.html
# Exit: 0 = semua placeholder dan blok terisi, 1 = ada yang tersisa / blok tidak dikenal.
# Pemilik: Favian (DevOps Engineer).
set -euo pipefail
export LC_ALL=C

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE="$REPO_DIR/web/template.html"
OUT_DIR="${1:-$REPO_DIR/tmp/preview}"
mkdir -p "$OUT_DIR"

# ── Nilai tunggal ({{NAMA}}) ────────────────────────────────────────────
declare -A VALUES=(
    [LOCATION_NAME]="Surabaya"
    [LAST_UPDATED]="2026-12-08 10:00 WIB"
    [RUN_STATUS]="OK"
    [DATA_SOURCE]="api"
    [RUN_DURATION]="4 detik"
    [FAILED_STEP]="-"
    [BACKUP_STATUS]="OK"
    [BACKUP_AT]="2026-12-08 06:30 WIB"
    [TEMP_MIN]="25.1"
    [TEMP_MAX]="31.9"
    [TEMP_AVG]="28.0"
    [HUMIDITY_AVG]="80.4"
    [PRECIP_TOTAL]="6.2"
    [WIND_MAX]="12.6"
    [TOTAL_REQUESTS]="180"
    [UNIQUE_IPS]="3"
    [SERVER_UPTIME]="up 2 hours, 5 minutes"
    [SERVER_LOAD]="0.12 0.10 0.05"
    [DISK_USAGE]="3.1G dari 19G (17%)"
)

# ── Blok (seluruh baris penanda diganti) ────────────────────────────────
temps=(26.4 26.0 25.6 25.3 25.1 25.2 26.0 27.3 28.6 29.8 30.7 31.4 31.9 31.6 30.9 30.0 29.1 28.3 27.7 27.3 27.0 26.8 26.6 26.5)
humid=(88 89 90 91 92 91 88 83 78 73 69 66 64 65 68 72 76 79 82 84 85 86 87 88)
precip=(0.00 0.00 0.00 0.10 0.00 0.00 0.00 0.00 0.00 0.00 0.00 0.00 0.40 1.20 2.70 1.50 0.30 0.00 0.00 0.00 0.00 0.00 0.00 0.00)
wind=(3.2 2.9 2.5 2.4 2.1 2.6 3.8 5.9 7.7 9.4 10.8 11.9 12.6 12.1 11.0 9.6 8.0 6.4 5.2 4.6 4.1 3.8 3.5 3.3)

# Tinggi batang: suhu minimum → 10%, suhu maksimum → 100% (skala yang sama dipakai render).
chart=""
rows=""
for h in $(seq 0 23); do
    hh="$(printf '%02d' "$h")"
    pct="$(awk -v t="${temps[$h]}" -v lo=25.1 -v hi=31.9 'BEGIN { printf "%d", 10 + (t - lo) / (hi - lo) * 90 }')"
    chart+="<div class=\"bar\"><div class=\"bar-fill\" style=\"height:${pct}%\" title=\"${hh}:00 · ${temps[$h]} °C\"></div><span class=\"bar-label\">${hh}</span></div>"$'\n'
    rows+="<tr><td>${hh}:00</td><td>${temps[$h]}</td><td>${humid[$h]}</td><td>${precip[$h]}</td><td>${wind[$h]}</td></tr>"$'\n'
done

declare -A BLOCKS=(
    [TEMP_CHART]="${chart%$'\n'}"
    [HOURLY_TABLE]="${rows%$'\n'}"
    [STATUS_CODES]='<tr><td>200</td><td>154</td></tr>
<tr><td>304</td><td>12</td></tr>
<tr><td>404</td><td>14</td></tr>'
    # Path dari access log WAJIB di-escape HTML. Baris ke-4 contoh percobaan XSS yang sudah aman.
    [TOP_PATHS]='<tr><td><code>/</code></td><td>120</td></tr>
<tr><td><code>/style.css</code></td><td>40</td></tr>
<tr><td><code>/datasets/2026-12-08/weather_hourly.csv</code></td><td>9</td></tr>
<tr><td><code>/search?q=&lt;script&gt;alert(1)&lt;/script&gt;</code></td><td>3</td></tr>
<tr><td><code>/favicon.ico</code></td><td>2</td></tr>'
    # Satu <li> per tanggal, tanggal terbaru di atas.
    [DATASET_LINKS]='<li><span class="dataset-date">2026-12-08</span> <a href="datasets/2026-12-08/weather_hourly.csv" download>weather_hourly.csv</a> <a href="datasets/2026-12-08/weather_summary.csv" download>weather_summary.csv</a> <a href="datasets/2026-12-08/access_summary.csv" download>access_summary.csv</a></li>
<li><span class="dataset-date">2026-12-07</span> <a href="datasets/2026-12-07/weather_hourly.csv" download>weather_hourly.csv</a> <a href="datasets/2026-12-07/weather_summary.csv" download>weather_summary.csv</a> <a href="datasets/2026-12-07/access_summary.csv" download>access_summary.csv</a></li>'
)

# ── Render ──────────────────────────────────────────────────────────────
html="$(< "$TEMPLATE")"

# Ganti placeholder. Pengganti dikutip ("...") agar karakter & tidak diartikan khusus oleh bash 5.2.
for key in "${!VALUES[@]}"; do
    html="${html//"{{$key}}"/"${VALUES[$key]}"}"
done

# Ganti baris penanda blok.
out_tmp="$(mktemp "$OUT_DIR/index.html.XXXXXX")"
trap 'rm -f "$out_tmp"' EXIT
unknown=0
while IFS= read -r line; do
    if [[ "$line" =~ \<!--\ BLOCK:([A-Z_]+)\ --\> ]]; then
        name="${BASH_REMATCH[1]}"
        if [[ -n "${BLOCKS[$name]+ada}" ]]; then
            printf '%s\n' "${BLOCKS[$name]}"
        else
            echo "preview: blok tidak dikenal: $name" >&2
            unknown=1
        fi
    else
        printf '%s\n' "$line"
    fi
done <<< "$html" > "$out_tmp"

chmod 644 "$out_tmp"
mv -f "$out_tmp" "$OUT_DIR/index.html"
cp "$REPO_DIR/web/style.css" "$OUT_DIR/style.css"

# ── Cek: tidak boleh ada placeholder/penanda yang tersisa ───────────────
leftover="$(grep -nE '\{\{[A-Z_]+\}\}|BLOCK:' "$OUT_DIR/index.html" || true)"
if [[ -n "$leftover" || "$unknown" -ne 0 ]]; then
    echo "preview: GAGAL, masih ada yang belum terisi:" >&2
    [[ -n "$leftover" ]] && echo "$leftover" >&2
    exit 1
fi
echo "preview: OK -> $OUT_DIR/index.html"
