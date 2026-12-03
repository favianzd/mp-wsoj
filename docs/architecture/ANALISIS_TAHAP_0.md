# Analisis Tahap 0 — API, Risiko, dan Rekomendasi Arsitektur

Dibuat: 2 Desember 2026 · Status: **Draft untuk disetujui** (belum ada implementasi)

Dokumen ini berisi **rekomendasi teknis**. Ketentuan dosen ada di `REQUIREMENT_CHECKLIST.md`.

> **Catatan 3 Des 2026:** dokumen ini adalah analisis awal dan disimpan sebagai riwayat keputusan. Beberapa rancangan di sini sudah **diganti** setelah dosen memberi `Alur Kerja Mini Project.pdf`: `processed` → `clean`, `develop` → `dev`, backup `tar` → `rsync` via SSH, hook `post-merge` menjalankan ulang pipeline, dan lainnya. Rancangan yang berlaku ada di `ARCHITECTURE.md`.

---

## 1. Evaluasi Kandidat API: Open-Meteo

### 1.1 Apa yang sudah diuji (2 Des 2026)

Diuji dari laptop host (Windows) — **belum** dari VM Debian. Perlu diulang di VM pada Fase 2.

| Uji | Hasil |
|---|---|
| `GET /v1/forecast` (Surabaya, 4 variabel hourly + 3 variabel daily), 3x berturut-turut | HTTP 200 semua; waktu respons 0,69–1,36 detik; ukuran 1.510 byte |
| Endpoint historis `archive-api.open-meteo.com` | HTTP 200, 1,14 detik |
| Parameter salah (`latitude=999`) | HTTP 400 + JSON `{"error":true,"reason":"Latitude must be in range..."}` |

Contoh potongan respons:
```json
{"latitude":-7.2759223,"longitude":112.785774,"timezone":"Asia/Jakarta",
 "hourly_units":{"temperature_2m":"°C", ...},
 "hourly":{"time":["2026-12-02T00:00", ...],"temperature_2m":[28.3,27.4, ...]}}
```

### 1.2 Ketentuan penggunaan (dari halaman Terms & Pricing Open-Meteo)

- **Tidak perlu API key** untuk API gratis (key hanya untuk paket berbayar).
- Hanya untuk **non-komersial**; contoh yang disebut termasuk *educational content* dan riset di institusi publik → tugas kuliah PENS masuk.
- Batas: **< 10.000 call/hari, 5.000/jam, 600/menit** (per IP). Pipeline per jam = 24 call/hari → jauh di bawah batas.
- Data berlisensi **CC BY 4.0** → **wajib mencantumkan atribusi** (misal footer dashboard: "Weather data by Open-Meteo.com, CC BY 4.0").
- **Tidak ada jaminan uptime** untuk API gratis ("as is", "as available").
- Lebih dari 10 variabel atau lebih dari 2 minggu data dihitung sebagai beberapa call → batasi ≤ 10 variabel.

### 1.3 Penilaian

| Kriteria | Nilai | Alasan |
|---|---|---|
| Kesesuaian dengan pipeline | ✅ Sangat cocok | Data numerik per jam → mudah dijadikan CSV dan dihitung statistiknya |
| Kemudahan integrasi Bash | ✅ | Cukup `curl` + `jq`; tidak ada autentikasi |
| Bahan pembelajaran "Linux Pipeline" | ✅ | Format kolom-array (`time[]`, `temperature_2m[]`) harus "dipasangkan" menjadi baris → contoh nyata transformasi dengan `jq ... \| transpose` |
| Penanganan error | ✅ | Error dikembalikan sebagai HTTP 4xx + JSON yang bisa dicek |
| Keamanan rahasia | ✅ | Tanpa API key → tidak ada secret yang bisa bocor di GitHub |
| Stabilitas | ⚠️ Baik tapi tanpa jaminan | Mitigasi: **data fallback** + cek HTTP sebelum fetch |
| Kepatuhan lisensi | ⚠️ Perlu tindakan | Atribusi CC BY 4.0 harus tampil di dashboard |

**Rekomendasi:** gunakan Open-Meteo, **dengan syarat** (1) atribusi di dashboard, (2) data fallback tersimpan di repo, (3) uji ulang dari VM Debian 13.

### 1.4 Pembanding singkat (belum diuji)

| Alternatif | Kenapa tidak dijadikan pilihan utama |
|---|---|
| OpenWeatherMap | Wajib API key → perlu manajemen secret (risiko key ter-commit ke GitHub). Menambah kerumitan tanpa nilai tambah untuk ketentuan dosen. |
| Data terbuka BMKG | Relevan untuk Indonesia, tetapi format dan dokumentasinya perlu dievaluasi tersendiri. Bisa dipertimbangkan jika tim ingin data lokal resmi. |

Keputusan akhir API tetap milik tim.

### 1.5 Usulan parameter awal (masih bisa diubah)

- Lokasi: Surabaya (`latitude=-7.25&longitude=112.75`) — dekat kampus, mudah dijelaskan.
- `hourly=temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m`
- `timezone=Asia/Jakarta&forecast_days=1`
- Total 4 variabel → 1 call per run.

---

## 2. Rekomendasi Arsitektur

### 2.1 Prinsip

1. **Satu VM integrasi** menjalankan semuanya: Apache, pipeline, cron, backup, deploy.
2. **Tanpa backend dan tanpa database.** Dashboard adalah file HTML statis yang digenerate ulang oleh Bash setiap pipeline jalan.
3. **Satu orkestrator** (`run_pipeline.sh`) memanggil script-script kecil. Setiap script = satu tanggung jawab, bisa diuji sendiri.
4. **Kontrak antar komponen ditulis dulu** (nama file, kolom CSV, path) sebelum coding, agar kerja paralel tiga orang bisa disatukan.

### 2.2 Diagram alur

```
                    ┌──────────────────────── cron (tiap jam) ────────────────────────┐
                    │                                                                 │
                    ▼                                                                 │
             run_pipeline.sh  ── flock (cegah run ganda) ── log start + resource ─────┤
                    │                                                                 │
   [1] check_network.sh ── gateway → DNS → HTTP API                                   │
           │ OK                         │ GAGAL                                        │
           ▼                            ▼                                             │
   [2] fetch_weather.sh          pakai sample/weather_fallback.json                   │
       curl → raw JSON           (ditandai "FALLBACK" di log & dashboard)             │
           │                                                                          │
   [3] fetch_access_log.sh ── /var/log/apache2/access.log (baris hari ini)            │
           │                                                                          │
           ▼                                                                          │
   data/raw/YYYY-MM-DD/   weather_HHMMSS.json, access.log                             │
           │                                                                          │
   [4] transform_weather.sh     jq | sed | awk  → weather.csv, weather_summary.csv    │
   [5] transform_access_log.sh  awk | sort | uniq → access_summary.csv                │
           │                                                                          │
           ▼                                                                          │
   data/processed/YYYY-MM-DD/                                                         │
           │                                                                          │
   [6] render_dashboard.sh ── CSV + template → /var/www/html/index.html ──► Apache ──► Browser
           │                                                                          
   [7] log selesai (status, durasi) + resource snapshot → logs/                       

   cron (harian, 23:55) → backup.sh → tar.gz data/ → /var/backups/weatherflow/ (mode 700)

   GitHub: feature/* → PR → develop → PR → main
                                           │
   VM integrasi: git pull origin main ─────┘
           └─► hook post-merge ─► deploy.sh ─► salin web/style.css + template ─► render ulang dashboard
```

Catatan penting: **akses log Apache dibaca oleh pipeline, lalu ringkasannya ditampilkan di portal yang dilayani Apache yang sama.** Setiap pengunjung dashboard menambah baris log yang akan muncul pada run berikutnya — siklus ini menarik untuk didemokan.

### 2.3 Struktur direktori di VM (usulan)

```
/opt/weatherflow/                  ← hasil git clone (pemilik: user pipeline)
├── config/weatherflow.conf        ← semua path & parameter API di satu tempat
├── scripts/
│   ├── run_pipeline.sh            ← orkestrator (dipanggil cron)
│   ├── check_network.sh
│   ├── fetch_weather.sh
│   ├── fetch_access_log.sh
│   ├── transform_weather.sh
│   ├── transform_access_log.sh
│   ├── render_dashboard.sh
│   ├── backup.sh / restore.sh
│   ├── deploy.sh
│   └── lib/common.sh              ← fungsi log, resource snapshot, error handling
├── hooks/                         ← git hooks (ikut ter-commit)
│   ├── pre-commit
│   └── post-merge
├── web/                           ← template HTML + style.css
├── sample/                        ← data fallback + contoh access.log untuk testing
├── data/      (gitignored)  raw/YYYY-MM-DD/, processed/YYYY-MM-DD/
└── logs/      (gitignored)  pipeline.log, resource.log, last_run.status

/var/backups/weatherflow/          ← arsip backup (mode 700)
/var/www/html/                     ← DocumentRoot Apache (hasil deploy & render)
```

**Alasan teknis:**
- `/opt` adalah lokasi standar (FHS) untuk aplikasi tambahan → mudah dijelaskan.
- Data/log di-`.gitignore` karena itu **hasil** eksekusi, bukan kode. Jika ikut di-commit, setiap run membuat konflik Git.
- Format folder `YYYY-MM-DD` urut secara alfabetis = urut tanggal, sehingga `ls`, `sort`, dan `find` langsung bekerja.
- Backup di luar folder data agar penghapusan data tidak ikut menghapus backup. (Batasan jujur: masih satu disk. Untuk tugas ini cukup; di produksi backup idealnya di mesin lain.)

### 2.4 Kontrak data awal (dibahas di Fase 1)

`weather.csv`
```
timestamp,temperature_c,humidity_pct,precipitation_mm,wind_kmh
2026-12-02T00:00,28.3,85,0.0,7.2
```

`weather_summary.csv`
```
date,temp_min,temp_max,temp_avg,humidity_avg,precipitation_total,wind_max,source
2026-12-02,26.4,34.1,29.8,78.5,1.2,15.4,api
```
(`source` = `api` atau `fallback`, agar dashboard jujur soal asal data.)

`access_summary.csv` — format `metric,key,value`, misal `status,200,154` / `top_path,/,120` / `total,requests,180`.

**Idempotensi:** run kedua di hari yang sama **menimpa** CSV hari itu (bukan menambah baris), sehingga tidak ada duplikasi. Raw JSON tetap disimpan per run (nama berisi jam) sebagai jejak.

### 2.5 Hak akses (usulan)

| Objek | Pemilik | Mode | Alasan |
|---|---|---|---|
| `/opt/weatherflow/scripts/*.sh` | `weatherflow:weatherflow` | `750` | Hanya pemilik & grup yang boleh menjalankan |
| `/opt/weatherflow/data`, `logs` | `weatherflow:weatherflow` | `750` / file `640` | Data tidak bisa dibaca user lain |
| `/var/backups/weatherflow` | `weatherflow:weatherflow` | `700` / file `600` | Backup paling sensitif |
| `/var/www/html` (file hasil render) | `weatherflow:www-data` | dir `755`, file `644` | Apache (`www-data`) hanya perlu **membaca** |
| `/var/log/apache2/access.log` | `root:adm` (default Debian) | `640` | User `weatherflow` dimasukkan ke grup `adm` agar bisa membaca **tanpa** sudo |

User sistem khusus `weatherflow` membuat demo permission menjadi jelas: "pipeline berjalan dengan hak seminimal mungkin" (*principle of least privilege*).

### 2.6 Git hook dan auto-deploy

- **Mengapa bukan hook di GitHub?** GitHub.com tidak menjalankan *server-side hook* buatan kita. Hook harus berjalan di mesin kita sendiri.
- **Mengapa `core.hooksPath`?** Folder `.git/hooks/` **tidak ikut** ter-commit. Dengan `git config core.hooksPath hooks`, hook disimpan di repo, bisa di-review, dan dipakai semua anggota.
- `pre-commit` (di semua laptop/VM anggota): `bash -n` untuk cek syntax, tolak file `.sh` ber-line-ending CRLF.
- `post-merge` (di VM integrasi): setelah `git pull` yang membawa perubahan → jalankan `deploy.sh`.
- Pemicu `git pull`: manual saat demo (agar terlihat), dan opsional dijalankan cron tiap beberapa menit agar benar-benar otomatis. *Keputusan tim.*

### 2.7 Dashboard (HTML + CSS saja)

Isi minimal:
1. Kartu statistik cuaca hari ini (min/max/rata-rata suhu, hujan, kelembapan).
2. Bar chart suhu per jam — murni CSS (`style="height:72%"` dihitung oleh Bash).
3. Tabel data per jam.
4. Ringkasan access log (total request, IP unik, status code, top path).
5. Status pipeline: waktu run terakhir, OK/FAIL, sumber data (API/fallback), durasi.
6. Info server singkat: uptime, load, disk.
7. Footer atribusi Open-Meteo (wajib karena CC BY 4.0).

Tidak perlu JavaScript, framework CSS, atau backend.

---

## 3. Potensi Kesulitan, Dependency, dan Risiko

### 3.1 Risiko teknis

| # | Risiko | Dampak | Mitigasi |
|---|---|---|---|
| T1 | **Line ending CRLF** — file diedit di Windows/VS Code lalu dijalankan di Debian | Error `$'\r': command not found`; sangat umum dan membingungkan | `.gitattributes` dengan `*.sh text eol=lf` + cek di `pre-commit` |
| T2 | **Lingkungan cron berbeda** dari terminal (PATH minim, direktori kerja beda, tanpa variabel user) | Script jalan manual tapi gagal di cron | Path absolut, `config` terpusat, output cron diarahkan ke log, diuji dengan run cron sungguhan |
| T3 | **Permission log Apache** (`root:adm 640`) | Pipeline tidak bisa membaca log | Masukkan user pipeline ke grup `adm` |
| T4 | **Logrotate** memutar `access.log` tiap hari → `access.log.1` | Data log hari itu "hilang" setelah rotasi | Ambil berdasarkan tanggal; bila perlu baca juga `access.log.1` |
| T5 | **Access log kosong** (tidak ada yang membuka portal) | Statistik log kosong saat demo | Buka portal beberapa kali sebelum demo; `sample/access.log` untuk testing |
| T6 | **Jaringan VirtualBox**: mode NAT tidak bisa diakses dari browser host tanpa port forwarding; Wi-Fi kampus bisa memblokir mode Bridged | Dashboard tidak bisa dibuka saat demo | Gunakan NAT + port forwarding (misal host 8080 → VM 80) atau Host-Only; uji di jaringan kampus sebelum hari H |
| T7 | **API/internet tidak tersedia saat demo** | Pipeline gagal di depan dosen | Mode fallback otomatis + ditandai jelas sebagai fallback |
| T8 | **Ping diblokir** jaringan tertentu (ICMP) | Network check salah menyimpulkan "offline" | Cek HTTP sebagai penentu utama; ping hanya informasi tambahan |
| T9 | **Zona waktu/jam VM salah** (umum setelah VM di-suspend) | Folder tanggal salah, cron di jam yang keliru | `timedatectl set-timezone Asia/Jakarta`, pastikan NTP aktif |
| T10 | **Pipeline tumpang tindih** (run lama belum selesai, cron memulai run baru) | File setengah tertulis | `flock` |
| T11 | **Paket belum terpasang** (`jq`, `curl`, `apache2` tidak selalu ada di instalasi minimal) | Script error di VM tertentu | Daftar paket wajib + script cek dependency |
| T12 | **Perbedaan konfigurasi antar VM** (username, path, versi) | "Jalan di VM saya, tidak di VM kamu" | Semua path di `config/weatherflow.conf`; integrasi rutin di VM utama |
| T13 | **Nilai `null`** pada respons API | CSV rusak atau statistik salah | Tahap cleaning menangani `null` secara eksplisit |
| T14 | **Autentikasi GitHub dari VM** (password tidak bisa dipakai untuk push) | Anggota tidak bisa push | Siapkan SSH key atau Personal Access Token di awal |
| T15 | **Konflik merge** antar anggota | Waktu terbuang | Pembagian file jelas per role; PR kecil dan sering |
| T16 | **Ruang disk** terisi raw JSON & backup | VM penuh | Retensi (misal simpan backup 7 hari terakhir) |

### 3.2 Dependency antar role

```
SA: VM siap + Apache + log bisa dibaca ──┬──► DE: fetch_access_log, transform log
                                         └──► DO: deploy ke /var/www/html
DO: repo + branching + .gitattributes  ───────► DE & SA: mulai commit kode
DE: run_pipeline.sh bisa dijalankan    ───────► SA: pasang di cron, ukur resource, backup data
DE: kontrak CSV                         ───────► render_dashboard (DO/DE)
SA: user & permission final            ───────► DO: hook & deploy berjalan sebagai user yang benar
```

**Cara agar tidak saling menunggu:** di hari pertama semua orang menyepakati kontrak (path, nama file, kolom CSV). Lalu masing-masing bekerja dengan **data tiruan**: DE memakai `sample/access.log`, DO men-deploy halaman placeholder, SA menjadwalkan script dummy di cron.

### 3.3 Risiko jadwal

Hari ini 2 Desember. Laporan 13 Desember, demo 14 Desember → **±10 hari kerja efektif**. Risiko terbesar bukan teknis, melainkan **integrasi yang terlambat**. Usulan jadwal:

| Tanggal | Kegiatan |
|---|---|
| 2–3 Des | Briefing, pemilihan role, kontrak data & arsitektur disepakati |
| 3–4 Des | Setup VM masing-masing; repo GitHub & branching siap |
| 4–7 Des | Kerja paralel per role (dengan data tiruan) |
| 8–9 Des | Integrasi di laptop utama |
| 10–11 Des | Uji end-to-end, perbaikan, siapkan fallback, kumpulkan screenshot |
| 11–12 Des | Laporan & slide |
| 13 Des | Kumpul laporan (H-1) + gladi demo |
| 14 Des | Presentasi 08.00 |

---

## 4. Keputusan yang Perlu Disetujui

| # | Keputusan | Rekomendasi |
|---|---|---|
| K1 | API | Open-Meteo, lokasi Surabaya |
| K2 | Nama proyek | "WeatherFlow" (masih provisional) |
| K3 | Lokasi instalasi | `/opt/weatherflow`, user sistem `weatherflow` |
| K4 | Pola folder tanggal | `YYYY-MM-DD` |
| K5 | Branching | `main` ← `develop` ← `feature/*` |
| K6 | Pemicu deploy | `post-merge` hook; `git pull` manual saat demo (+ opsional cron) |
| K7 | Dashboard | HTML+CSS statis, digenerate Bash, tanpa JavaScript |
| K8 | Pemilik dashboard | Didiskusikan tim (lihat `TEAM_RESPONSIBILITIES.md`) |
| K9 | Jadwal cron pipeline | Tiap jam (`0 * * * *`); backup harian 23:55 |
| K10 | Repo GitHub publik atau privat | Perlu keputusan tim (privat → VM integrasi butuh deploy key) |
