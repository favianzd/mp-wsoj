# H2 — Kia (Data Engineer)

**Tanggal:** Selasa, 8 Desember 2026 · **Waktu:** ±2 jam · **Branch:** `feature/de-ingest-weather`
**Reviewer PR-mu:** Favian · **Kamu me-review:** PR Marvin (`feature/sa-common`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md)

> **PERHATIAN:** Scriptmu memakai `scripts/lib/common.sh` buatan Marvin. **Mulai setelah Marvin mengirim pesan "PR common.sh sudah dibuat".** Langkah 1 (review PR Marvin) adalah langkah pertamamu.

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `scripts/check_network.sh` | Cek koneksi ke API per lapisan: gateway → DNS → TCP 443 → HTTPS |
| `scripts/fetch_weather.sh` | Ambil data cuaca 24 jam dari Open-Meteo, validasi dengan `jq`, simpan ke `data/raw/<tanggal>/` |
| `sample/weather_fallback.json` | Data cadangan jika API tidak bisa dihubungi saat demo |

**Selesai jika:** semua tes di Langkah 2 dan 3 menghasilkan exit code sesuai tabel, PR ke `dev` sudah dibuat, dan PR Marvin sudah di-merge.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan | 5 menit |
| 1. Review + merge PR Marvin | 15 menit |
| 2. `check_network.sh` | 30 menit |
| 3. `fetch_weather.sh` | 40 menit |
| 4. Data fallback | 10 menit |
| 5. Commit, push, PR | 15 menit |

---

## Langkah 0 — Persiapan (sekali saja)

Atur mode pengembangan. Di VM pengembangan, script memakai folder repo, bukan `/opt/weatherflow`. Lewati langkah ini jika `echo $WF_HOME` sudah menampilkan `/home/<user>/weatherflow`.
```bash
cat >> ~/.bashrc <<'WF_EOF'
# WeatherFlow — mode pengembangan (ARCHITECTURE.md §4)
export WF_HOME="$HOME/weatherflow"
export WF_WEB_ROOT="$HOME/weatherflow/tmp/www"
WF_EOF
source ~/.bashrc
echo "$WF_HOME"
```
**Diharapkan:** `/home/<user>/weatherflow`.

**Cara menempel kode.** Setiap blok kode berisi perintah `cat > file <<'WF_EOF' … WF_EOF`.
1. Klik tombol **Copy** di pojok kanan blok (di halaman GitHub).
2. Tempel di terminal VM, di folder `~/weatherflow`.
3. Tekan Enter jika prompt belum kembali.

---

## Langkah 1 — Review dan merge PR Marvin

**Tujuan:** memastikan `common.sh` bekerja di VM-mu sebelum kamu memakainya. Kamu juga mengenal fungsi yang akan kamu panggil.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/sa-common
./tests/test_common.sh
```
**Diharapkan:** baris terakhir `Hasil: 19 lulus, 0 gagal`.

**Daftar periksa:**
- [ ] `Hasil: 19 lulus, 0 gagal`.
- [ ] `config/weatherflow.conf` berisi `API_LATITUDE="-7.25"` dan `API_LONGITUDE="112.75"`.
- [ ] `scripts/lib/common.sh` punya fungsi `log_info`, `die`, `require_cmd`, `ensure_dir`, `wf_tmpfile`, `wf_commit`, `resource_snapshot` (`grep -E '^[a-z_]+\(\)' scripts/lib/common.sh`).

Jika semua tercentang:
1. Buka PR Marvin di GitHub → **Files changed** → **Review changes** → **Approve** → **Submit review**.
2. Klik **Merge pull request** → **Confirm merge**.

Jika ada `[GAGAL]`: pilih **Request changes**, tempel output-nya, dan kabari Marvin. Jangan lanjut sebelum Marvin memperbaikinya.

**Fungsi `common.sh` yang kamu pakai:**

| Fungsi | Contoh | Fungsi |
|---|---|---|
| `log_info` / `log_warn` / `log_error` | `log_info "HTTP 200"` | Tulis log ke layar dan `logs/pipeline.log` |
| `die <kode> <pesan>` | `die "$E_NETWORK" "DNS gagal"` | Catat ERROR lalu keluar dengan kode tersebut |
| `require_cmd` | `require_cmd curl jq` | Keluar dengan exit 2 jika perintah tidak terpasang |
| `ensure_dir` | `ensure_dir "$out_dir"` | Buat folder; exit 5 jika gagal |
| `wf_tmpfile` + `wf_commit` | lihat `fetch_weather.sh` | Tulis ke file sementara lalu `mv` (atomik) |
| `$E_NETWORK`, `$E_DATA`, … | `exit "$E_OK"` | Kode exit standar (ARCHITECTURE.md §5.1) |

---

## Langkah 2 — `scripts/check_network.sh`

**Tujuan:** sebelum mengambil data, pastikan API bisa dijangkau. Jika gagal, script menyebut **lapisan mana** yang gagal. Ini memudahkan diagnosis.

**2.1 Buat branch dari `dev` terbaru** (yang sudah berisi `common.sh`):
```bash
git switch dev
git pull origin dev
ls scripts/lib/common.sh          # harus ada
git switch -c feature/de-ingest-weather
```

**2.2 Buat script:**
```bash
cat > scripts/check_network.sh <<'WF_EOF'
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
WF_EOF
chmod +x scripts/check_network.sh
```

**2.3 Uji kondisi normal:**
```bash
./scripts/check_network.sh; echo "exit=$?"
```
**Diharapkan** (IP dan waktu berbeda):
```
2026-12-08T13:00:01+07:00 [INFO] [run=20261208T130001] [check_network] gateway: 10.0.2.2 membalas ping
...
[OK   ] gateway : 10.0.2.2 membalas ping
[OK   ] dns     : api.open-meteo.com -> 188.40.99.226
[OK   ] tcp443  : port 443 di api.open-meteo.com terbuka
[OK   ] https   : HTTP 200 dalam 0.512345 s
HASIL: ONLINE
exit=0
```
> **CATATAN:** Baris berawalan tanggal adalah log (ke stderr). Baris `[OK …]` adalah output utama (ke stdout). Untuk melihat output utama saja: `./scripts/check_network.sh 2>/dev/null`.

**2.4 Uji kondisi gagal:**
```bash
API_HOST=offline.invalid ./scripts/check_network.sh 2>/dev/null; echo "exit=$?"
```
**Diharapkan:**
```
[OK   ] gateway : 10.0.2.2 membalas ping
[GAGAL] dns     : offline.invalid tidak bisa di-resolve (cek /etc/resolv.conf)
HASIL: OFFLINE (gagal di lapisan dns)
exit=3
```

**Penjelasan per lapisan:**

| Lapisan | Perintah | Jika gagal |
|---|---|---|
| gateway | `ip route show default`, `ping -c 1 -W 2` | Tidak ada route → exit 3. Ping tidak dibalas → hanya WARN (sebagian jaringan memblokir ICMP) |
| dns | `getent hosts` | exit 3. Nama tidak bisa diubah menjadi IP |
| tcp443 | `nc -z -w 5 host 443` | exit 3. Firewall/proxy memblokir port HTTPS |
| https | `curl -w '%{http_code} %{time_total}'` | exit 3 jika curl gagal (timeout, TLS). HTTP bukan 200 → hanya WARN, karena jaringan tetap jalan |

---

## Langkah 3 — `scripts/fetch_weather.sh`

**Tujuan:** mengambil data 24 jam untuk satu tanggal, memvalidasi isinya, lalu menyimpan JSON mentah apa adanya.

**3.1 Buat script:**
```bash
cat > scripts/fetch_weather.sh <<'WF_EOF'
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
WF_EOF
chmod +x scripts/fetch_weather.sh
```

**3.2 Uji kondisi normal:**
```bash
./scripts/fetch_weather.sh; echo "exit=$?"
```
**Diharapkan:**
```
2026-12-08T13:05:10+07:00 [INFO] [run=20261208T130510] [fetch_weather] request ke api.open-meteo.com untuk tanggal 2026-12-08
2026-12-08T13:05:11+07:00 [INFO] [run=20261208T130510] [fetch_weather] HTTP 200, 1287 bytes -> /home/<user>/weatherflow/data/raw/2026-12-08/weather_130510.json
/home/<user>/weatherflow/data/raw/2026-12-08/weather_130510.json
exit=0
```

**3.3 Periksa isi file:**
```bash
f="$(ls -t data/raw/$(date +%F)/weather_*.json | head -1)"
jq '.hourly.time | length' "$f"                    # 24
jq -r '.hourly.time[0], .hourly.time[23]' "$f"     # <tanggal>T00:00 dan <tanggal>T23:00
jq -c '.hourly_units' "$f"
ls -l "$f"                                          # -rw-r----- (640)
```

**3.4 Uji kondisi lain:**

| Uji | Perintah | Exit yang diharapkan |
|---|---|---|
| Tanggal lampau | `RUN_DATE=2026-12-01 ./scripts/fetch_weather.sh` | `0`, file di `data/raw/2026-12-01/` |
| Host salah | `API_HOST=offline.invalid ./scripts/fetch_weather.sh; echo "exit=$?"` | `3`, log `request gagal: DNS gagal` |
| Tanggal di luar jangkauan API | `RUN_DATE=2031-01-01 ./scripts/fetch_weather.sh; echo "exit=$?"` | `4`, log `HTTP 400 dari API: Parameter 'start_date' is out of allowed range …` |

Setelah uji gagal, pastikan tidak ada file sementara yang tertinggal:
```bash
find data -name '*.tmp'          # harus kosong
```

**Penjelasan bagian penting:**
- **`start_date` = `end_date` = `RUN_DATE`** → API mengirim tepat 24 jam (00:00–23:00) untuk tanggal folder.
- **`${API_TIMEZONE//\//%2F}`** → mengganti `/` dengan `%2F` (URL encoding) agar `Asia/Jakarta` aman di URL.
- **`--retry 2`** → curl mencoba ulang 2 kali untuk error sementara (timeout, HTTP 5xx).
- **`curl_rc=0; … || curl_rc=$?`** → dengan `set -e`, curl yang gagal akan menghentikan script tanpa pesan. Pola ini menangkap kode exit curl agar bisa diterjemahkan menjadi pesan yang jelas.
- **Validasi `jq -e`** → `-e` membuat jq keluar dengan exit 1 jika hasil filter `false`. Filter memeriksa 24 jam, tanggal sesuai, dan 4 variabel berupa array 24 elemen.
- **stdout = path file** → `run_pipeline.sh` (H4) menangkap path ini untuk tahap transformasi.

---

## Langkah 4 — Data fallback

**Tujuan:** jika internet mati saat demo, pipeline tetap menghasilkan dashboard dari data cadangan (ARCHITECTURE.md §6.5). Demo tidak boleh bergantung pada kondisi jaringan.

```bash
f="$(ls -t data/raw/$(date +%F)/weather_*.json | head -1)"
cp "$f" sample/weather_fallback.json
jq -e '.hourly.time | length == 24' sample/weather_fallback.json
jq -r '.hourly.time[0]' sample/weather_fallback.json
```
**Diharapkan:** `true`, lalu tanggal hari ini `…T00:00`.

> **CATATAN:** Tanggal di file fallback tetap tanggal aslinya (hari ini). Saat dipakai nanti, dashboard menandai sumber data sebagai `fallback`. Ini disengaja agar data cadangan tidak dianggap data baru.

---

## Langkah 5 — Commit, push, dan PR

```bash
git status            # 3 file baru; data/ dan logs/ TIDAK boleh muncul
git add scripts/check_network.sh
git commit -m "feat(network): cek konektivitas per lapisan gateway, DNS, TCP, HTTPS"
git add scripts/fetch_weather.sh
git commit -m "feat(fetch): ambil data cuaca 24 jam dari Open-Meteo dengan validasi jq"
git add sample/weather_fallback.json
git commit -m "feat(sample): data cuaca cadangan untuk mode offline"
git push -u origin feature/de-ingest-weather
```
**Diharapkan:** setiap commit menampilkan `pre-commit: OK (0 peringatan).` Jika muncul `[PERINGATAN] belum executable`, jalankan `chmod +x <file> && git add <file>` lalu commit ulang.

**Buat PR di GitHub:**
1. Klik **Compare & pull request**. Pastikan **base: `dev`**, **compare: `feature/de-ingest-weather`**.
2. Judul: `feat(ingest): check_network, fetch_weather, dan data fallback`.
3. Deskripsi: tempel output Langkah 2.3, 2.4, dan 3.2.
4. **Reviewers:** pilih Favian. Klik **Create pull request**.

Kirim pesan ke grup: "PR ingest sudah dibuat, Favian bisa review."

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `…/lib/common.sh: No such file or directory` | Branch dibuat sebelum PR Marvin di-merge | `git switch dev && git pull origin dev`, lalu `git switch feature/de-ingest-weather && git merge dev` |
| `perintah tidak ditemukan: nc` (exit 2) | Paket belum terpasang | `sudo apt install -y netcat-openbsd` |
| `[WARN] gateway … tidak membalas ping` | ICMP diblokir | Bukan error. Script tetap lanjut |
| `tidak bisa membuat folder /opt/weatherflow/...` (exit 5) | `WF_HOME` belum di-set | Ulangi Langkah 0, buka terminal baru |
| `request gagal: TLS/sertifikat gagal` | Jam VM salah | `timedatectl`; pastikan `System clock synchronized: yes` |
| `JSON tidak sesuai kontrak` (exit 4) | Respons API berubah atau tidak lengkap | Simpan respons: `curl -s "<url>" > /tmp/r.json`, kirim ke grup |

## Checklist akhir H2

- [ ] PR Marvin sudah di-review dan di-merge.
- [ ] `check_network.sh`: normal → exit 0, host salah → exit 3.
- [ ] `fetch_weather.sh`: normal → exit 0, host salah → exit 3, tanggal di luar jangkauan → exit 4.
- [ ] `sample/weather_fallback.json` valid (24 jam).
- [ ] PR `feature/de-ingest-weather` → `dev` dibuat, reviewer Favian.
- [ ] Laporan harian dikirim ke grup (format di RENCANA_KERJA.md §4).

**Persiapan H3:** baca ARCHITECTURE.md §6.4–§6.7. Besok kamu membuat `fetch_access_log.sh`, `transform_weather.sh`, dan `transform_access_log.sh`.
