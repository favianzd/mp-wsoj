# H3 — Kia (Data Engineer)

**Tanggal:** Rabu, 9 Desember 2026 · **Waktu:** ±2 jam · **Branch:** `feature/de-transform`
**Reviewer PR-mu:** Favian · **Kamu me-review:** PR Marvin (`feature/sa-setup-archive`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `sample/access_sample.log` | Contoh access log (17 baris tanggal 8 Des, termasuk 2 baris rusak) untuk uji yang hasilnya pasti |
| `scripts/fetch_access_log.sh` | Ambil baris access log Apache bertanggal `RUN_DATE` → `data/raw/<tanggal>/access.log` |
| `scripts/transform_weather.sh` | JSON → `weather_hourly.csv` (24 jam) + `weather_summary.csv` (statistik harian) |
| `scripts/transform_access_log.sh` | Access log → `access_summary.csv` (total request, IP unik, kode status, 5 path teratas) |

**Selesai jika:** semua uji di Langkah 1–3 sesuai tabel, 3 screenshot wajib (📸 S03–S05) tersimpan, PR dibuat, dan PR Marvin sudah di-review.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan + akses log Apache | 10 menit |
| 1. `fetch_access_log.sh` | 25 menit |
| 2. `transform_weather.sh` | 30 menit |
| 3. `transform_access_log.sh` | 25 menit |
| 4. Commit, push, PR | 10 menit |
| 5. Review PR Marvin | 20 menit |

---

## Langkah 0 — Persiapan

**0.1 Cek mode pengembangan.**
```bash
echo "$WF_HOME"
```
**Diharapkan:** `/home/<user>/weatherflow`. Jika kosong, jalankan Langkah 0 di [H2_KIA.md](H2_KIA.md) lebih dulu.

**0.2 Ambil `dev` terbaru dan buat branch.**
```bash
cd ~/weatherflow
git switch dev
git pull origin dev
git switch -c feature/de-transform
```

**0.3 Beri user-mu akses baca log Apache.** File `/var/log/apache2/access.log` milik `root:adm` dengan mode `640`. Hanya anggota grup `adm` yang boleh membacanya.
```bash
sudo usermod -aG adm "$USER"
```
Keluar dari SSH/terminal, lalu masuk lagi. Keanggotaan grup baru hanya berlaku setelah login ulang.
```bash
id -nG | grep -w adm && head -1 /var/log/apache2/access.log
```
**Diharapkan:** daftar grupmu memuat `adm`, lalu satu baris log Apache.

> **CATATAN:** Di VM integrasi, pipeline berjalan sebagai user `weatherflow`. Marvin memasukkan user itu ke grup `adm` lewat `setup_system.sh` hari ini.

**Cara menempel kode:** sama seperti H2. Salin seluruh blok (termasuk baris `cat > … <<'WF_EOF'` dan `WF_EOF`), lalu tempel di terminal, di folder `~/weatherflow`.

---

## Langkah 1 — `scripts/fetch_access_log.sh`

**Tujuan:** mengambil baris access log Apache yang bertanggal `RUN_DATE` (R04). Hasilnya menjadi input statistik akses.

**1.1 Buat data contoh dan script:**
```bash
cat > sample/access_sample.log <<'WF_EOF'
192.168.26.11 - - [07/Dec/2026:23:58:10 +0700] "GET / HTTP/1.1" 200 10703 "-" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
192.168.26.11 - - [08/Dec/2026:08:01:12 +0700] "GET / HTTP/1.1" 200 10703 "-" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
192.168.26.11 - - [08/Dec/2026:08:01:12 +0700] "GET /style.css HTTP/1.1" 200 3120 "http://192.168.26.10/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
192.168.26.11 - - [08/Dec/2026:08:01:13 +0700] "GET /favicon.ico HTTP/1.1" 404 490 "http://192.168.26.10/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
192.168.26.11 - - [08/Dec/2026:08:06:12 +0700] "GET / HTTP/1.1" 304 247 "-" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
192.168.26.11 - - [08/Dec/2026:08:06:12 +0700] "GET /style.css HTTP/1.1" 304 247 "http://192.168.26.10/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
127.0.0.1 - - [08/Dec/2026:09:00:01 +0700] "GET / HTTP/1.1" 200 10703 "-" "curl/8.14.1"
127.0.0.1 - - [08/Dec/2026:09:30:01 +0700] "GET / HTTP/1.1" 200 10703 "-" "curl/8.14.1"
::1 - - [08/Dec/2026:10:00:02 +0700] "GET / HTTP/1.1" 200 10703 "-" "curl/8.14.1"
192.168.26.11 - - [08/Dec/2026:10:12:40 +0700] "GET /datasets/2026-12-08/weather_hourly.csv HTTP/1.1" 200 1013 "http://192.168.26.10/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
192.168.26.11 - - [08/Dec/2026:10:12:44 +0700] "GET /datasets/2026-12-08/weather_summary.csv HTTP/1.1" 200 188 "http://192.168.26.10/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
10.0.2.2 - - [08/Dec/2026:11:20:05 +0700] "GET /search?q=<script>alert(1)</script> HTTP/1.1" 404 490 "-" "sqlmap/1.8"
10.0.2.2 - - [08/Dec/2026:11:20:06 +0700] "GET /search?q=<script>alert(1)</script> HTTP/1.1" 404 490 "-" "sqlmap/1.8"
10.0.2.2 - - [08/Dec/2026:11:20:09 +0700] "GET /a,b HTTP/1.1" 404 490 "-" "sqlmap/1.8"
192.168.26.11 - - [08/Dec/2026:13:45:00 +0700] "GET / HTTP/1.1" 200 10703 "-" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
192.168.26.11 - - [08/Dec/2026:13:45:00 +0700] "GET /style.css HTTP/1.1" 200 3120 "http://192.168.26.10/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
127.0.0.1 - - [08/Dec/2026:14:02:11 +0700] "-" 408 0 "-" "-"
baris rusak [08/Dec/2026:15:00:00 +0700] tanpa format combined
192.168.26.11 - - [09/Dec/2026:00:00:03 +0700] "GET / HTTP/1.1" 200 10703 "-" "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
WF_EOF
cat > scripts/fetch_access_log.sh <<'WF_EOF'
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
WF_EOF
chmod +x scripts/fetch_access_log.sh
```

**1.2 Uji dengan data contoh** (hasil pasti, mudah dicek):
```bash
RUN_DATE=2026-12-08 WF_APACHE_LOG=sample/access_sample.log ./scripts/fetch_access_log.sh; echo "exit=$?"
wc -l data/raw/2026-12-08/access.log
```
**Diharapkan:** log `17 baris dari sample/access_sample.log -> …`, `exit=0`, lalu `17 data/raw/2026-12-08/access.log`.
File contoh berisi 19 baris. Baris tanggal 7 dan 9 Des tidak ikut terambil.

**1.3 Uji dengan log Apache asli:**
```bash
for i in 1 2 3; do curl -s -o /dev/null http://localhost/; done
./scripts/fetch_access_log.sh; echo "exit=$?"
tail -3 "data/raw/$(date +%F)/access.log"
```
**Diharapkan:** `exit=0`, lalu 3 baris terakhir berisi `127.0.0.1 … "GET / HTTP/1.1" 200 …` dengan tanggal hari ini.

> 📸 **S03 — Screenshot wajib (R04).** Isi layar: perintah dan output Langkah 1.3 (`fetch_access_log.sh`, `exit=0`, dan 3 baris log bertanggal hari ini). Nama file: `S03_kia_fetch_access_log.png`.

**1.4 Uji kondisi gagal:**

| Uji | Perintah | Hasil yang diharapkan |
|---|---|---|
| Log tidak ada | `WF_APACHE_LOG=/tidak/ada.log ./scripts/fetch_access_log.sh; echo "exit=$?"` | `access log tidak ditemukan`, `exit=5` |
| Format tanggal salah | `RUN_DATE=08-12-2026 ./scripts/fetch_access_log.sh; echo "exit=$?"` | `RUN_DATE harus YYYY-MM-DD`, `exit=2` |
| Tidak ada request di tanggal itu | `RUN_DATE=2026-12-05 WF_APACHE_LOG=sample/access_sample.log ./scripts/fetch_access_log.sh` | `[WARN] tidak ada request pada 2026-12-05`, file kosong tetap dibuat, `exit=0` |

**Penjelasan:**
- **`date +%d/%b/%Y`** dengan `LC_ALL=C` menghasilkan `08/Dec/2026`, sama persis dengan format waktu Apache `[08/Dec/2026:10:15:02 +0700]`.
- **`grep -F`** membaca pola sebagai teks biasa. Tanpa `-F`, karakter `[` dianggap awal kelompok regex.
- **`access.log.1`** juga dibaca. `logrotate` memindahkan log lama ke `.1` setiap hari. Jika rotasi terjadi siang hari, sebagian baris hari ini ada di `.1`.
- **Exit grep 1** (tidak ada baris cocok) bukan error. Hanya exit 2 yang dianggap gagal.

---

## Langkah 2 — `scripts/transform_weather.sh`

**Tujuan:** mengubah JSON mentah menjadi CSV bersih (R06) dan ringkasan statistik (R07) dengan Linux pipeline `jq → sed → awk` (R05).

**2.1 Buat script:**
```bash
cat > scripts/transform_weather.sh <<'WF_EOF'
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
WF_EOF
chmod +x scripts/transform_weather.sh
```

**2.2 Jalankan dengan data hari ini:**
```bash
./scripts/fetch_weather.sh >/dev/null       # pastikan ada JSON hari ini
./scripts/transform_weather.sh; echo "exit=$?"
D="data/clean/$(date +%F)"
head -4 "$D/weather_hourly.csv"
awk -F, '{ print NF }' "$D/weather_hourly.csv" | sort | uniq -c
cat "$D/weather_summary.csv"
```
**Diharapkan** (angka berbeda sesuai cuaca):
```
time,temperature_c,humidity_pct,precipitation_mm,wind_speed_kmh
2026-12-09T00:00,29.2,83,0.00,8.2
2026-12-09T01:00,29.2,82,0.00,8.6
2026-12-09T02:00,29.3,78,0.00,8.9
     25 5
date,temp_min_c,temp_max_c,temp_avg_c,humidity_avg_pct,precipitation_total_mm,wind_max_kmh,valid_hours,source,fetched_at
2026-12-09,28.5,34.7,31.0,70.4,1.5,10.2,24,api,2026-12-09T13:05:11+07:00
```
`25 5` artinya 25 baris (1 header + 24 data), dan semuanya punya 5 kolom.

**2.3 Cocokkan ringkasan dengan perhitungan manual** (bukti R07):
```bash
awk -F, 'NR > 1 { s += $2; n++; if (min == "" || $2 < min) min = $2; if ($2 > max) max = $2 }
         END { printf "manual: min %.1f max %.1f avg %.1f dari %d jam\n", min, max, s / n, n }' "$D/weather_hourly.csv"
```
**Diharapkan:** min, max, dan avg sama dengan kolom `temp_min_c`, `temp_max_c`, dan `temp_avg_c` di `weather_summary.csv`.

> 📸 **S04 — Screenshot wajib (R05, R06, R07).** Isi layar: output Langkah 2.2 (header + 3 baris CSV, `25 5`, isi ringkasan) dan hasil perhitungan manual 2.3. Nama file: `S04_kia_transform_weather.png`.

**2.4 Uji mode fallback dan kondisi gagal:**

| Uji | Perintah | Hasil yang diharapkan |
|---|---|---|
| Fallback | `DATA_SOURCE=fallback RUN_DATE=2026-12-01 ./scripts/transform_weather.sh sample/weather_fallback.json` lalu `cat data/clean/2026-12-01/weather_summary.csv` | `exit 0`; kolom `source` = `fallback`; kolom `date` = tanggal asli data (`2026-12-08`) |
| Tidak ada JSON | `RUN_DATE=2026-11-01 ./scripts/transform_weather.sh; echo "exit=$?"` | `tidak ada weather_*.json`, `exit=5` |
| Sumber salah | `DATA_SOURCE=xyz ./scripts/transform_weather.sh; echo "exit=$?"` | `exit=2` |

> **CATATAN:** Uji fallback memakai `RUN_DATE=2026-12-01` agar tidak menimpa hasil hari ini.

**Penjelasan pipeline:**

| Tahap | Perintah | Fungsi |
|---|---|---|
| `jq` | `transpose[] \| @csv` | JSON menyimpan 5 array terpisah (waktu, suhu, …). `transpose` mengubahnya menjadi 24 baris; `@csv` memformat setiap baris. `null` menjadi field kosong |
| `sed` | `s/"//g` | `@csv` memberi tanda kutip pada teks waktu. Kontrak CSV kita tanpa kutip |
| `awk` | regex angka | Kolom 2–5 harus angka. Nilai lain dikosongkan agar statistik tidak rusak |
| `awk` | ringkasan | min, max, rata-rata dari field yang tidak kosong; `printf "%.1f"` untuk 1 desimal |

**Kenapa jumlah baris dicek (`data_rows == 24`)?** Jika API berubah format, lebih baik pipeline berhenti dengan exit 4 daripada menyimpan CSV yang salah tanpa peringatan.

---

## Langkah 3 — `scripts/transform_access_log.sh`

**Tujuan:** menghitung statistik akses web dengan `awk`, `cut`, `sort`, dan `uniq` (R05, R07).

**3.1 Buat script:**
```bash
cat > scripts/transform_access_log.sh <<'WF_EOF'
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
WF_EOF
chmod +x scripts/transform_access_log.sh
```

**3.2 Uji dengan data contoh** (dari Langkah 1.2):
```bash
RUN_DATE=2026-12-08 ./scripts/transform_access_log.sh; echo "exit=$?"
cat data/clean/2026-12-08/access_summary.csv
```
**Diharapkan** (persis):
```
… [WARN] … 2 baris tidak sesuai format combined, dilewati
… [INFO] … 15 request, 4 IP unik dari access.log -> access_summary.csv
exit=0
metric,key,value
total_requests,all,15
unique_ips,all,4
status,200,9
status,304,2
status,404,4
top_path,/,6
top_path,/style.css,3
top_path,/search?q=<script>alert(1)</script>,2
top_path,/a%2Cb,1
top_path,/datasets/2026-12-08/weather_hourly.csv,1
```

**3.3 Cocokkan dengan perhitungan manual:**
```bash
awk '$9 ~ /^[0-9][0-9][0-9]$/ { print $9 }' data/raw/2026-12-08/access.log | sort | uniq -c
```
**Diharapkan:** `9 200`, `2 304`, `4 404`. Angka sama dengan baris `status` di CSV.

> 📸 **S05 — Screenshot wajib (R05, R07).** Isi layar: isi `access_summary.csv` (3.2) dan hasil manual `sort | uniq -c` (3.3). Nama file: `S05_kia_transform_access_log.png`.

**3.4 Jalankan dengan log asli hari ini:**
```bash
./scripts/transform_access_log.sh && cat "data/clean/$(date +%F)/access_summary.csv"
```

**Penjelasan:**
- **Format combined Apache:** `$1` IP, `$4` waktu, `$6` method (diawali `"`), `$7` path, `$9` status.
- **Baris rusak** (misalnya request `"-" 408` tanpa method, atau teks acak) dilewati dan dihitung sebagai WARN. Script tidak berhenti karena satu baris rusak.
- **Koma di path → `%2C`.** Tanpa ini, path `/a,b` membuat CSV punya 4 kolom.
- **Path `<script>` tetap tersimpan apa adanya di CSV.** CSV adalah data. Pengamanan XSS dilakukan saat render HTML (H4), sesuai ARCHITECTURE.md §6.10.
- **`awk 'NR <= 5'` bukan `head -5`.** `head` menutup pipe lebih awal. Dengan `set -o pipefail`, `sort` yang terkena SIGPIPE membuat script gagal tanpa alasan jelas.

---

## Langkah 4 — Commit, push, dan PR

```bash
git status            # 4 file baru; data/ TIDAK boleh muncul
git add sample/access_sample.log scripts/fetch_access_log.sh
git commit -m "feat(fetch): ambil access log Apache per tanggal"
git add scripts/transform_weather.sh
git commit -m "feat(transform): JSON cuaca ke CSV per jam dan ringkasan harian"
git add scripts/transform_access_log.sh
git commit -m "feat(transform): statistik access log ke access_summary.csv"
git push -u origin feature/de-transform
```
Buat PR: base **`dev`**, judul `feat(transform): access log, CSV cuaca, dan statistik akses`, reviewer **Favian**. Tempel output Langkah 2.2 dan 3.2 di deskripsi.

---

## Langkah 5 — Review PR Marvin (target sebelum 21.00)

PR `feature/sa-setup-archive` berisi `scripts/admin/setup_system.sh` dan `scripts/archive_old_data.sh`.

> **PERHATIAN:** **Jangan** menjalankan `setup_system.sh` di VM-mu. Script itu membuat user sistem dan mengubah permission `/var/www/html`. Marvin sudah mengujinya di VM-nya, dan Favian menjalankannya di VM integrasi pada H4.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/sa-setup-archive
bash -n scripts/admin/setup_system.sh && echo "sintaks OK"

# Uji arsip dengan folder palsu di folder sementara
export WF_DATA_DIR="$(mktemp -d)/data"
for d in 2026-12-01 2026-12-04 2026-12-06; do mkdir -p "$WF_DATA_DIR/raw/$d" "$WF_DATA_DIR/clean/$d"; echo x > "$WF_DATA_DIR/raw/$d/f.json"; done
RUN_DATE=2026-12-08 ./scripts/archive_old_data.sh; echo "exit=$?"
ls "$WF_DATA_DIR/raw" "$WF_DATA_DIR/archive"
unset WF_DATA_DIR
```
**Diharapkan:** `diarsipkan: 2`, `exit=0`. `raw/` hanya berisi `2026-12-06`; `archive/` berisi `2026-12-01.tar.gz` dan `2026-12-04.tar.gz`.

**Daftar periksa:**
- [ ] `setup_system.sh` lolos `bash -n`.
- [ ] Uji arsip sesuai hasil di atas.
- [ ] Deskripsi PR memuat output `setup_system.sh` dan uji `Permission denied` dari VM Marvin.

Jika semua tercentang: **Approve** → **Merge pull request**. Lalu `git switch dev && git pull origin dev`.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `… tidak bisa dibaca oleh user … (masukkan user ke grup adm)` | Belum login ulang setelah `usermod` | Keluar dari SSH, masuk lagi, cek `id -nG` |
| `tidak ada weather_*.json di raw/<tanggal>` | Belum ada fetch hari ini | `./scripts/fetch_weather.sh` dulu |
| `CSV per jam berisi N baris, seharusnya 24` | Respons API tidak lengkap | Simpan JSON-nya, kirim ke grup |
| CSV `access_summary` kosong (hanya header + 0) | Belum ada request ke Apache hari ini | Jalankan `curl -s http://localhost/ >/dev/null` beberapa kali, ulangi Langkah 1.3 |
| Angka manual berbeda dengan ringkasan | Perintah manual dijalankan pada file lain | Pastikan variabel `D` menunjuk tanggal yang sama |

## Checklist akhir H3

- [ ] `fetch_access_log.sh`: contoh → 17 baris; log asli → `exit=0`; uji gagal sesuai tabel.
- [ ] `transform_weather.sh`: `25 5`, ringkasan = perhitungan manual, fallback → `source=fallback`.
- [ ] `transform_access_log.sh`: CSV contoh persis seperti 3.2.
- [ ] 📸 S03, S04, S05 tersimpan.
- [ ] PR `feature/de-transform` dibuat, reviewer Favian.
- [ ] PR Marvin di-review.
- [ ] Laporan harian dikirim ke grup.

**Persiapan H4:** baca ARCHITECTURE.md §6.3 (`last_run.status`), §6.9, dan §6.10. Besok kamu membuat `render_dashboard.sh` dan `run_pipeline.sh`.
