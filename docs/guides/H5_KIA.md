# H5 — Kia (Data Engineer)

**Tanggal:** 11–12 Desember 2026 (sesi kedua, setelah H4) · **Waktu:** ±2 jam · **Branch:** `feature/de-test-data`
**Reviewer PR-mu:** Favian · **Kamu me-review:** tidak ada PR hari ini
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| Hasil | Isi |
|---|---|
| `tests/test_data.sh` | Uji otomatis kebenaran data satu tanggal: setiap angka di CSV dihitung ulang dengan cara lain (`jq` dari JSON mentah, `grep` dari access log mentah), lalu dicocokkan dengan dataset web dan dashboard (R05–R08, R27, R28) |
| Bukti struktur folder | 📸 S20 (R08, R25) |
| Bukti dashboard saat gagal/fallback | 📸 S21 (R29) |

H5 adalah hari **uji**. Tidak ada script pipeline baru. Kode yang kamu tambahkan hanya script uji yang bisa dijalankan ulang kapan saja, termasuk saat demo.

**Selesai jika:** `test_data.sh` lulus semua di VM-mu, uji fallback sesuai tabel, 📸 S20 dan S21 tersimpan, dan PR dibuat.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan | 5 menit |
| 1. `tests/test_data.sh` | 35 menit |
| 2. Struktur folder (📸 S20) | 15 menit |
| 3. Dashboard saat DEGRADED dan FAIL (📸 S21) | 40 menit |
| 4. Commit, push, PR | 10 menit |

---

## Langkah 0 — Persiapan

```bash
echo "$WF_HOME"                    # folder repo-mu (mode pengembangan)
cd "$WF_HOME"
git switch dev
git pull origin dev
git switch -c feature/de-test-data
./scripts/run_pipeline.sh 2>/dev/null | tail -1      # STATUS=OK … (data hari ini)
```

**Cara menempel kode:** sama seperti H2–H4. Salin seluruh blok, lalu tempel di terminal, di folder repo-mu.

**Screenshot:** simpan di Google Drive tim, folder `Laporan WeatherFlow/Screenshot Laporan/`, dengan nama file yang tertulis di setiap tanda 📸.

---

## Langkah 1 — `tests/test_data.sh`

**Tujuan:** membuktikan bahwa angka di CSV dan dashboard **benar**, bukan hanya "ada". Script ini tidak memakai ulang kode transform. Setiap angka dihitung ulang dengan tool lain, jadi jika ada bug di transform, uji ini gagal.

**1.1 Buat script:**
```bash
cat > tests/test_data.sh <<'WF_EOF'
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
WF_EOF
chmod +x tests/test_data.sh
```

**1.2 Jalankan untuk data hari ini:**
```bash
./tests/test_data.sh; echo "exit=$?"
```
**Diharapkan:**
```
Uji data untuk tanggal 2026-12-1x (/home/<user>/…/data)
1. weather_hourly.csv
  [LULUS] file ada
  …
5. Status run dan struktur folder
  …
  [LULUS] semua arsip .tar.gz bisa dibaca (tar -tzf)

Hasil: 33 lulus, 0 gagal
exit=0
```

**1.3 Buktikan uji ini bisa mendeteksi kesalahan.** Rusak satu angka, jalankan uji, lalu kembalikan:
```bash
S="data/clean/$(date +%F)/weather_summary.csv"
cp "$S" /tmp/summary.bak
awk -F, -v OFS=, 'NR == 2 { $3 = $3 + 1 } 1' /tmp/summary.bak > "$S"
./tests/test_data.sh | grep -E 'GAGAL|Hasil'
cp /tmp/summary.bak "$S"
./tests/test_data.sh | tail -1
```
**Diharapkan:**
```
  [GAGAL] temp_max_c = max JSON
  [GAGAL] datasets/2026-12-1x identik dengan data/clean/2026-12-1x (diff -r)
  [GAGAL] suhu maksimum di dashboard = CSV
Hasil: 30 lulus, 3 gagal
Hasil: 33 lulus, 0 gagal
```
Satu angka yang salah langsung terdeteksi di tiga tempat: CSV tidak cocok dengan JSON, salinan web berbeda, dan dashboard menampilkan angka lain.

**1.4 Uji untuk data contoh dan mode fallback:**

| Uji | Perintah | Hasil yang diharapkan |
|---|---|---|
| Data contoh access log | `RUN_DATE=2026-12-08 ./tests/test_data.sh \| grep -A6 '^3\.'` | Bagian 3 semua `[LULUS]` (15 request, 4 IP). Jika folder `2026-12-08` sudah diarsipkan, bagian ini `[GAGAL] file ada`. Itu wajar |
| Fallback | `API_HOST=offline.invalid ./scripts/run_pipeline.sh 2>/dev/null \| tail -1` lalu `./tests/test_data.sh \| grep -E 'source=\|Hasil'` | `STATUS=DEGRADED …`, `[LULUS] JSON sumber ditemukan (source=fallback)`, `Hasil: 33 lulus, 0 gagal` |
| Tanggal tanpa data | `RUN_DATE=2026-11-20 ./tests/test_data.sh; echo "exit=$?"` | Beberapa `[GAGAL] file ada`, `exit=1`, tanpa pesan error lain |

Setelah uji fallback, jalankan `./scripts/run_pipeline.sh 2>/dev/null | tail -1` agar data hari ini kembali dari API.

**Penjelasan cara menghitung ulang:**

| Angka di CSV | Dihitung ulang dengan |
|---|---|
| `temp_min_c`, `temp_max_c`, `wind_max_kmh` | `jq '[… \| select(. != null)] \| min'` / `max` langsung dari JSON mentah |
| `temp_avg_c`, `humidity_avg_pct`, `precipitation_total_mm` | `jq 'add / length'` / `add`. Rata-rata dicocokkan dengan toleransi ±0,05 karena pembulatan 1 desimal |
| `total_requests` | `grep -E` baris yang punya `"METHOD path PROTOKOL" status`, lalu dihitung |
| `unique_ips` | `cut -d' ' -f1 \| sort -u` |
| Setiap `status,<kode>` | `grep -oE '" [0-9]{3} ' \| sort \| uniq -c` |
| Dataset web | `diff -r data/clean/<tanggal> <web>/datasets/<tanggal>` |

**Contoh jawaban Q&A — "Bagaimana kalian tahu statistiknya benar?"** Kami punya `tests/test_data.sh`. Script itu menghitung ulang setiap angka dengan tool yang berbeda dari script transform: `jq` membaca JSON mentah langsung, dan `grep` membaca access log mentah. Hasilnya dicocokkan dengan CSV, salinan CSV di web, dan angka di dashboard. Jika satu angka saja salah, uji menunjukkan `[GAGAL]` di bagian yang tepat.

---

## Langkah 2 — Struktur folder data (📸 S20)

```bash
find data -maxdepth 2 | sort
ls -l data/archive/
A="$(ls data/archive/*.tar.gz | head -1)"; echo "$A"; tar -tzf "$A"
```
**Diharapkan** (tanggal berbeda):
```
data
data/archive
data/archive/2026-12-01.tar.gz
data/archive/2026-12-05.tar.gz
data/clean
data/clean/2026-12-08
data/clean/2026-12-09
data/clean/2026-12-11
data/raw
data/raw/2026-12-08
…
raw/2026-12-01/
raw/2026-12-01/…
clean/2026-12-01/
…
```
Jika `data/archive/` kosong, buat arsip uji dulu: `./scripts/archive_old_data.sh --days 1`, lalu ulangi perintah di atas.

> 📸 **S20 — Screenshot wajib (R08, R25).** Isi layar: perintah dan output Langkah 2 (folder `raw/` dan `clean/` per tanggal, `archive/` berisi `.tar.gz`, dan isi satu arsip). Nama file: `S20_kia_struktur_folder.png`.

---

## Langkah 3 — Dashboard saat DEGRADED dan FAIL (📸 S21)

**Tujuan:** membuktikan panel kesehatan dashboard jujur saat pipeline bermasalah (R29).

**3.1 Cara membuka dashboard VM-mu dari Windows.** Pilih satu:

| Cara | Cek / siapkan | Alamat |
|---|---|---|
| Host-Only | `ip -4 addr show \| grep -E 'inet 192\.168'` menampilkan alamat | `http://<alamat itu>/preview/` |
| NAT port forwarding | Di **PowerShell Windows** (VM menyala): `& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" controlvm "<nama VM>" natpf1 "http,tcp,127.0.0.1,8080,,80"` | `http://localhost:8080/preview/` |

Jika aturan `http` sudah ada, VBoxManage menolak dengan pesan *already exists*. Itu artinya port forwarding sudah siap.

**3.2 Mode DEGRADED (API tidak bisa dihubungi):**
```bash
API_HOST=offline.invalid ./scripts/run_pipeline.sh 2>/dev/null | tail -1
sudo rm -rf /var/www/html/preview && sudo cp -r tmp/www /var/www/html/preview && sudo chmod -R a+rX /var/www/html/preview
```
Buka alamat dari 3.1, tekan `Ctrl+F5`. **Diharapkan:** badge header kuning `Pipeline DEGRADED`; di panel kesehatan, `Sumber data` = `fallback` (teks kuning tebal), `Tahap gagal` = `-`.

**3.3 Mode FAIL (tahap data gagal):**
```bash
WF_APACHE_LOG=/tidak/ada.log ./scripts/run_pipeline.sh 2>/dev/null | tail -1
sudo rm -rf /var/www/html/preview && sudo cp -r tmp/www /var/www/html/preview && sudo chmod -R a+rX /var/www/html/preview
```
Muat ulang. **Diharapkan:** badge merah `Pipeline FAIL`; `Tahap gagal` = `fetch_access_log`.

> 📸 **S21 — Screenshot wajib (R29).** 2 gambar: panel kesehatan saat DEGRADED (3.2) dan saat FAIL (3.3). Pastikan badge di header dan isi panel kesehatan terlihat. Nama file: `S21_kia_dashboard_degraded.png` dan `S21_kia_dashboard_fail.png`.

**3.4 Kembalikan ke kondisi normal:**
```bash
./scripts/run_pipeline.sh 2>/dev/null | tail -1      # STATUS=OK DATA_SOURCE=api …
./tests/test_data.sh | tail -1                       # Hasil: 33 lulus, 0 gagal
sudo rm -rf /var/www/html/preview
```

**Contoh jawaban Q&A — "Apa bedanya DEGRADED dan FAIL?"** `DEGRADED` artinya pipeline tetap menghasilkan dashboard, tetapi data cuaca diambil dari file cadangan karena API tidak bisa dihubungi. Exit code-nya 0. `FAIL` artinya ada tahap data yang gagal, misalnya access log tidak bisa dibaca. Exit code-nya 1, dan dashboard menampilkan nama tahap yang gagal. Dalam kedua kondisi, dashboard tetap di-render, supaya statusnya selalu terlihat.

---

## Langkah 4 — Commit, push, dan PR

```bash
git status            # 1 file baru: tests/test_data.sh
git add tests/test_data.sh
git commit -m "test(data): uji kebenaran CSV, statistik, dataset web, dan dashboard"
git push -u origin feature/de-test-data
```
Buat PR: base **`dev`**, judul `test(data): tests/test_data.sh`, reviewer **Favian**. Tempel output Langkah 1.2 dan 1.3 di deskripsi.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `[GAGAL] file ada` di bagian 1–3 | Belum ada run untuk tanggal itu | `./scripts/run_pipeline.sh`, atau pakai `RUN_DATE` yang benar |
| `[GAGAL] datasets/… identik …` | Render terakhir lebih lama dari CSV | Jalankan ulang `./scripts/run_pipeline.sh` |
| `[GAGAL] total_requests = baris valid` | Access log mentah berubah setelah transform | Jalankan ulang pipeline, lalu uji lagi |
| `jq: command not found` | Paket belum terpasang | `sudo apt install jq` |
| 403 Forbidden di `/preview/` | `chmod -R a+rX` terlewat | Jalankan `sudo chmod -R a+rX /var/www/html/preview` |
| Halaman dashboard lama | Cache browser | `Ctrl+F5` |

## Checklist akhir H5

- [ ] `test_data.sh`: 33 lulus; uji perusakan → 3 gagal; fallback → tetap 33 lulus.
- [ ] 📸 S20 dan S21 (2 gambar) tersimpan di Drive.
- [ ] Data kembali normal (`STATUS=OK`, 33 lulus); folder `preview` dihapus.
- [ ] PR `feature/de-test-data` dibuat, reviewer Favian.
- [ ] Laporan harian dikirim ke grup.

**Persiapan H6:** tulis bagian laporan Data Engineer: alur data (API → JSON → CSV → dashboard), Linux pipeline yang dipakai (`jq`, `sed`, `awk`, `grep`, `sort`, `uniq`), dan bukti S01–S05, S13, S20, S21.
