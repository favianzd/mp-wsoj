# ARCHITECTURE & INTEGRATION CONTRACT — WeatherFlow

Versi 2 · Diperbarui: 12 Desember 2026 · Status: **Disetujui** (v1: 2 Des 2026; perubahan v2 dari `Alur Kerja Mini Project.pdf`: 4 Des 2026; K21–K27: 7–11 Des 2026)

Dokumen ini adalah **kontrak kerja antar anggota**. Kalau semua script mengikuti kontrak ini, kode tiga orang yang ditulis terpisah bisa langsung disatukan. Perubahan kontrak **wajib** dibicarakan dulu, lalu dokumen ini diperbarui di PR tersendiri.

Ketentuan dosen: `REQUIREMENT_CHECKLIST.md`. Latar belakang keputusan awal: `docs/architecture/ANALISIS_TAHAP_0.md`.

---

## 0. Tim dan kepemilikan

| Anggota | Role | Kode |
|---|---|---|
| Favian | DevOps Engineer + pemegang VM integrasi | DO |
| Kia | Data Engineer | DE |
| Marvin | System Administrator | SA |

Pemilik dashboard: **Opsi A**. Favian membuat template HTML + CSS, Kia membuat `render_dashboard.sh`.

---

## 1. Log keputusan teknis

| # | Keputusan | Status | Alasan singkat |
|---|---|---|---|
| K1 | API: Open-Meteo `/v1/forecast`, Surabaya, 4 variabel hourly | Disetujui 2 Des | Tanpa API key, data numerik, kuota jauh di atas kebutuhan. "Cuaca" juga disebut dosen sebagai contoh |
| K2 | Nama proyek "WeatherFlow" | Disetujui 12 Des | Sudah dipakai di semua path (`/opt/weatherflow`), config, dan dashboard; audit akhir A16 |
| K3 | Instalasi di `/opt/weatherflow`, user sistem `weatherflow` | Disetujui 2 Des | FHS + least privilege. PDF mewajibkan "user khusus pipeline" |
| K4 | Folder tanggal `YYYY-MM-DD` | Disetujui 2 Des | Sama dengan format di PDF |
| K5 † | Branching `main` ← **`dev`** ← `feature/*` | Disetujui 4 Des (berubah 3 Des) | PDF menyebut nama `dev` (sebelumnya `develop`) |
| K6 † | Hook `post-merge` di `main` → salin aset web **+ jalankan ulang pipeline** | Disetujui 4 Des (berubah 3 Des) | PDF: pembaruan script di `main` → pipeline dijalankan ulang |
| K7 | Dashboard HTML+CSS statis, digenerate Bash, tanpa JavaScript | Disetujui 2 Des | Ditegaskan PDF ("HTML yang di-generate oleh Bash script") |
| K8 | Pemilik dashboard: Opsi A | Disetujui 2 Des | Beban seimbang |
| K9 | Pipeline tiap jam (`0 * * * *`) | Disetujui 2 Des | — |
| K10 | Repo GitHub publik | Disetujui 2 Des | Tanpa secret; `git pull` tanpa kredensial |
| K11 † | Backup tiap 6 jam (`30 */6 * * *`) dengan **`rsync` via SSH key** ke user `wfbackup` | Disetujui 4 Des (berubah 3 Des) | PDF mewajibkan rsync + SSH key-based ke direktori/user/VM lain. Jadwal 6 jam tetap (alasan K11 lama masih berlaku). Retensi "14 arsip" dihapus karena rsync bersifat inkremental |
| K12 | Semua script memakai `LC_ALL=C` | Disetujui 2 Des | `date +%b` → `Dec` sesuai log Apache; desimal titik |
| K13 | Satu `RUN_DATE` per run | Disetujui 2 Des | Run lintas tengah malam tidak terpecah |
| K14 † | Folder hasil bersih bernama **`data/clean/`** (bukan `processed`) | Disetujui 4 Des (baru 3 Des) | Nama persis dari PDF |
| K15 † | Arsip data lama: folder raw + clean > **3 hari** → `data/archive/YYYY-MM-DD.tar.gz` | Disetujui 4 Des (baru 3 Des) | PDF: "mengarsipkan data lama (tar/gzip)". 3 hari (bukan 7) supaya arsip sudah ada sebelum demo 14 Des |
| K16 † | CSV bersih disalin ke `/var/www/html/datasets/` untuk diunduh | Disetujui 4 Des (baru 3 Des) | PDF: tautan unduh dataset. Folder `data/` tetap privat (R12) |
| K17 † | Tag versi semver di `main` (`v0.1.0` … `v1.0.0`) | Disetujui 4 Des (baru 3 Des) | PDF: tagging versi |
| K18 † | Resource dicatat dari `top` (iterasi kedua `top -b -n 2 -d 1`, revisi 7 Des) + `ps` | Disetujui 4 Des (baru 3 Des) | PDF menyebut `ps`/`top` secara eksplisit |
| K19 † | Script mode **`700`** (sebelumnya `750`) | Disetujui 4 Des (baru 3 Des) | PDF: **hanya** user pipeline yang boleh mengeksekusi |
| K20 † | Tujuan backup: **user lain di VM yang sama**; VM lain opsional | Disetujui 4 Des (baru 3 Des) | Memenuhi PDF ("direktori/user lain (atau VM lain)") tanpa membuat demo bergantung pada VM kedua |
| K21 | Dashboard diakses lewat **Host-Only `http://192.168.26.10`** (bukan NAT port forwarding) | Disetujui 7 Des | Adapter Host-Only sudah ada dan terbukti HTTP 200 dari Windows; tidak bergantung pada jaringan luar |
| K22 | Virtual host khusus `config/apache/weatherflow.conf` (DocumentRoot `/var/www/html`, `Options -Indexes`). 4 situs praktikum lama dinonaktifkan dengan `a2dissite` (file tetap ada, bisa diaktifkan lagi) | Disetujui 7 Des | Situs default sebelumnya menunjuk `/var/www/webhtml`, sehingga dashboard tidak akan tampil. Favian mengonfirmasi situs lama tidak dipakai lagi |
| K23 | `archive_old_data.sh` pindah dari Kia ke **Marvin** | Disetujui 7 Des | Rencana kerja H2–H8: beban Kia 8 script dalam ±8 jam. Arsip adalah perawatan penyimpanan, dekat dengan backup |
| K24 | `API_HOST`/`API_BASE_URL` bisa di-override lewat environment; `fetch_weather.sh` mencetak path JSON ke stdout dan **tidak** memakai fallback (fallback diputuskan `run_pipeline.sh`); badge dashboard diwarnai lewat atribut `data-status` | Disetujui 7 Des | Uji/demo offline tanpa mencabut jaringan (`API_HOST=offline.invalid`); satu tanggung jawab per script; render cukup mengganti teks |
| K25 | Rincian H3: `fetch_access_log.sh` juga membaca `access.log.1`; `transform_weather.sh` menerima path JSON (argumen) dan `DATA_SOURCE` (env), kolom `date` ringkasan = tanggal data; script yang di-source (`lib/`) bermode `600`; clone deploy memakai `core.fileMode false`; `post-merge` hanya deploy jika branch `main` **dan** user `weatherflow`; `run_pipeline.sh` mengunci dengan `flock -w "${WF_LOCK_WAIT:-0}"` | Disetujui 8 Des | Rotasi log tengah hari; fallback memakai file lain; `git pull` tidak terhalang mode `700`; anggota lain tidak ikut men-deploy; deploy menunggu run cron |
| K26 | Rincian H4: `run_pipeline.sh` menulis `last_run.status` **sebelum** render dan **selalu** me-render (juga saat FAIL; render gagal → `FAIL`/`render_dashboard`); fallback hanya untuk cuaca (dipakai jika `check_network` atau `fetch_weather` gagal; file fallback tidak ada → `FAIL`/`fetch_weather`); `DEGRADED` = exit 0; arsip gagal = WARN; lock gagal → exit 1 tanpa menulis status. `render_dashboard.sh` membaca file status dengan `awk` (tidak di-`source`); status yang belum ada → `BELUM`, nilai kosong → `-`; placeholder dicek sebelum blok disisipkan; `style.css` hanya disalin jika belum ada. `backup.sh`: sumber tanpa `/` di akhir → tujuan berisi `clean/` dan `archive/`; `ConnectTimeout=10`; `backup.status` ditulis juga saat gagal (exit 6). `restore.sh [folder]`: default `$WF_HOME/tmp/restore-<RUN_ID>`, menolak folder data asli. `weatherflow.cron` memuat `SHELL`, `PATH`, `MAILTO=""`; dipasang dengan `crontab -u weatherflow <file>`. Rilis `dev` → `main` selalu dengan **merge commit** | Disetujui 10 Des | Dashboard selalu menunjukkan hasil run terakhir, termasuk tahap yang gagal (R29); isi file status tidak pernah dieksekusi; folder backup tidak tercampur; restore tidak menimpa data live; cron punya environment yang jelas; tag bisa dipasang di merge commit yang sudah di-review |
| K27 | Rincian H5: kebenaran data diuji `tests/test_data.sh` (33 pemeriksaan; setiap angka dihitung ulang dengan `jq` dari JSON mentah dan `grep` dari access log mentah, lalu dicocokkan dengan dataset web dan dashboard). Deploy dipicu **manual** dengan `git pull origin main` sebagai `weatherflow` (tidak dijadwalkan cron). Tag `v1.0.0` dipasang setelah audit akhir dan redesign | Disetujui 11 Des | Uji tidak memakai ulang kode transform, jadi bug transform terlihat; deploy saat demo terkendali dan bisa diperlihatkan langkah demi langkah; `v1.0.0` = versi demo |

`†` = baru/berubah karena `Alur Kerja Mini Project.pdf`.

---

## 2. Diagram komponen

```
┌──────────────────────────────── VM INTEGRASI (laptop Favian, Debian 13) ─────────────────────────────────┐
│                                                                                                          │
│  crontab user "weatherflow"                                                                              │
│   ├─ 0 * * * *     run_pipeline.sh ──────────────────────────────────────────────┐                       │
│   └─ 30 */6 * * *  backup.sh ── rsync via SSH key ──► wfbackup@localhost:~/weatherflow-backup/          │
│                                                                                  ▼                       │
│  /opt/weatherflow  (git clone, milik weatherflow)                      ┌────────────────────────┐        │
│   run_pipeline.sh [Kia]  (flock)                                       │ logs/pipeline.log      │        │
│     1 check_network.sh  ping → DNS → nc :443 → curl ──► api.open-meteo │ logs/resource.log      │        │
│     2 fetch_weather.sh  curl ──► data/raw/DATE/weather_HHMMSS.json     │   (top + ps)           │        │
│         gagal → sample/weather_fallback.json                           │ logs/last_run.status   │        │
│     3 fetch_access_log.sh ◄── /var/log/apache2/access.log              │ logs/backup.status     │        │
│     4 transform_weather.sh    jq|sed|awk      ──► data/clean/DATE/     └──────────▲─────────────┘        │
│     5 transform_access_log.sh grep|awk|sort|uniq ──► data/clean/DATE/     lib/common.sh [Marvin]         │
│     6 render_dashboard.sh + web/template.html [Favian]                                                   │
│         ├─► /var/www/html/index.html                                                                     │
│         └─► /var/www/html/datasets/DATE/*.csv  (tautan unduh)                                            │
│     7 archive_old_data.sh  DATE > 3 hari ──► data/archive/DATE.tar.gz                                    │
│                                                                                                          │
│  Apache2 [Marvin] ──► http://192.168.26.10 (Host-Only) ── kunjungan ──► access.log (run berikutnya)      │
│                                                                                                          │
│  sudo -u weatherflow git pull origin main                                                                │
│     └─► hooks/post-merge [Favian] (hanya main) ─► deploy.sh ─► salin style.css ─► run_pipeline.sh        │
└──────▲───────────────────────────────────────────────────────────────────────────────────────────────────┘
       │
 GitHub (publik): feature/* ──PR──► dev ──PR──► main ──tag vX.Y.Z      (hooks/pre-commit di semua VM)
```

---

## 3. Struktur repository

```
mp-wsoj/
├── README.md
├── .gitignore                 ← data/, logs/, backups/, dokumen dosen, CLAUDE.md
├── .gitattributes             ← paksa LF
├── config/
│   ├── weatherflow.conf       ← variabel bersama (§4)                         [Marvin]
│   ├── apache/weatherflow.conf ← virtual host Apache (§9)                      [Marvin]
│   └── weatherflow.cron       ← isi crontab                                    [Marvin]
├── scripts/
│   ├── lib/common.sh          ← log, resource (top/ps), error handling         [Marvin]
│   ├── run_pipeline.sh                                                         [Kia]
│   ├── check_network.sh                                                        [Kia]
│   ├── fetch_weather.sh                                                        [Kia]
│   ├── fetch_access_log.sh                                                     [Kia]
│   ├── transform_weather.sh                                                    [Kia]
│   ├── transform_access_log.sh                                                 [Kia]
│   ├── render_dashboard.sh                                                     [Kia]
│   ├── archive_old_data.sh                                                     [Marvin] (K23)
│   ├── backup.sh                                                               [Marvin]
│   ├── restore.sh                                                              [Marvin]
│   ├── deploy.sh                                                               [Favian]
│   └── admin/setup_system.sh  ← user, grup, folder, permission, SSH backup     [Marvin]
├── hooks/
│   ├── pre-commit                                                              [Favian]
│   └── post-merge                                                              [Favian]
├── web/
│   ├── template.html                                                           [Favian]
│   └── style.css                                                               [Favian]
├── sample/
│   ├── weather_fallback.json                                                   [Kia]
│   └── access_sample.log                                                       [Kia]
├── tests/
│   ├── test_common.sh         ← uji otomatis common.sh                         [Marvin]
│   ├── test_data.sh           ← uji kebenaran CSV, statistik, dataset, dashboard [Kia]
│   └── preview_template.sh    ← preview template + contoh fragmen blok (§6.10)  [Favian]
└── docs/
```

**Aturan kepemilikan file:** satu file hanya diubah oleh pemiliknya. Anggota lain mengusulkan perubahan lewat PR/komentar.

---

## 4. Konfigurasi bersama — `config/weatherflow.conf`

**Tidak boleh ada path yang di-hardcode di dalam script.**

```bash
# Path (bisa di-override lewat environment untuk VM pengembangan)
WF_HOME="${WF_HOME:-/opt/weatherflow}"
WF_DATA_DIR="${WF_DATA_DIR:-$WF_HOME/data}"        # berisi raw/, clean/, archive/
WF_LOG_DIR="${WF_LOG_DIR:-$WF_HOME/logs}"
WF_SAMPLE_DIR="$WF_HOME/sample"
WF_WEB_ROOT="${WF_WEB_ROOT:-/var/www/html}"
WF_APACHE_LOG="${WF_APACHE_LOG:-/var/log/apache2/access.log}"

# API
API_HOST="${API_HOST:-api.open-meteo.com}"                 # bisa di-override untuk uji offline (K24)
API_BASE_URL="${API_BASE_URL:-https://$API_HOST/v1/forecast}"
API_LATITUDE="-7.25"
API_LONGITUDE="112.75"
API_TIMEZONE="Asia/Jakarta"
API_HOURLY_VARS="temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m"
LOCATION_NAME="Surabaya"
CURL_TIMEOUT_SEC=15

# Arsip data lama
ARCHIVE_AFTER_DAYS=3

# Backup (rsync via SSH key)
BACKUP_SSH_USER="${BACKUP_SSH_USER:-wfbackup}"
BACKUP_SSH_HOST="${BACKUP_SSH_HOST:-localhost}"
BACKUP_SSH_KEY="${BACKUP_SSH_KEY:-$HOME/.ssh/wf_backup_ed25519}"
BACKUP_DEST_DIR="${BACKUP_DEST_DIR:-weatherflow-backup}"   # relatif terhadap home wfbackup
```

Di VM pengembangan: `export WF_HOME=~/weatherflow WF_WEB_ROOT=~/weatherflow/tmp/www`. Script bisa diuji tanpa user `weatherflow` dan tanpa sudo.

---

## 5. Standar script (semua anggota)

```bash
#!/usr/bin/env bash
# <nama>.sh — <satu kalimat tanggung jawab>
# Input : ...
# Output: ...
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"
RUN_DATE="${RUN_DATE:-$(date +%F)}"       # di-set oleh run_pipeline.sh
RUN_ID="${RUN_ID:-$(date +%Y%m%dT%H%M%S)}"
```

- Line ending **LF**; bit executable tersimpan di Git (mode `100755`).
- Setiap script **bisa dijalankan sendiri** maupun dipanggil orkestrator.
- Variabel selalu dikutip (`"$var"`). Log hanya lewat `log_info` / `log_warn` / `log_error`.
- Output ditulis ke file sementara lalu di-`mv` (**penulisan atomik**).

### 5.1 Kode exit

| Kode | Arti |
|---|---|
| 0 | Sukses |
| 1 | Error umum |
| 2 | Konfigurasi/argumen salah, atau dependency tidak ada |
| 3 | Masalah jaringan |
| 4 | Data API tidak valid / HTTP bukan 200 |
| 5 | Masalah file atau permission |
| 6 | Backup/SSH gagal |

### 5.2 Fungsi `lib/common.sh` (Marvin)

| Fungsi | Kegunaan |
|---|---|
| `log_info "pesan"`, `log_warn`, `log_error` | Tulis ke `pipeline.log` + stderr (§6.1) |
| `resource_snapshot <phase>` | Satu baris ke `resource.log` dari `top` + `ps` (§6.2) |
| `require_cmd jq curl nc ...` | Exit 2 jika ada perintah yang tidak terpasang |
| `ensure_dir <path>` | `mkdir -p` + cek bisa ditulis; exit 5 jika gagal |
| `die <kode> <pesan>` | `log_error` lalu `exit <kode>` |
| `wf_tmpfile <var> <tujuan>` + `wf_commit <tmp> <tujuan> [mode]` | Penulisan atomik: file sementara di folder yang sama, `chmod` (default `640`, web `644`), lalu `mv`. File sementara dibersihkan oleh trap EXIT |
| `$E_OK` … `$E_BACKUP` | Konstanta kode exit §5.1 |

`common.sh` juga memasang `umask 027` (file `640`, folder `750`) dan trap ERR yang mencatat perintah gagal ke log. Uji otomatis: `tests/test_common.sh` (19 pemeriksaan).

---

## 6. Kontrak file

### 6.1 `logs/pipeline.log`

```
2026-12-02T10:00:01+07:00 [INFO] [run=20261202T100000] [fetch_weather] HTTP 200, 1510 bytes
2026-12-02T10:00:02+07:00 [WARN] [run=20261202T100000] [check_network] ping gateway gagal, lanjut cek DNS
```
Format: `<ISO8601 dengan offset> [LEVEL] [run=<RUN_ID>] [<tahap>] <pesan>`

### 6.2 `logs/resource.log` (CSV) — sumber `top` dan `ps`

```
timestamp,run_id,phase,load_1m,cpu_idle_pct,mem_used_mib,mem_total_mib,proc_cpu_pct,proc_mem_pct,proc_rss_kb,proc_elapsed
2026-12-02T10:00:00+07:00,20261202T100000,start,0.12,97.5,412.3,1987.0,0.0,0.1,3520,00:00
2026-12-02T10:00:04+07:00,20261202T100000,end,0.15,96.8,418.9,1987.0,12.5,0.2,4100,00:04
```

| Kolom | Diambil dari |
|---|---|
| `load_1m`, `cpu_idle_pct`, `mem_used_mib`, `mem_total_mib` | **Iterasi kedua** `top -b -n 2 -d 1` (baris `load average`, `%Cpu(s)`, `MiB Mem`). Nilai diambil berdasarkan label, bukan posisi kolom |
| `proc_cpu_pct`, `proc_mem_pct`, `proc_rss_kb`, `proc_elapsed` | `ps -o %cpu=,%mem=,rss=,etime= -p <PID run_pipeline>` |

Format header `top` sudah dicek di Debian 13 (7 Des, VM Marvin). Iterasi pertama `top` memberi `%Cpu(s)` yang tidak stabil, karena itu dipakai iterasi kedua. Baris memori berurutan `total, free, used, buff/cache`.

### 6.3 `logs/last_run.status` dan `logs/backup.status` (format `KEY=value`)

```
# last_run.status — ditulis run_pipeline.sh
RUN_ID=20261202T100000
STATUS=OK            # OK | DEGRADED (pakai fallback) | FAIL
DATA_SOURCE=api      # api | fallback
STARTED_AT=2026-12-02T10:00:00+07:00
FINISHED_AT=2026-12-02T10:00:04+07:00
DURATION_SEC=4
FAILED_STEP=         # kosong jika tidak gagal

# backup.status — ditulis backup.sh
BACKUP_STATUS=OK     # OK | FAIL
BACKUP_AT=2026-12-02T12:30:02+07:00
BACKUP_TARGET=wfbackup@localhost:weatherflow-backup
```

### 6.4 Data mentah — `data/raw/YYYY-MM-DD/`

| File | Isi | Ditimpa? |
|---|---|---|
| `weather_HHMMSS.json` | Respons API apa adanya | Tidak; satu per run |
| `access.log` | Semua baris access log bertanggal `RUN_DATE` | Ya; diambil ulang setiap run |

Filter tanggal: `grep "\[$(date -d "$RUN_DATE" +%d/%b/%Y):" "$WF_APACHE_LOG"` (butuh `LC_ALL=C`).

### 6.5 `data/clean/YYYY-MM-DD/weather_hourly.csv`

```
time,temperature_c,humidity_pct,precipitation_mm,wind_speed_kmh
2026-12-07T00:00,27.8,90,0.10,2.8
```
- Header persis, lalu 24 baris; desimal titik; `null` → field kosong; tanpa tanda kutip; LF; UTF-8.
- Angka ditulis **sesuai presisi dari API**, tanpa dibulatkan (suhu & angin 1 desimal, kelembapan bilangan bulat, presipitasi 2 desimal). `jq` 1.7 mempertahankan literal angka (terverifikasi 7 Des). Pembulatan hanya di `weather_summary.csv`.
- Jika fallback: `time` tetap tanggal asli file fallback, dan `source=fallback` di summary.
- Transformasi inti: `jq -r '.hourly | [.time, .temperature_2m, .relative_humidity_2m, .precipitation, .wind_speed_10m] | transpose[] | @csv'`, lalu dirapikan dengan `sed` (hapus kutip) dan `awk` (format angka, `null` → kosong).

### 6.6 `data/clean/YYYY-MM-DD/weather_summary.csv`

```
date,temp_min_c,temp_max_c,temp_avg_c,humidity_avg_pct,precipitation_total_mm,wind_max_kmh,valid_hours,source,fetched_at
2026-12-02,26.4,34.1,29.8,78.5,1.2,15.4,24,api,2026-12-02T10:00:03+07:00
```
Dibulatkan 1 desimal; rata-rata dari field tidak kosong; satu baris data.

### 6.7 `data/clean/YYYY-MM-DD/access_summary.csv`

```
metric,key,value
total_requests,all,180
unique_ips,all,3
status,200,154
status,404,26
top_path,/,120
top_path,/style.css,40
```
- Format Apache **combined**: `$1` IP, `$4` waktu, `$7` path, `$9` status. Baris rusak dilewati dan dicatat sebagai WARN.
- `top_path` maksimal 5, urut terbanyak (`sort | uniq -c | sort -rn | head -5`). Koma di path → `%2C`.

### 6.8 Arsip — `data/archive/YYYY-MM-DD.tar.gz` (Marvin, K23)

1. Pilih tanggal yang folder `raw/DATE` atau `clean/DATE`-nya berumur lebih dari `ARCHIVE_AFTER_DAYS` (dihitung dari **nama folder**, bukan waktu modifikasi file).
2. `tar -czf archive/DATE.tar.gz -C "$WF_DATA_DIR" raw/DATE clean/DATE` (atomik: tulis `.tmp` lalu `mv`).
3. Verifikasi `tar -tzf`. **Hanya jika berhasil** hapus folder asal.
4. Argumen opsional `--days N` untuk demo (misal `--days 0`).

Kegagalan arsip → `WARN`, run tidak ditandai FAIL (bukan tahap inti).

### 6.9 Dataset untuk diunduh (Kia, dalam `render_dashboard.sh`)

`rsync -a --delete --chmod=D755,F644 "$WF_DATA_DIR/clean/" "$WF_WEB_ROOT/datasets/"`

- `--chmod` membuat salinan bisa dibaca Apache, sementara `data/` asli tetap `750`/`640` (R12).
- `--delete` membuat web hanya menampilkan tanggal yang masih ada di `clean/` (yang sudah diarsipkan ikut hilang dari web, tetapi tetap ada di arsip dan backup).

### 6.10 Kontrak template dashboard (Favian ↔ Kia)

**Nilai tunggal** `{{NAMA}}`:

| Placeholder | Sumber |
|---|---|
| `{{LOCATION_NAME}}` | config |
| `{{LAST_UPDATED}}`, `{{RUN_STATUS}}`, `{{DATA_SOURCE}}`, `{{RUN_DURATION}}`, `{{FAILED_STEP}}` | `last_run.status` |
| `{{BACKUP_STATUS}}`, `{{BACKUP_AT}}` | `backup.status` |
| `{{TEMP_MIN}}`, `{{TEMP_MAX}}`, `{{TEMP_AVG}}`, `{{HUMIDITY_AVG}}`, `{{PRECIP_TOTAL}}`, `{{WIND_MAX}}` | `weather_summary.csv` |
| `{{TOTAL_REQUESTS}}`, `{{UNIQUE_IPS}}` | `access_summary.csv` |
| `{{SERVER_UPTIME}}`, `{{SERVER_LOAD}}`, `{{DISK_USAGE}}` | `uptime -p`, `/proc/loadavg`, `df` |

**Blok**: satu baris `<!-- BLOCK:NAMA -->` diganti potongan HTML:

| Blok | Isi | Kelas CSS (di-style Favian) |
|---|---|---|
| `TEMP_CHART` | 24 batang suhu | `.bar`, `.bar-fill` (`style="height:NN%"`), `.bar-label` |
| `HOURLY_TABLE` | `<tr>` per jam | — |
| `STATUS_CODES` | `<tr>` per kode status | — |
| `TOP_PATHS` | `<tr>` per path | — |
| `DATASET_LINKS` | `<li><a href="datasets/DATE/FILE.csv" download>` per tanggal & file, terbaru di atas | `.dataset-list` |

Panel **kesehatan pipeline** (R29) memakai `RUN_STATUS`, `LAST_UPDATED`, `DATA_SOURCE`, `RUN_DURATION`, `FAILED_STEP`, `BACKUP_STATUS`, `BACKUP_AT`. Badge diwarnai oleh CSS dari atribut `data-status="{{RUN_STATUS}}"` / `data-status="{{BACKUP_STATUS}}"` (nilai `OK`, `DEGRADED`, `FAIL`), dan sumber data dari `data-source="{{DATA_SOURCE}}"` (K24). Render cukup mengganti teks.

**Format fragmen blok** (contoh lengkap dan bisa dijalankan: `tests/preview_template.sh`):
- Penanda blok berdiri sendiri di satu baris; seluruh baris diganti.
- `TEMP_CHART`: `<div class="bar"><div class="bar-fill" style="height:NN%" title="HH:00 · T °C"></div><span class="bar-label">HH</span></div>` × 24. Tinggi: suhu minimum → 10%, maksimum → 100%.
- `HOURLY_TABLE`: `<tr><td>HH:00</td><td>suhu</td><td>kelembapan</td><td>presipitasi</td><td>angin</td></tr>` × 24.
- `STATUS_CODES`: `<tr><td>kode</td><td>jumlah</td></tr>`. `TOP_PATHS`: `<tr><td><code>path-ter-escape</code></td><td>jumlah</td></tr>`.
- `DATASET_LINKS`: satu `<li>` per tanggal: `<span class="dataset-date">DATE</span>` diikuti `<a href="datasets/DATE/FILE.csv" download>FILE.csv</a>` per file.

**Wajib — keamanan:** nilai dari access log (path) di-*escape* HTML (`&` `<` `>` `"`) sebelum dimasukkan ke halaman (mencegah XSS).

Output `$WF_WEB_ROOT/index.html` ditulis atomik.

---

## 7. Hak akses, SSH, dan backup (Marvin)

### 7.1 Tabel hak akses

| Objek | Pemilik | Mode | Alasan |
|---|---|---|---|
| `/opt/weatherflow/scripts/**/*.sh`, `hooks/*` | `weatherflow:weatherflow` | **`700`** | PDF: hanya user pipeline yang boleh mengeksekusi |
| `/opt/weatherflow/scripts/lib/*.sh` (di-source, tidak dieksekusi) | `weatherflow:weatherflow` | `600` | Hanya pemilik yang boleh membaca (K25) |
| `/opt/weatherflow/data/**` | `weatherflow:weatherflow` | dir `750`, file `640` | PDF: hanya user pipeline yang boleh menulis |
| `/opt/weatherflow/logs/**` | `weatherflow:weatherflow` | dir `750`, file `640` | Log bisa berisi IP pengunjung |
| `/var/www/html/` (+ `datasets/`) | `weatherflow:www-data` | dir `755`, file `644` | Apache (`www-data`) hanya perlu membaca |
| `/var/log/apache2/access.log` | `root:adm` (default) | `640` | `weatherflow` masuk grup `adm` untuk membaca tanpa sudo |
| `/home/weatherflow/.ssh/` | `weatherflow` | dir `700`, private key `600` | SSH menolak kunci yang permission-nya terlalu longgar |
| `/home/wfbackup/` | `wfbackup:wfbackup` | `700` | Backup tidak bisa dibaca user lain |

Anggota tim menjalankan perintah pipeline dengan `sudo -u weatherflow <perintah>`.

> Catatan Git: Git hanya menyimpan bit executable (`100755`/`100644`), bukan `700`. Setelah clone/pull, `setup_system.sh` menerapkan `700`. Perubahan `755` → `700` tidak dianggap perubahan oleh Git, jadi tidak menimbulkan konflik.

### 7.2 Backup dengan rsync via SSH key

Satu kali setup (di `setup_system.sh`):
1. `apt install openssh-server rsync`; buat user `wfbackup`.
2. Sebagai `weatherflow`: `ssh-keygen -t ed25519 -N "" -f ~/.ssh/wf_backup_ed25519`. Kunci **tanpa passphrase**, karena cron tidak bisa mengetik passphrase.
3. Pasang kunci publik di `/home/wfbackup/.ssh/authorized_keys` dengan pembatasan:
   `from="127.0.0.1,::1",restrict ssh-ed25519 AAAA... weatherflow-backup`
   - `from=`: kunci hanya berlaku dari mesin ini.
   - `restrict`: mematikan terminal interaktif, port forwarding, dan sebagainya. Ini mitigasi karena kuncinya tanpa passphrase.
   - (Opsional, lebih ketat) `command="rrsync ~/weatherflow-backup"` membatasi kunci hanya untuk rsync ke folder itu. Ketersediaan `rrsync` di Debian 13 harus dicek dulu.
4. Daftarkan host key: `ssh-keyscan localhost >> ~/.ssh/known_hosts`. Ini agar cron tidak macet di pertanyaan "Are you sure you want to continue connecting?".

`backup.sh`:
```bash
rsync -az --stats -e "ssh -i $BACKUP_SSH_KEY -o BatchMode=yes -o ConnectTimeout=10" \
  "$WF_DATA_DIR/clean" "$WF_DATA_DIR/archive" \
  "$BACKUP_SSH_USER@$BACKUP_SSH_HOST:$BACKUP_DEST_DIR/"
```
- Sumber **tanpa** `/` di akhir: tujuan berisi folder `clean/` dan `archive/` (K26). Dengan `/` di akhir, isi keduanya tercampur.
- `BatchMode=yes`: jika autentikasi kunci gagal, SSH langsung error, **tidak** menunggu password selamanya.
- **Tanpa `--delete`**: data yang sudah diarsipkan/dihapus di sumber tetap aman di backup.
- Selesai atau gagal → tulis `logs/backup.status` (gagal → `BACKUP_STATUS=FAIL`, exit 6).

`restore.sh [folder_tujuan]`: rsync arah sebaliknya ke folder uji (default `$WF_HOME/tmp/restore-<RUN_ID>`; folder data asli ditolak), lalu bandingkan dengan `diff -r`.

Opsi **VM lain** (pengembangan, bukan wajib): ganti `BACKUP_SSH_HOST` ke IP VM Marvin. Kedua VM perlu satu jaringan (misal *NAT Network* atau *Host-Only* VirtualBox).

---

## 8. Alur Git dan deployment (Favian)

### 8.1 Branch dan tag

| Branch | Fungsi | Aturan |
|---|---|---|
| `main` | Versi stabil, di-deploy ke VM integrasi | Hanya PR dari `dev` |
| `dev` | Integrasi | Hanya PR dari `feature/*` |
| `feature/<role>-<topik>` | Kerja individu (`de-`, `sa-`, `do-`) | Bebas commit |

Tag (annotated, di `main`):

| Tag | Milestone |
|---|---|
| `v0.1.0` | Skeleton repo, kontrak, `pre-commit` |
| `v0.2.0` | Ingestion + network check |
| `v0.3.0` | Cleaning, CSV, statistik, arsip |
| `v0.4.0` | Cron, permission, resource, backup |
| `v0.5.0` | Dashboard + auto-deploy |
| `v1.0.0` | Lolos uji end-to-end, audit akhir, dan redesign; versi yang dipakai saat demo (K27) |

```bash
git tag -a v0.1.0 -m "Skeleton repo dan kontrak arsitektur"
git push origin v0.1.0
```

Format commit: `<jenis>(<area>): <deskripsi>` — `feat`, `fix`, `docs`, `chore`, `test`.

### 8.2 Hook

Aktifkan per clone: `git config core.hooksPath hooks`.

| Hook | Berjalan di | Perilaku |
|---|---|---|
| `pre-commit` *(tambahan kita)* | Semua VM | Tolak syntax error Bash, CRLF, file runtime; peringatan jika belum executable. **Sudah dibuat & diuji** |
| `post-merge` *(wajib PDF)* | VM integrasi | Jika branch aktif `main` → `scripts/deploy.sh`, log ke `logs/deploy.log` |

### 8.3 `deploy.sh`

1. Pastikan berjalan sebagai `weatherflow` dari `$WF_HOME`.
2. Terapkan ulang permission script (`chmod 700`), lihat §7.1.
3. Salin `web/style.css` ke `$WF_WEB_ROOT/` (atomik).
4. **Jalankan `run_pipeline.sh`**. Pipeline mengambil data, mengolah, dan me-render ulang dengan script & template terbaru. Gunakan `flock -w 120` agar menunggu jika cron sedang menjalankan pipeline.
5. Catat commit (`git rev-parse --short HEAD`) dan hasilnya ke `logs/deploy.log`.

Pemicu: `sudo -u weatherflow git -C /opt/weatherflow pull origin main`.

**Disetujui (K27, 11 Des):** `git pull` dijalankan manual, tidak dijadwalkan cron. Saat demo, penarikan kode dan deploy bisa diperlihatkan langkah demi langkah.

---

## 9. Lingkungan integrasi

| Item | Nilai |
|---|---|
| Mesin | Laptop Favian → VM Debian 13 |
| Jaringan | Adapter 1 NAT (internet untuk VM) + Adapter 2 Host-Only `192.168.26.10/24` (akses dari Windows) |
| URL dashboard | **`http://192.168.26.10`** (Host-Only, adapter `enp0s8` VM ↔ `Ethernet 2` Windows `192.168.26.11`) — K21 |
| Virtual host Apache | `config/apache/weatherflow.conf` sebagai satu-satunya situs aktif; situs praktikum lama dinonaktifkan — K22 |
| Zona waktu | `Asia/Jakarta`, NTP aktif |
| Paket | `apache2 curl jq git cron rsync openssh-server netcat-openbsd iputils-ping dnsutils procps` |

---

## 10. Ringkasan kontrak per komponen

| Komponen | Pemilik | Output | Exit | Verifikasi |
|---|---|---|---|---|
| `check_network.sh` | Kia | stdout + log | 0/3 | Online → 0; adapter dicabut → 3 + lapisan yang gagal |
| `fetch_weather.sh` | Kia | `raw/DATE/weather_HHMMSS.json` (path di stdout) | 0/3/4 | `jq -e '.hourly.time\|length==24'` |
| `fetch_access_log.sh` | Kia | `raw/DATE/access.log` | 0/5 | Semua baris bertanggal `RUN_DATE` |
| `transform_weather.sh` | Kia | `clean/DATE/weather_hourly.csv`, `weather_summary.csv` | 0/4 | 25 baris, kolom seragam, angka dicek manual |
| `transform_access_log.sh` | Kia | `clean/DATE/access_summary.csv` | 0/5 | Dibandingkan `wc -l`, `sort \| uniq -c` manual |
| `render_dashboard.sh` | Kia | `index.html`, `datasets/` | 0/5 | Tidak ada `{{`/`BLOCK:` tersisa; tautan CSV bisa diunduh |
| `archive_old_data.sh` | Marvin | `archive/DATE.tar.gz` | 0/5 | `--days 0` → arsip valid, folder asal terhapus |
| `run_pipeline.sh` | Kia | semua + `last_run.status` | 0/1 | Satu run lengkap tercatat |
| `lib/common.sh` | Marvin | fungsi | — | Uji tiap fungsi |
| `setup_system.sh` | Marvin | user, grup, permission, SSH | 0/5 | `ls -l`, `id`, uji `Permission denied` |
| `backup.sh` / `restore.sh` | Marvin | backup di `wfbackup` | 0/6 | Tanpa prompt password; restore + `diff -r` cocok |
| `weatherflow.cron` | Marvin | crontab | — | Entri log dari cron di jam terjadwal |
| `template.html`, `style.css` | Favian | aset web | — | Tampil benar dengan data contoh |
| `pre-commit` | Favian | — | 0/1 | ✔ 8 skenario lulus (Git Bash Windows) |
| `post-merge`, `deploy.sh` | Favian | deploy + run pipeline | 0/5 | Merge ke `main` → `git pull` → run baru di log, tampilan berubah |

---

## 11. Yang masih terbuka

- [x] Perubahan v2 (K5, K6, K11, K14–K20) disetujui 4 Des.
- [x] Favian: `git pull` via cron atau manual (diputuskan manual di K27, 11 Des).
- [x] K2 nama proyek: "WeatherFlow" (disetujui 12 Des).
- [x] Uji API dan format `top` di **VM Debian** (terverifikasi 7 Des, `FASE2_SETUP_VM.md` §H).
