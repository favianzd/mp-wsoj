#!/usr/bin/env bash
# test_data.sh — uji otomatis kebenaran data satu tanggal: CSV, statistik, dataset web, dan dashboard.
# Setiap angka di CSV dihitung ulang dengan cara LAIN (jq dari JSON mentah, grep dari access log mentah),
# jadi kesalahan di script transform akan terlihat sebagai [GAGAL].
# Pemakaian (dari root repo, setelah run_pipeline.sh):
#   ./tests/test_data.sh                       → tanggal hari ini
#   RUN_DATE=2026-12-11 ./tests/test_data.sh   → tanggal tertentu
# Exit: 0 = semua lulus, 1 = ada yang gagal.
# Pemilik: Kia (Data Engineer).
set -uo pipefail
export LC_ALL=C

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$REPO_DIR/config/weatherflow.conf"
RUN_DATE="${RUN_DATE:-$(date +%F)}"

clean="$WF_DATA_DIR/clean/$RUN_DATE"
raw="$WF_DATA_DIR/raw/$RUN_DATE"
hourly="$clean/weather_hourly.csv"
summary="$clean/weather_summary.csv"
access="$clean/access_summary.csv"
index="$WF_WEB_ROOT/index.html"

pass=0
fail=0
check() {   # check <deskripsi> <perintah...>
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "  [LULUS] $desc"
        pass=$((pass + 1))
    else
        echo "  [GAGAL] $desc"
        fail=$((fail + 1))
    fi
}
same() { [[ "$1" == "$2" ]]; }                                   # same <a> <b>
near() { awk -v a="$1" -v b="$2" 'BEGIN { d = a - b; exit !(a != "" && b != "" && d <= 0.051 && d >= -0.051) }'; }
col()  { awk -F, -v c="$2" 'NR == 2 { print $c; exit }' "$1"; }  # col <csv> <kolom> → nilai baris data
metric() { awk -F, -v m="$2" -v k="$3" '$1 == m && $2 == k { print $3; exit }' "$1"; }

echo "Uji data untuk tanggal $RUN_DATE ($WF_DATA_DIR)"

# ── 1. weather_hourly.csv ───────────────────────────────────────────────
echo "1. weather_hourly.csv"
check "file ada" test -s "$hourly"
if [[ -s "$hourly" ]]; then
check "header sesuai kontrak §6.5" same "$(head -1 "$hourly")" "time,temperature_c,humidity_pct,precipitation_mm,wind_speed_kmh"
check "25 baris (1 header + 24 jam)" same "$(wc -l < "$hourly")" 25
check "semua baris 5 kolom" same "$(awk -F, '{ print NF }' "$hourly" | sort -u)" 5
check "kolom 2-5 angka atau kosong" same "$(awk -F, 'NR > 1 { for (i = 2; i <= 5; i++) if ($i != "" && $i !~ /^-?[0-9]+(\.[0-9]+)?$/) n++ } END { print n + 0 }' "$hourly")" 0
check "jam berurutan 00-23" same "$(awk -F, 'NR > 1 { printf "%s ", substr($1, 12, 2) }' "$hourly")" "00 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 "
fi

# ── 2. weather_summary.csv vs JSON mentah (dihitung ulang dengan jq) ────
echo "2. weather_summary.csv vs JSON mentah"
check "file ada" test -s "$summary"
if [[ -s "$summary" ]]; then
check "header sesuai kontrak §6.6" same "$(head -1 "$summary")" "date,temp_min_c,temp_max_c,temp_avg_c,humidity_avg_pct,precipitation_total_mm,wind_max_kmh,valid_hours,source,fetched_at"
source_col="$(col "$summary" 9)"
json=""
if [[ "$source_col" == "fallback" ]]; then
    json="$WF_SAMPLE_DIR/weather_fallback.json"
else
    json="$(ls "$raw"/weather_*.json 2>/dev/null | sort | tail -1)"
fi
check "JSON sumber ditemukan (source=$source_col)" test -s "$json"
if [[ -s "$json" ]]; then
    # stat <variabel> <ekspresi jq atas daftar angka non-null> → angka 1 desimal
    stat() { jq -r --arg v "$1" "[.hourly[\$v][] | select(. != null)] | $2" "$json" | awk '{ printf "%.1f", $1 }'; }
    check "temp_min_c = min JSON"        same "$(col "$summary" 2)" "$(stat temperature_2m min)"
    check "temp_max_c = max JSON"        same "$(col "$summary" 3)" "$(stat temperature_2m max)"
    check "temp_avg_c = rata-rata JSON"  near "$(col "$summary" 4)" "$(stat temperature_2m 'add / length')"
    check "humidity_avg_pct = rata-rata JSON" near "$(col "$summary" 5)" "$(stat relative_humidity_2m 'add / length')"
    check "precipitation_total_mm = jumlah JSON" near "$(col "$summary" 6)" "$(stat precipitation add)"
    check "wind_max_kmh = max JSON"      same "$(col "$summary" 7)" "$(stat wind_speed_10m max)"
    check "valid_hours = jumlah suhu non-null" same "$(col "$summary" 8)" "$(jq '[.hourly.temperature_2m[] | select(. != null)] | length' "$json")"
fi
fi

# ── 3. access_summary.csv vs access log mentah (dihitung ulang dengan grep) ─
echo "3. access_summary.csv vs access log mentah"
check "file ada" test -s "$access"
if [[ -s "$access" ]]; then
check "header sesuai kontrak §6.7" same "$(head -1 "$access")" "metric,key,value"
if [[ -f "$raw/access.log" ]]; then
    # Baris valid = punya request "METHOD path PROTOKOL" lalu status 3 digit.
    valid="$(grep -E '^[0-9A-Fa-f:.]+ [^ ]+ [^ ]+ \[[^]]+\] "[A-Z]+ [^ ]+ [^"]*" [0-9]{3} ' "$raw/access.log" || true)"
    n_valid=0
    [[ -z "$valid" ]] || n_valid="$(grep -c '' <<< "$valid")"
    check "total_requests = baris valid (grep)" same "$(metric "$access" total_requests all)" "$n_valid"
    n_ip=0
    [[ -z "$valid" ]] || n_ip="$(cut -d' ' -f1 <<< "$valid" | sort -u | grep -c '')"
    check "unique_ips = IP unik (cut | sort -u)" same "$(metric "$access" unique_ips all)" "$n_ip"
    check "jumlah semua status = total_requests" same "$(awk -F, '$1 == "status" { s += $3 } END { print s + 0 }' "$access")" "$n_valid"
    status_ok=1
    while read -r count code; do
        [[ "$(metric "$access" status "$code")" == "$count" ]] || status_ok=0
    done < <(grep -oE '" [0-9]{3} ' <<< "$valid" | tr -d '" ' | sort | uniq -c)
    check "setiap kode status = hitungan grep" test "$status_ok" = 1
else
    check "access log mentah ada ($raw/access.log)" false
fi
fi

# ── 4. Dataset web dan dashboard ────────────────────────────────────────
echo "4. Dataset web dan dashboard"
check "datasets/$RUN_DATE identik dengan data/clean/$RUN_DATE (diff -r)" diff -r "$clean" "$WF_WEB_ROOT/datasets/$RUN_DATE"
check "index.html ada" test -s "$index"
if [[ -s "$index" && -s "$summary" && -s "$access" ]]; then
check "tidak ada placeholder tersisa" same "$(grep -c '{{' "$index")" 0
check "24 batang grafik" same "$(grep -c 'class="bar"' "$index")" 24
check "suhu maksimum di dashboard = CSV" grep -q ">$(col "$summary" 3)<" "$index"
check "total request di dashboard = CSV" grep -q ">$(metric "$access" total_requests all)<" "$index"
check "tautan unduh weather_hourly.csv tanggal ini" grep -q "href=\"datasets/$RUN_DATE/weather_hourly.csv\"" "$index"
fi

# ── 5. Status run dan struktur folder ───────────────────────────────────
echo "5. Status run dan struktur folder"
status_file="$WF_LOG_DIR/last_run.status"
check "last_run.status punya 7 kunci §6.3" same "$(grep -scE '^(RUN_ID|STATUS|DATA_SOURCE|STARTED_AT|FINISHED_AT|DURATION_SEC|FAILED_STEP)=' "$status_file")" 7
check "STATUS bernilai OK, DEGRADED, atau FAIL" grep -qE '^STATUS=(OK|DEGRADED|FAIL)$' "$status_file"
check "nama folder raw/ dan clean/ berformat YYYY-MM-DD" same "$(find "$WF_DATA_DIR/raw" "$WF_DATA_DIR/clean" -mindepth 1 -maxdepth 1 ! -name '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' 2>/dev/null | wc -l)" 0
archives_ok=1
for archive in "$WF_DATA_DIR"/archive/*.tar.gz; do
    [[ -e "$archive" ]] || continue
    tar -tzf "$archive" >/dev/null 2>&1 || archives_ok=0
done
check "semua arsip .tar.gz bisa dibaca (tar -tzf)" test "$archives_ok" = 1

echo
echo "Hasil: $pass lulus, $fail gagal"
(( fail == 0 ))
