#!/usr/bin/env bash
# check_network.sh — cek konektivitas ke API per lapisan: gateway → DNS → TCP 443 → HTTPS.
# Input : weatherflow.conf (API_HOST, CURL_TIMEOUT_SEC)
# Output: satu baris hasil per lapisan di stdout + log di pipeline.log
# Exit  : 0 = API bisa dijangkau, 3 = ada lapisan yang gagal (lihat pesan)
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §10.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd ip ping getent nc curl

# report <OK|WARN|GAGAL> <lapisan> <pesan>: cetak ke layar dan catat ke log.
report() {
    local result="$1" layer="$2" message="$3"
    printf '[%-5s] %-7s : %s\n' "$result" "$layer" "$message"
    case "$result" in
        OK)   log_info "$layer: $message" ;;
        WARN) log_warn "$layer: $message" ;;
        *)    log_error "$layer: $message" ;;
    esac
}

# fail <lapisan> <pesan>: laporkan kegagalan lalu keluar dengan exit 3.
fail() {
    report GAGAL "$1" "$2"
    echo "HASIL: OFFLINE (gagal di lapisan $1)"
    exit "$E_NETWORK"
}

# ── Lapisan 1: gateway ──────────────────────────────────────────────────
# Tanpa default route, paket ke internet tidak tahu harus lewat mana.
gateway="$(ip route show default 2>/dev/null | awk '/^default/ { print $3; exit }')"
[[ -n "$gateway" ]] || fail gateway "tidak ada default route (cek 'ip route' dan adapter NAT VirtualBox)"

# Ping gagal TIDAK fatal: sebagian jaringan memblokir ICMP walaupun internet jalan.
if ping -c 1 -W 2 "$gateway" >/dev/null 2>&1; then
    report OK gateway "$gateway membalas ping"
else
    report WARN gateway "$gateway tidak membalas ping, lanjut cek DNS"
fi

# ── Lapisan 2: DNS ──────────────────────────────────────────────────────
# getent memakai resolver sistem (/etc/resolv.conf), sama seperti curl.
if api_ip="$(getent hosts "$API_HOST" | awk '{ print $1; exit }')" && [[ -n "$api_ip" ]]; then
    report OK dns "$API_HOST -> $api_ip"
else
    fail dns "$API_HOST tidak bisa di-resolve (cek /etc/resolv.conf)"
fi

# ── Lapisan 3: TCP port 443 ─────────────────────────────────────────────
# -z: hanya cek port terbuka tanpa kirim data; -w 5: batas waktu 5 detik.
# Tanpa -v, supaya tidak muncul pesan "DNS fwd/rev mismatch" yang bukan error.
if nc -z -w 5 "$API_HOST" 443 >/dev/null 2>&1; then
    report OK tcp443 "port 443 di $API_HOST terbuka"
else
    fail tcp443 "port 443 di $API_HOST tidak bisa dihubungi (firewall/proxy?)"
fi

# ── Lapisan 4: HTTPS ────────────────────────────────────────────────────
# Request kecil ke endpoint asli. Respons HTTP apa pun berarti jaringan + TLS jalan.
# Validasi isi data adalah tugas fetch_weather.sh, bukan script ini.
probe_url="https://$API_HOST/v1/forecast?latitude=0&longitude=0&hourly=temperature_2m&forecast_days=1"
curl_rc=0
result="$(curl -sS -o /dev/null -w '%{http_code} %{time_total}' \
    --max-time "$CURL_TIMEOUT_SEC" "$probe_url" 2>/dev/null)" || curl_rc=$?

if (( curl_rc != 0 )); then
    case "$curl_rc" in
        6)     reason="DNS gagal di curl" ;;
        7)     reason="koneksi ditolak" ;;
        28)    reason="timeout ${CURL_TIMEOUT_SEC} detik" ;;
        35|60) reason="TLS/sertifikat gagal (cek jam sistem)" ;;
        *)     reason="curl exit $curl_rc" ;;
    esac
    fail https "$reason"
fi

read -r http_code time_total <<< "$result"
if [[ "$http_code" == "200" ]]; then
    report OK https "HTTP $http_code dalam ${time_total} s"
else
    report WARN https "server menjawab HTTP $http_code dalam ${time_total} s (jaringan OK, API bermasalah)"
fi

echo "HASIL: ONLINE"
exit "$E_OK"
