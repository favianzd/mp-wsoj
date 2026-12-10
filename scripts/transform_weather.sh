#!/usr/bin/env bash
# transform_weather.sh — ubah JSON cuaca mentah menjadi CSV per jam dan ringkasan statistik harian.
# Input : file JSON (argumen 1). Default: weather_*.json terbaru di raw/<RUN_DATE>/
#         DATA_SOURCE=api|fallback (environment, diisi run_pipeline.sh; default api)
# Output: $WF_DATA_DIR/clean/<RUN_DATE>/weather_hourly.csv  (§6.5)
#         $WF_DATA_DIR/clean/<RUN_DATE>/weather_summary.csv (§6.6)  — kedua path dicetak ke stdout
# Exit  : 0 = sukses, 2 = argumen salah, 4 = JSON tidak sesuai / tidak ada jam valid, 5 = file
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §6.5, §6.6, §10.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd jq sed awk wc date

data_source="${DATA_SOURCE:-api}"
[[ "$data_source" == "api" || "$data_source" == "fallback" ]] \
    || die "$E_CONFIG" "DATA_SOURCE harus api atau fallback, bukan '$data_source'"

# ── Tentukan file input ─────────────────────────────────────────────────
in_file="${1:-}"
if [[ -z "$in_file" ]]; then
    # Nama file weather_HHMMSS.json → urutan glob = urutan waktu. Elemen terakhir = terbaru.
    shopt -s nullglob
    candidates=("$WF_DATA_DIR/raw/$RUN_DATE"/weather_*.json)
    shopt -u nullglob
    (( ${#candidates[@]} > 0 )) || die "$E_FILE" "tidak ada weather_*.json di raw/$RUN_DATE (jalankan fetch_weather.sh dulu)"
    in_file="${candidates[-1]}"
fi
[[ -r "$in_file" ]] || die "$E_FILE" "file input tidak bisa dibaca: $in_file"

# Struktur minimum: 24 jam dan 4 variabel berupa array 24 elemen.
# Tanggal TIDAK dicek di sini, karena file fallback memang bertanggal lain.
jq -e '.hourly as $h
       | ($h.time | length) == 24
         and ([$h.temperature_2m, $h.relative_humidity_2m, $h.precipitation, $h.wind_speed_10m]
              | all(type == "array" and length == 24))' "$in_file" >/dev/null 2>&1 \
    || die "$E_DATA" "JSON tidak sesuai kontrak: $in_file"

out_dir="$WF_DATA_DIR/clean/$RUN_DATE"
ensure_dir "$out_dir"
hourly_file="$out_dir/weather_hourly.csv"
summary_file="$out_dir/weather_summary.csv"
wf_tmpfile tmp_hourly "$hourly_file"
wf_tmpfile tmp_summary "$summary_file"

# ── 1. CSV per jam: jq → sed → awk ──────────────────────────────────────
# jq   : ubah 5 array paralel menjadi 24 baris (transpose), lalu format CSV (@csv).
#        null menjadi field kosong; angka ditulis persis seperti di JSON (jq 1.7).
# sed  : hapus tanda kutip yang ditambahkan @csv pada kolom waktu.
# awk  : pastikan kolom 2–5 berupa angka; nilai lain dikosongkan.
{
    echo "time,temperature_c,humidity_pct,precipitation_mm,wind_speed_kmh"
    jq -r '.hourly
           | [.time, .temperature_2m, .relative_humidity_2m, .precipitation, .wind_speed_10m]
           | transpose[]
           | @csv' "$in_file" \
    | sed 's/"//g' \
    | awk -F, -v OFS=, '{
          for (i = 2; i <= 5; i++)
              if ($i != "" && $i !~ /^-?[0-9]+(\.[0-9]+)?$/) $i = ""
          print
      }'
} > "$tmp_hourly"

data_rows=$(( $(wc -l < "$tmp_hourly") - 1 ))
(( data_rows == 24 )) || die "$E_DATA" "CSV per jam berisi $data_rows baris, seharusnya 24"

empty_fields="$(awk -F, 'NR > 1 { for (i = 2; i <= 5; i++) if ($i == "") n++ } END { print n + 0 }' "$tmp_hourly")"
(( empty_fields == 0 )) || log_warn "$empty_fields nilai kosong (null/tidak valid) di CSV per jam"

# ── 2. Ringkasan harian dengan awk ──────────────────────────────────────
# Rata-rata dihitung dari field yang tidak kosong. Dibulatkan 1 desimal.
data_date="$(awk -F, 'NR == 2 { print substr($1, 1, 10) }' "$tmp_hourly")"
fetched_at="$(date -r "$in_file" +%Y-%m-%dT%H:%M:%S%:z)"

awk -F, -v d="$data_date" -v src="$data_source" -v at="$fetched_at" '
    NR == 1 { next }
    $2 != "" { t = $2 + 0; if (nt == 0 || t < tmin) tmin = t; if (nt == 0 || t > tmax) tmax = t; tsum += t; nt++ }
    $3 != "" { hsum += $3; nh++ }
    $4 != "" { psum += $4 }
    $5 != "" { w = $5 + 0; if (nw == 0 || w > wmax) wmax = w; nw++ }
    END {
        if (nt == 0) exit 1
        print "date,temp_min_c,temp_max_c,temp_avg_c,humidity_avg_pct,precipitation_total_mm,wind_max_kmh,valid_hours,source,fetched_at"
        hum  = (nh > 0) ? sprintf("%.1f", hsum / nh) : ""
        wind = (nw > 0) ? sprintf("%.1f", wmax) : ""
        printf "%s,%.1f,%.1f,%.1f,%s,%.1f,%s,%d,%s,%s\n", d, tmin, tmax, tsum / nt, hum, psum, wind, nt, src, at
    }' "$tmp_hourly" > "$tmp_summary" \
    || die "$E_DATA" "tidak ada jam dengan suhu valid, ringkasan tidak bisa dihitung"

# ── Simpan ──────────────────────────────────────────────────────────────
wf_commit "$tmp_hourly" "$hourly_file"
wf_commit "$tmp_summary" "$summary_file"
log_info "sumber=$data_source input=$(basename "$in_file") -> weather_hourly.csv (24 jam), weather_summary.csv"
printf '%s\n%s\n' "$hourly_file" "$summary_file"
