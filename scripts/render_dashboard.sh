#!/usr/bin/env bash
# render_dashboard.sh — isi web/template.html dengan data terbaru, lalu terbitkan dashboard dan dataset.
# Input : web/template.html, data/clean/<RUN_DATE>/*.csv, logs/last_run.status, logs/backup.status
# Output: $WF_WEB_ROOT/index.html (644), $WF_WEB_ROOT/datasets/<tanggal>/*.csv (755/644),
#         $WF_WEB_ROOT/style.css (hanya disalin jika belum ada; pembaruan lewat deploy.sh)
# Exit  : 0 = sukses (data yang belum ada ditampilkan "-"), 2 = dependency, 5 = file/template
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §6.9, §6.10.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd awk rsync find sort date df uptime

template="$SCRIPT_DIR/../web/template.html"
[[ -r "$template" ]] || die "$E_FILE" "template tidak ditemukan: $template"
clean_dir="$WF_DATA_DIR/clean/$RUN_DATE"
hourly_csv="$clean_dir/weather_hourly.csv"
summary_csv="$clean_dir/weather_summary.csv"
access_csv="$clean_dir/access_summary.csv"
run_status_file="$WF_LOG_DIR/last_run.status"
backup_status_file="$WF_LOG_DIR/backup.status"

# ── Fungsi bantu ────────────────────────────────────────────────────────
# html_escape <teks>: ubah & < > " menjadi entitas HTML (cegah XSS, §6.10).
# Pengganti ditulis dalam tanda kutip: di bash 5.2, & tanpa kutip berarti "teks yang cocok".
html_escape() {
    local s="$1"
    s="${s//&/"&amp;"}"
    s="${s//</"&lt;"}"
    s="${s//>/"&gt;"}"
    s="${s//\"/"&quot;"}"
    printf '%s' "$s"
}

# read_kv <file> <KEY>: baca nilai dari file KEY=value. File TIDAK di-source,
# supaya isi file tidak pernah dijalankan sebagai perintah.
read_kv() {
    [[ -r "$1" ]] || return 0
    awk -v key="$2" 'index($0, key "=") == 1 { print substr($0, length(key) + 2); exit }' "$1"
}

# csv_value <file> <kolom>: nilai kolom ke-N di baris data pertama (baris 2).
csv_value() {
    [[ -r "$1" ]] || return 0
    awk -F, -v col="$2" 'NR == 2 { print $col; exit }' "$1"
}

# metric_value <access_summary.csv> <metric>: nilai kolom 3 untuk metric tertentu.
metric_value() {
    [[ -r "$1" ]] || return 0
    awk -F, -v m="$2" '$1 == m { print $3; exit }' "$1"
}

# ── 1. Dataset untuk diunduh (§6.9) ─────────────────────────────────────
ensure_dir "$WF_DATA_DIR/clean"
ensure_dir "$WF_WEB_ROOT"
ensure_dir "$WF_WEB_ROOT/datasets"
# --delete: tanggal yang sudah diarsipkan ikut hilang dari web.
# --chmod: salinan web bisa dibaca Apache; data/ asli tetap 750/640.
rsync -a --delete --chmod=D755,F644 "$WF_DATA_DIR/clean/" "$WF_WEB_ROOT/datasets/" \
    || die "$E_FILE" "rsync dataset ke $WF_WEB_ROOT/datasets gagal"

# ── 2. Nilai tunggal ({{NAMA}}) ─────────────────────────────────────────
finished_at="$(read_kv "$run_status_file" FINISHED_AT)"
last_updated="-"
[[ -z "$finished_at" ]] || last_updated="$(date -d "$finished_at" '+%Y-%m-%d %H:%M %Z' 2>/dev/null || echo "$finished_at")"
duration="$(read_kv "$run_status_file" DURATION_SEC)"
backup_at="$(read_kv "$backup_status_file" BACKUP_AT)"
[[ -z "$backup_at" ]] || backup_at="$(date -d "$backup_at" '+%Y-%m-%d %H:%M %Z' 2>/dev/null || echo "$backup_at")"

declare -A VALUES=(
    [LOCATION_NAME]="$LOCATION_NAME"
    [LAST_UPDATED]="$last_updated"
    [RUN_STATUS]="$(read_kv "$run_status_file" STATUS)"
    [DATA_SOURCE]="$(read_kv "$run_status_file" DATA_SOURCE)"
    [RUN_DURATION]="${duration:+$duration detik}"
    [FAILED_STEP]="$(read_kv "$run_status_file" FAILED_STEP)"
    [BACKUP_STATUS]="$(read_kv "$backup_status_file" BACKUP_STATUS)"
    [BACKUP_AT]="$backup_at"
    [TEMP_MIN]="$(csv_value "$summary_csv" 2)"
    [TEMP_MAX]="$(csv_value "$summary_csv" 3)"
    [TEMP_AVG]="$(csv_value "$summary_csv" 4)"
    [HUMIDITY_AVG]="$(csv_value "$summary_csv" 5)"
    [PRECIP_TOTAL]="$(csv_value "$summary_csv" 6)"
    [WIND_MAX]="$(csv_value "$summary_csv" 7)"
    [TOTAL_REQUESTS]="$(metric_value "$access_csv" total_requests)"
    [UNIQUE_IPS]="$(metric_value "$access_csv" unique_ips)"
    [SERVER_UPTIME]="$(uptime -p 2>/dev/null || true)"
    [SERVER_LOAD]="$(cut -d' ' -f1-3 /proc/loadavg 2>/dev/null || true)"
    [DISK_USAGE]="$(df -h "$WF_DATA_DIR" 2>/dev/null | awk 'NR == 2 { print $3 " dari " $2 " (" $5 ")" }' || true)"
)
# Status yang belum pernah ditulis ditampilkan BELUM (badge abu-abu).
[[ -n "${VALUES[RUN_STATUS]}" ]]    || VALUES[RUN_STATUS]="BELUM"
[[ -n "${VALUES[BACKUP_STATUS]}" ]] || VALUES[BACKUP_STATUS]="BELUM"

# ── 3. Blok (seluruh baris penanda diganti) ─────────────────────────────
empty_row() { printf '<tr><td colspan="%s" class="muted">Belum ada data</td></tr>' "$1"; }

if [[ -r "$hourly_csv" ]]; then
    # Tinggi batang: suhu minimum → 10%, maksimum → 100%. Jam tanpa data → 0%.
    temp_chart="$(awk -F, '
        NR > 1 {
            n++; hour[n] = substr($1, 12, 2); temp[n] = $2
            if ($2 != "") { v = $2 + 0; if (cnt == 0 || v < lo) lo = v; if (cnt == 0 || v > hi) hi = v; cnt++ }
        }
        END {
            for (i = 1; i <= n; i++) {
                if (temp[i] == "") { pct = 0; label = "tidak ada data" }
                else { pct = (hi > lo) ? int(10 + (temp[i] - lo) / (hi - lo) * 90) : 55; label = temp[i] " °C" }
                printf "<div class=\"bar\"><div class=\"bar-fill\" style=\"height:%d%%\" title=\"%s:00 · %s\"></div><span class=\"bar-label\">%s</span></div>\n", pct, hour[i], label, hour[i]
            }
        }' "$hourly_csv")"
    hourly_rows="$(awk -F, '
        function show(x) { return (x == "") ? "-" : x }
        NR > 1 { printf "<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>\n", substr($1, 12, 5), show($2), show($3), show($4), show($5) }' "$hourly_csv")"
else
    temp_chart='<p class="muted">Belum ada data cuaca untuk tanggal ini.</p>'
    hourly_rows="$(empty_row 5)"
fi

status_rows=""
top_rows=""
if [[ -r "$access_csv" ]]; then
    status_rows="$(awk -F, '$1 == "status" { printf "<tr><td>%s</td><td>%s</td></tr>\n", $2, $3 }' "$access_csv")"
    # Path berasal dari pengunjung → WAJIB di-escape. & diganti paling awal.
    top_rows="$(awk -F, '
        $1 == "top_path" {
            p = $2
            gsub(/%2C/, ",", p)
            gsub(/&/, "\\&amp;", p); gsub(/</, "\\&lt;", p); gsub(/>/, "\\&gt;", p); gsub(/"/, "\\&quot;", p)
            printf "<tr><td><code>%s</code></td><td>%s</td></tr>\n", p, $3
        }' "$access_csv")"
fi
[[ -n "$status_rows" ]] || status_rows="$(empty_row 2)"
[[ -n "$top_rows" ]]    || top_rows="$(empty_row 2)"

# Satu <li> per tanggal di web, terbaru di atas.
dataset_links=""
while IFS= read -r day; do
    item="<li><span class=\"dataset-date\">$day</span>"
    for file in weather_hourly.csv weather_summary.csv access_summary.csv; do
        if [[ -f "$WF_WEB_ROOT/datasets/$day/$file" ]]; then
            item+=" <a href=\"datasets/$day/$file\" download>$file</a>"
        fi
    done
    dataset_links+="$item</li>"$'\n'
done < <(find "$WF_WEB_ROOT/datasets" -mindepth 1 -maxdepth 1 -type d \
              -name '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' -printf '%f\n' | sort -r)
[[ -n "$dataset_links" ]] || dataset_links='<li class="muted">Belum ada dataset</li>'

declare -A BLOCKS=(
    [TEMP_CHART]="${temp_chart%$'\n'}"
    [HOURLY_TABLE]="${hourly_rows%$'\n'}"
    [STATUS_CODES]="${status_rows%$'\n'}"
    [TOP_PATHS]="${top_rows%$'\n'}"
    [DATASET_LINKS]="${dataset_links%$'\n'}"
)

# ── 4. Render ───────────────────────────────────────────────────────────
html="$(< "$template")"
for key in "${!VALUES[@]}"; do
    value="${VALUES[$key]}"
    html="${html//"{{$key}}"/"$(html_escape "${value:--}")"}"
done
# Cek SEBELUM blok disisipkan: isi blok (misalnya path dari pengunjung) boleh berisi teks apa pun.
leftover="$(grep -oE '\{\{[A-Z_]+\}\}' <<< "$html" | sort -u | tr '\n' ' ' || true)"
[[ -z "$leftover" ]] || die "$E_FILE" "template memakai placeholder yang tidak dikenal: $leftover"

index_file="$WF_WEB_ROOT/index.html"
wf_tmpfile index_tmp "$index_file"
unknown_block=""
while IFS= read -r line; do
    if [[ "$line" =~ \<!--\ BLOCK:([A-Z_]+)\ --\> ]]; then
        name="${BASH_REMATCH[1]}"
        if [[ -n "${BLOCKS[$name]+ada}" ]]; then
            printf '%s\n' "${BLOCKS[$name]}"
        else
            unknown_block="$name"
        fi
    else
        printf '%s\n' "$line"
    fi
done <<< "$html" > "$index_tmp"

[[ -z "$unknown_block" ]] || die "$E_FILE" "template memakai blok yang tidak dikenal: $unknown_block"
wf_commit "$index_tmp" "$index_file" 644

# style.css: deploy.sh yang memperbarui. Di sini hanya disalin jika belum ada (run pertama).
if [[ ! -f "$WF_WEB_ROOT/style.css" ]]; then
    wf_tmpfile css_tmp "$WF_WEB_ROOT/style.css"
    cp "$SCRIPT_DIR/../web/style.css" "$css_tmp"
    wf_commit "$css_tmp" "$WF_WEB_ROOT/style.css" 644
fi

log_info "dashboard ditulis: $index_file (status ${VALUES[RUN_STATUS]}, $(grep -c '<li>' <<< "$dataset_links" || true) tanggal dataset)"
printf '%s\n' "$index_file"
