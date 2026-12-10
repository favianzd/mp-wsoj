#!/usr/bin/env bash
# fetch_weather.sh — ambil data cuaca per jam untuk RUN_DATE dari Open-Meteo dan simpan JSON mentah.
# Input : weatherflow.conf (API_*), RUN_DATE (default hari ini), RUN_ID
# Output: $WF_DATA_DIR/raw/<RUN_DATE>/weather_<HHMMSS>.json (path dicetak ke stdout)
# Exit  : 0 = sukses, 3 = jaringan/curl gagal, 4 = HTTP bukan 200 atau JSON tidak valid
#         (exit 2 = jq/curl tidak terpasang, 5 = folder tidak bisa ditulis)
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §6.4, §10.
#
# Script ini TIDAK memakai data fallback. Jika gagal, run_pipeline.sh (H4) yang memutuskan
# memakai sample/weather_fallback.json.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd curl jq

# ── Tujuan file ─────────────────────────────────────────────────────────
out_dir="$WF_DATA_DIR/raw/$RUN_DATE"
ensure_dir "$out_dir"
# Jam diambil dari RUN_ID (contoh 20261208T100000 → 100000) agar semua file satu run cocok.
out_file="$out_dir/weather_${RUN_ID#*T}.json"

# ── Susun URL ───────────────────────────────────────────────────────────
# start_date = end_date = RUN_DATE → tepat 24 jam (00:00–23:00) untuk tanggal folder.
# "/" di zona waktu di-encode menjadi %2F.
url="${API_BASE_URL}?latitude=${API_LATITUDE}&longitude=${API_LONGITUDE}"
url+="&hourly=${API_HOURLY_VARS}&timezone=${API_TIMEZONE//\//%2F}"
url+="&start_date=${RUN_DATE}&end_date=${RUN_DATE}"

# ── Request ─────────────────────────────────────────────────────────────
wf_tmpfile tmp "$out_file"
log_info "request ke $API_HOST untuk tanggal $RUN_DATE"

# --retry 2: coba ulang 2 kali untuk error sementara (timeout, HTTP 5xx).
curl_rc=0
http_code="$(curl -sS --max-time "$CURL_TIMEOUT_SEC" --retry 2 --retry-delay 3 \
    -o "$tmp" -w '%{http_code}' "$url" 2>/dev/null)" || curl_rc=$?

if (( curl_rc != 0 )); then
    case "$curl_rc" in
        6)     reason="DNS gagal" ;;
        7)     reason="koneksi ditolak" ;;
        28)    reason="timeout ${CURL_TIMEOUT_SEC} detik" ;;
        35|60) reason="TLS/sertifikat gagal" ;;
        *)     reason="curl exit $curl_rc" ;;
    esac
    die "$E_NETWORK" "request gagal: $reason"
fi

if [[ "$http_code" != "200" ]]; then
    # Open-Meteo mengirim alasan error dalam JSON: {"error":true,"reason":"..."}
    api_reason="$(jq -r '.reason // empty' "$tmp" 2>/dev/null || true)"
    die "$E_DATA" "HTTP $http_code dari API${api_reason:+: $api_reason}"
fi

# ── Validasi isi ────────────────────────────────────────────────────────
# Lolos jika: 24 jam, semua jam bertanggal RUN_DATE, dan 4 variabel berupa array 24 elemen.
if ! jq -e --arg d "$RUN_DATE" '
        .hourly as $h
        | ($h.time | length) == 24
          and ($h.time | all(startswith($d)))
          and ([$h.temperature_2m, $h.relative_humidity_2m, $h.precipitation, $h.wind_speed_10m]
               | all(type == "array" and length == 24))
    ' "$tmp" >/dev/null 2>&1; then
    die "$E_DATA" "JSON tidak sesuai kontrak (harus 24 jam bertanggal $RUN_DATE dengan 4 variabel)"
fi

# ── Simpan ──────────────────────────────────────────────────────────────
wf_commit "$tmp" "$out_file"
log_info "HTTP 200, $(wc -c < "$out_file") bytes -> $out_file"
printf '%s\n' "$out_file"
