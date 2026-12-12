# Panduan Presentasi dan Live Demo — WeatherFlow

**Proyek:** End-to-End Automated Data Pipeline & Self-Hosted Data Portal (**WeatherFlow**)  
**Jadwal:** Senin, 14 Desember 2026, pukul 08.00 WIB (R22)  
**Alokasi waktu:** Presentasi 10 menit · Live Demo 5 menit · Q&A 5 menit (total 20 menit, R24)  
**Tim:** Favian (DevOps Engineer / DO) · Kia (Data Engineer / DE) · Marvin (System Administrator / SA)  
**Dasar dokumen:** ketentuan presentasi dosen (R22–R24), [`ARCHITECTURE.md`](../architecture/ARCHITECTURE.md), [`RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md), [`AUDIT_AKHIR.md`](../reports/AUDIT_AKHIR.md), dan panduan H2–H5.

> **Aturan penting saat tampil:**
> 1. **Demo tidak boleh bergantung pada internet.** Semua langkah demo dapat berjalan lokal di VM integrasi (`192.168.26.10` via Host-Only), termasuk jalur fallback saat API tidak terjangkau.
> 2. **Code freeze mulai Minggu, 13 Desember 2026.** Tidak ada merge atau commit baru ke `main` saat demo; tag `v1.0.0` sudah terpasang sebelumnya (K27).
> 3. **Penyebutan bagian dashboard** memakai enam judul section berikut secara konsisten: **Ringkasan hari ini**, **Suhu per jam**, **Dataset CSV**, **Akses web server**, **Kesehatan pipeline**, dan **Server**.

---

## 1. Ringkasan Waktu (00:00–20:00)

Pembagian waktu bicara di sesi presentasi dibuat merata (±3 menit per anggota), dan setiap anggota menjelaskan komponen yang ia kerjakan. Laptop integrasi (milik Favian) menjadi mesin utama slide dan demo agar tidak ada jeda perpindahan perangkat.

| Waktu | Durasi | Sesi | Slide / Langkah | Pembicara | Pemegang Laptop / Keyboard | Fokus Utama |
|---|---:|---|---|---|---|---|
| 00:00–00:30 | 0:30 | Presentasi | Slide 1 — Judul & Tim | Favian | Favian (slide) | Pembukaan, judul proyek, peran tim |
| 00:30–01:25 | 0:55 | Presentasi | Slide 2 — Latar Belakang | Favian | Favian (slide) | Masalah pengolahan data manual & kebutuhan portal lokal |
| 01:25–02:20 | 0:55 | Presentasi | Slide 3 — Tujuan & Manfaat | Kia | Favian (slide) | 5 tahap terintegrasi & manfaat operasional |
| 02:20–03:20 | 1:00 | Presentasi | Slide 4 — Arsitektur End-to-End | Favian | Favian (slide) | Alur data lengkap, VM Debian 13, kontrak antar role |
| 03:20–04:35 | 1:15 | Presentasi | Slide 5 — Tahap 1: Ingestion & Network Check | Kia | Favian (slide) | Cek jaringan 4 lapis, Open-Meteo, fallback, access log |
| 04:35–05:50 | 1:15 | Presentasi | Slide 6 — Tahap 2 & 4: Transformasi & Render | Kia | Favian (slide) | Linux pipeline, 3 CSV, statistik, render HTML statis |
| 05:50–07:10 | 1:20 | Presentasi | Slide 7 — Tahap 3a: Cron, Log, Resource & Permission | Marvin | Favian (slide) | Crontab, `flock`, log `top`/`ps`, user `weatherflow` |
| 07:10–08:30 | 1:20 | Presentasi | Slide 8 — Tahap 3b & 4: Backup SSH, Arsip & Apache | Marvin | Favian (slide) | `rsync` + SSH key, `restore.sh`, arsip `.tar.gz`, Apache |
| 08:30–09:30 | 1:00 | Presentasi | Slide 9 — Tahap 5: Git Workflow, Hooks & Auto-Deploy | Favian | Favian (slide) | Branching, `.gitignore`, tag `v1.0.0`, `pre-commit`/`post-merge` |
| 09:30–10:00 | 0:30 | Presentasi | Slide 10 — Pengantar Live Demo & Hasil Uji | Marvin | Favian (slide → browser) | Ringkasan uji E2E 18/18 & skenario demo 5 menit |
| 10:00–10:35 | 0:35 | Demo | Langkah 1 — Dashboard di browser host | Favian | Favian (browser) | Tampilkan 6 section dashboard di `http://192.168.26.10` |
| 10:35–11:15 | 0:40 | Demo | Langkah 2 — Run pipeline manual & `last_run.status` | Kia | Favian (terminal) | Jalankan `run_pipeline.sh` + cek `last_run.status` |
| 11:15–11:40 | 0:25 | Demo | Langkah 3 — Struktur `data/raw\|clean\|archive` | Kia | Favian (terminal) | Verifikasi penyimpanan per tanggal `YYYY-MM-DD` |
| 11:40–12:10 | 0:30 | Demo | Langkah 4 — Bukti cron & `pipeline.log` | Marvin | Favian (terminal) | `crontab -l` + riwayat run terjadwal di `pipeline.log` |
| 12:10–12:35 | 0:25 | Demo | Langkah 5 — Uji negatif hak akses | Marvin | Favian (terminal) | Jalankan sebagai user biasa → 2× `Permission denied` |
| 12:35–13:00 | 0:25 | Demo | Langkah 6 — Backup SSH & `backup.status` | Marvin | Favian (terminal) | `backup.sh` tanpa password + cek `backup.status` |
| 13:00–13:55 | 0:55 | Demo | Langkah 7 — Fallback offline & pemulihan | Kia | Favian (terminal + browser) | `API_HOST=offline.invalid` → `DEGRADED`/`fallback` → pulihkan |
| 13:55–14:35 | 0:40 | Demo | Langkah 8 — Git hook & auto-deploy | Favian | Favian (terminal) | `core.hooksPath`, `deploy.log`, `git log`, `git tag -n` (+ opsi `deploy.sh`) |
| 14:35–15:00 | 0:25 | Penutup | Slide 11 — Kesimpulan | Marvin | Favian (slide) | 3 poin kesimpulan & buka sesi tanya jawab |
| 15:00–20:00 | 5:00 | Q&A | Slide 11 tetap di layar | Semua (sesuai §6) | Favian (siaga terminal bila ditanya) | Tanya jawab dengan dosen penguji |

**Rekap waktu bicara per anggota:**

| Anggota | Role | Presentasi (Slide 1–10) | Demo + Penutup (10:00–15:00) | Total Bicara (00:00–15:00) |
|---|---|---:|---:|---:|
| **Favian** | DevOps Engineer | 3:25 (Slide 1, 2, 4, 9) | 1:15 (Langkah 1, 8) | 4:40 |
| **Kia** | Data Engineer | 3:25 (Slide 3, 5, 6) | 2:00 (Langkah 2, 3, 7) | 5:25 |
| **Marvin** | System Administrator | 3:10 (Slide 7, 8, 10) | 1:45 (Langkah 4, 5, 6, Slide 11) | 4:55 |

> **Catatan fleksibilitas stopwatch:** Jika dosen menerapkan blok 10 menit slide penuh sampai kesimpulan baru pindah ke 5 menit demo murni, geser Slide 11 ke 09:35–10:00 dan gunakan penuh 10:00–15:00 untuk Langkah 1–8 (lihat §8 Keputusan #2).

---

## 2. Outline Slide (11 Slide — Memenuhi R23)

Setiap slide dibatasi **maksimal 4 poin** agar tetap ringkas dan mudah dibaca di proyektor. Kode screenshot **Sxx** merujuk daftar pada [`RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) §8.

| Slide | Judul | Isi Poin (maks. 4 poin) | Visual yang Disarankan | Pembicara | Durasi |
|---|---|---|---|---|---|
| **1** | **WeatherFlow: End-to-End Automated Data Pipeline & Self-Hosted Data Portal** | • Mini Project Workshop Sistem Operasi dan Jaringan<br>• Favian — DevOps Engineer (Git, hooks, auto-deploy, template)<br>• Kia — Data Engineer (ingestion, transformasi CSV, render)<br>• Marvin — System Administrator (Debian, Apache, cron, permission, backup) | Tangkapan layar penuh dashboard **S14** (versi terbaru pasca-redesign) sebagai ilustrasi pratinjau | Favian | 0:30 |
| **2** | **Latar Belakang** *(R23)* | • Data publik (cuaca) dan log operasional server terpisah serta sulit dipantau manual<br>• Pengolahan rutin tanpa otomasi rawan terlewat, tidak konsisten, dan tanpa jejak audit<br>• Layanan lokal butuh keamanan hak akses dan backup agar data tidak hilang<br>• Diperlukan sistem end-to-end berbasis Linux, Bash, Apache, dan Git yang ringan | Ilustrasi perbandingan ringkas: "Proses Manual Terpisah" vs "Pipeline Otomatis WeatherFlow" | Favian | 0:55 |
| **3** | **Tujuan & Manfaat** *(R23)* | • **Tujuan:** membangun pipeline otomatis 5 tahap di Debian 13 (ingest, olah, aman/backup, sajikan, auto-deploy)<br>• **Manfaat data:** statistik cuaca Surabaya & akses server tersedia per jam dalam CSV bersih siap unduh<br>• **Manfaat operasi:** berjalan terjadwal, tercatat di log, terisolasi hak aksesnya, dan tahan saat offline<br>• **Manfaat kolaborasi:** seluruh kode terkontrol di GitHub dengan review dan deployment otomatis | Ikon alur 5 tahap dari ketentuan dosen (Jaringan → Pipeline → Keamanan/Cron → Web → Git) | Kia | 0:55 |
| **4** | **Arsitektur Sistem End-to-End** | • Berjalan di VM Debian 13 (`/opt/weatherflow`), diakses dari host via Host-Only `http://192.168.26.10`<br>• Orkestrator `run_pipeline.sh` menyatukan 7 tahap berurutan dengan satu `RUN_DATE` dan `RUN_ID`<br>• Pemisahan tanggung jawab tegas: `weatherflow` (pipeline), `wfbackup` (backup), `www-data` (Apache)<br>• Seluruh komponen terikat kontrak konfigurasi (`weatherflow.conf`) dan library bersama (`common.sh`) | Diagram arsitektur [`ARCHITECTURE.md`](../architecture/ARCHITECTURE.md) §2 *(diselaraskan dengan kode aktual: `archive_old_data.sh` sebelum `render_dashboard.sh`, dan `grep` di `fetch_access_log.sh`)* | Favian | 1:00 |
| **5** | **Tahap 1: Data Ingestion & Network Check** *(R01–R04)* | • `check_network.sh` memeriksa 4 lapis sebelum fetch: gateway (`ping`), DNS (`getent`), TCP 443 (`nc -z`), HTTPS (`curl`)<br>• `fetch_weather.sh` menarik prakiraan 24 jam Surabaya dari Open-Meteo (CC BY 4.0) dan validasi `jq`<br>• Jika jaringan/API gagal, orkestrator otomatis beralih ke `sample/weather_fallback.json` (`STATUS=DEGRADED`)<br>• `fetch_access_log.sh` menyaring log hari ini dari `access.log.1` dan `access.log` dengan `grep -hF` | Gabungan ringkas **S01** (`check_network` ONLINE/OFFLINE) + **S02** (`fetch_weather`) + **S03** (`fetch_access_log`) | Kia | 1:15 |
| **6** | **Tahap 2 & 4: Transformasi CSV & Render Dashboard** *(R05–R08, R15, R27–R29)* | • Memakai keenam tool Linux pipeline: `jq` + `sed` + `awk` (cuaca), `grep` + `awk` + `cut` + `sort` + `uniq` (log)<br>• Menghasilkan 3 CSV bersih (`weather_hourly`, `weather_summary`, `access_summary`) di `data/clean/YYYY-MM-DD/`<br>• `render_dashboard.sh` mengisi `web/template.html` menjadi HTML+CSS statis tanpa JavaScript (6 section)<br>• Verifikasi otomatis `tests/test_data.sh` (33/33 lulus) + HTML escaping mencegah XSS dari path pengunjung | **S04** (`weather_hourly` & `summary`) + **S05** (`access_summary`) + **S20** (struktur `data/`) + **S21** (panel `Kesehatan pipeline` DEGRADED/FAIL) | Kia | 1:15 |
| **7** | **Tahap 3a: Cron, Logging, Resource & Hak Akses** *(R09–R12, R25)* | • Crontab user `weatherflow`: pipeline tiap jam (`0 * * * *`) dan backup tiap 6 jam (`30 */6 * * *`), dilindungi `flock`<br>• `lib/common.sh` (`test_common.sh` 19/19): log terstruktur, `umask 027`, penulisan atomik, dan `resource_snapshot` (`top` iterasi ke-2 + `ps`)<br>• Hak akses ketat lewat `setup_system.sh`: script `700`, lib `600`, `data/` & `logs/` `750`/`640`, user `nologin`<br>• `archive_old_data.sh` mengompres data > 3 hari ke `.tar.gz`, verifikasi `tar -tzf`, baru menghapus sumber | **S07** (uji negatif `Permission denied`) + **S12** (`crontab -l`) + **S18** (run cron berurutan) + **S19** (`resource.log`) + **S08** (arsip) | Marvin | 1:20 |
| **8** | **Tahap 3b & 4: Backup `rsync` via SSH & Web Server Apache** *(R13, R14, R26)* | • `backup.sh` menyalin inkremental `data/clean` dan `data/archive` ke `wfbackup@localhost` via SSH key ed25519 tanpa password<br>• Keamanan kunci: mode `600`, `from="127.0.0.1,::1",restrict` di `authorized_keys`, `BatchMode=yes`, dan tanpa `--delete`<br>• `restore.sh` memulihkan ke folder uji (menolak menimpa `data/` asli) lalu membandingkan dengan `diff -r`<br>• Virtual host Apache khusus (`DocumentRoot /var/www/html`, `Options -Indexes`) hanya membaca salinan `datasets/` | **S06** (`setup_system` + SSH) + **S10** (`backup.sh` + `backup.status`) + **S11** (`restore.sh` IDENTIK) + **S22** (unduh CSV) | Marvin | 1:20 |
| **9** | **Tahap 5: Version Control, Git Hooks & Auto-Deploy** *(R16–R18, R30–R31)* | • Branching `feature/*` → PR + review → `dev` → PR rilis (merge commit) → `main`, bertag `v0.1.0`–`v1.0.0`<br>• `.gitignore` + `hooks/pre-commit` menolak file runtime (`data/`, `logs/`), CRLF, dan syntax error (`bash -n`)<br>• `hooks/post-merge` di VM integrasi hanya aktif di branch `main` dan user `weatherflow`<br>• Memicu `deploy.sh`: `chmod 700/600` → salin `style.css` → `run_pipeline.sh` (`WF_LOCK_WAIT=120`) → `logs/deploy.log` | **S09** (`pre-commit` menolak commit) + **S15** (`post-merge` & `deploy.log`) + **S16** (sebelum/sesudah deploy) + **S17** (`git log --graph`) + **S23** (`git tag -n`) | Favian | 1:00 |
| **10** | **Live Demo — Ruang Lingkup & Hasil Uji** *(R23: Demo)* | • Seluruh sistem telah lulus uji E2E 18/18 (termasuk reboot) dan audit akhir 12 Des<br>• Alur demo 5 menit: dashboard → run pipeline → struktur data → cron & log → permission → backup → fallback offline → git hook & deploy<br>• Demo berjalan mandiri di VM integrasi `http://192.168.26.10` tanpa bergantung pada internet | Daftar 8 langkah demo bernomor singkat (1 kolom kanan) + ringkasan metrik uji (`18/18 E2E`, `33/33 test_data`, `19/19 test_common`, `10/10 audit permission`) | Marvin | 0:30 |
| **11** | **Kesimpulan** *(R23)* | • Kelima tahap pipeline WeatherFlow terintegrasi end-to-end dan memenuhi ketentuan teknis R01–R31<br>• Sistem andal dan aman: otomatis via cron, terisolasi hak aksesnya, ter-backup via SSH key, dan tetap beroperasi saat offline lewat fallback<br>• Kolaborasi tiga peran berjalan rapi di GitHub dengan validasi hook dan auto-deploy ke Apache<br>• Terima kasih — dipersilakan untuk sesi tanya jawab | Kartu ringkas 3 pencapaian utama + tautan repo `github.com/favianzd/mp-wsoj` | Marvin | 0:25 |

---

## 3. Naskah Presentasi per Anggota (±130 kata/menit)

Naskah di bawah disusun sesuai urutan tampil agar mudah diikuti saat gladi, lengkap dengan **kalimat transisi** antar pembicara. Pembicara tidak perlu menghafal kata demi kata — gunakan sebagai patokan alur dan tempo (±130 kata per menit).

### Slide 1 — Judul & Perkenalan Tim · **Favian** *(0:30 · 62 kata)*

> Selamat pagi Ibu Yesta dan teman-teman semua. Hari ini kami mempresentasikan mini project Workshop Sistem Operasi dan Jaringan berjudul **End-to-End Automated Data Pipeline and Self-Hosted Data Portal**, dengan nama sistem **WeatherFlow**. Kami terdiri dari tiga orang dengan peran berbeda: saya **Favian** sebagai DevOps Engineer, **Kia** sebagai Data Engineer, dan **Marvin** sebagai System Administrator. Langsung saja saya mulai dari latar belakang proyek ini.

### Slide 2 — Latar Belakang · **Favian** *(0:55 · 115 kata)*

> Dalam operasional sehari-hari, data eksternal seperti informasi cuaca dan data internal seperti access log web server sering berada di tempat yang terpisah. Jika pengambilan, pembersihan, dan penyajiannya masih dilakukan secara manual, prosesnya rawan terlewat, format hasilnya mudah tidak seragam, dan tidak ada catatan yang jelas apabila terjadi kegagalan.
>
> Selain itu, menjalankan portal data secara mandiri di server lokal juga membawa tantangan sistem operasi: siapa yang berhak mengeksekusi script, bagaimana memastikan pekerjaan berjalan otomatis tanpa ditunggu manusia, serta bagaimana data diamankan lewat backup rutin dan kontrol versi.
>
> Dari kebutuhan itulah kami membangun **WeatherFlow**, sebuah pipeline otomatis berbasis Bash, Linux pipeline, Apache, dan Git di Debian 13. Selanjutnya, tujuan dan manfaat sistem ini akan dijelaskan oleh Kia.

### Slide 3 — Tujuan & Manfaat · **Kia** *(0:55 · 117 kata)*

> Terima kasih Favian. Tujuan utama proyek ini adalah membangun sistem end-to-end yang menghubungkan lima tahap secara utuh: pengecekan jaringan dan pengambilan data, pembersihan menjadi CSV dan statistik, otomatisasi serta keamanan server, penyajian portal statis di Apache, dan manajemen kode dengan auto-deploy lewat Git.
>
> Manfaat yang kami capai ada tiga sisi. Pertama, dari sisi data, informasi cuaca per jam Kota Surabaya dan aktivitas web server selalu tersedia rapi dalam format CSV bersih yang bisa langsung diunduh. Kedua, dari sisi operasional, pipeline berjalan otomatis tiap jam, memantau resource server, ter-backup rutin, dan tetap tampil saat internet terputus. Ketiga, dari sisi kolaborasi, kode tiga orang terintegrasi rapi lewat Pull Request. Bagaimana arsitekturnya bekerja secara keseluruhan akan dijelaskan kembali oleh Favian.

### Slide 4 — Arsitektur Sistem End-to-End · **Favian** *(1:00 · 117 kata)*

> Terima kasih Kia. Di layar ini terlihat arsitektur lengkap **WeatherFlow** pada VM Debian 13 integrasi. Seluruh kode produksi berjalan di `/opt/weatherflow` milik user khusus `weatherflow`, sedangkan portal diakses dari laptop host melalui jaringan Host-Only di alamat `http://192.168.26.10`, sehingga demo sama sekali tidak bergantung pada jaringan luar.
>
> Dalam satu kali eksekusi, orkestrator `run_pipeline.sh` menjalankan tujuh langkah berurutan dengan satu `RUN_DATE` dan `RUN_ID`, mulai dari cek jaringan, ambil cuaca dan access log, transformasi ke CSV, pengarsipan data lama, penulisan status, hingga render dashboard ke `/var/www/html`.
>
> Supaya kode tiga orang yang dikerjakan terpisah bisa langsung menyatu tanpa konflik, semua script terikat kontrak satu file konfigurasi `weatherflow.conf` dan satu library bersama `common.sh`. Sekarang Kia akan memaparkan tahap pengambilan dan pengolahan datanya.

### Slide 5 — Tahap 1: Data Ingestion & Network Check · **Kia** *(1:15 · 150 kata)*

> Terima kasih Favian. Saya mulai dari tahap pertama, yaitu pengecekan jaringan dan pengambilan data mentah. Sebelum menarik data dari luar, `run_pipeline.sh` selalu memanggil `check_network.sh` terlebih dahulu. Script ini memeriksa empat lapisan secara berurutan: default gateway dengan `ping`, resolusi DNS dengan `getent`, port TCP 443 memakai `nc -z`, lalu probe HTTPS menggunakan `curl`. Kalau ping diblokir jaringan kampus, statusnya hanya dicatat sebagai warning dan pengecekan tetap lanjut ke DNS.
>
> Jika jaringan dinyatakan online, `fetch_weather.sh` menarik data prakiraan 24 jam Kota Surabaya dari API publik Open-Meteo tanpa API key, lalu memvalidasi strukturnya dengan `jq` agar dipastikan memuat tepat 24 jam dan empat variabel cuaca sebelum disimpan secara atomik di `data/raw/YYYY-MM-DD/`.
>
> Apabila API gagal dijangkau, orkestrator otomatis memakai file cadangan `sample/weather_fallback.json` dan menandai status run sebagai `DEGRADED`. Untuk data internal, `fetch_access_log.sh` menyaring baris bertanggal hari ini dari `access.log.1` lalu `access.log` memakai `grep -hF`, sehingga catatan request tidak hilang meski terjadi rotasi log harian.

### Slide 6 — Tahap 2 & 4: Transformasi CSV & Render Dashboard · **Kia** *(1:15 · 148 kata)*

> Lanjut ke tahap kedua, yaitu pembersihan dan transformasi data. Di sini kami memakai keenam tool Linux pipeline sesuai ketentuan. Pada `transform_weather.sh`, JSON mentah diubah barisnya dengan `jq`, dibersihkan tanda kutipnya dengan `sed`, lalu divalidasi dan dihitung statistik suhu minimum, maksimum, rata-rata, kelembapan, serta total hujan memakai `awk`. Output-nya berupa `weather_hourly.csv` dan `weather_summary.csv`.
>
> Sementara itu, `transform_access_log.sh` mengolah access log format combined memakai `awk`, `cut`, `sort`, dan `uniq` untuk menghasilkan `access_summary.csv` yang memuat total request, IP unik, distribusi kode status HTTP, dan lima path terbanyak. Semua hasil bersih tersimpan rapi di `data/clean/YYYY-MM-DD/`.
>
> Selanjutnya, `render_dashboard.sh` mengisi `web/template.html` secara atomik menjadi HTML dan CSS statis tanpa JavaScript untuk enam bagian dashboard, menyalin CSV bersih ke folder `datasets/` agar bisa diunduh, serta menerapkan HTML escaping untuk mencegah XSS dari path pengunjung. Kebenaran seluruh angkanya diuji otomatis lewat `tests/test_data.sh` yang lulus 33 dari 33 pemeriksaan. Berikutnya, Marvin akan menjelaskan otomatisasi, keamanan, dan backup server.

### Slide 7 — Tahap 3a: Cron, Logging, Resource & Hak Akses · **Marvin** *(1:20 · 166 kata)*

> Terima kasih Kia. Di sisi System Administrator, tugas saya memastikan pipeline berjalan otomatis, terpantau, dan aman di Debian 13. Untuk otomatisasi, saya memasang crontab khusus user `weatherflow` dari file `config/weatherflow.cron`: pipeline berjalan setiap jam di menit 0, sedangkan backup berjalan setiap enam jam di menit 30 agar tidak bertabrakan. Selain itu, `run_pipeline.sh` memakai kunci `flock` pada `pipeline.lock`, sehingga dua proses dari cron maupun deploy tidak pernah menulis data secara bersamaan.
>
> Untuk pemantauan, semua script memanggil fungsi dari `scripts/lib/common.sh` yang sudah lulus 19 dari 19 uji otomatis di `test_common.sh`. Setiap eksekusi tercatat terstruktur di `pipeline.log` lengkap dengan `RUN_ID` dan penulisan atomik, sementara pemakaian CPU, load average, dan memori direkam di `resource.log` memakai iterasi kedua `top -b -n 2 -d 1` serta `ps`.
>
> Dari sisi keamanan, `setup_system.sh` menerapkan hak akses ketat: script bermode `700`, library `600`, folder `data` dan `logs` bermode `750` dan `640` milik user `weatherflow` dengan shell `nologin`, serta `archive_old_data.sh` mengarsipkan data di atas tiga hari ke `tar.gz` dan memverifikasinya lewat `tar -tzf` sebelum menghapus sumber.

### Slide 8 — Tahap 3b & 4: Backup `rsync` via SSH & Web Server Apache · **Marvin** *(1:20 · 160 kata)*

> Berikutnya untuk keamanan data jangka panjang, kami membangun mekanisme backup otomatis ke user terpisah bernama `wfbackup` menggunakan `rsync` melalui SSH key ed25519 tanpa password. Karena dijalankan oleh cron, kunci memang dibuat tanpa passphrase, namun risikonya kami batasi berlapis: kunci privat bermode `600` hanya untuk `weatherflow`, akun `wfbackup` dikunci tanpa password, dan di `authorized_keys` dipasang pembatasan `from="127.0.0.1,::1"` serta `restrict` sehingga tidak bisa dipakai login interaktif maupun port forwarding.
>
> `backup.sh` menyalin `data/clean` dan `data/archive` secara inkremental tanpa opsi `--delete` agar data lama tetap tersimpan aman, serta mencatat statusnya ke `backup.status` untuk ditampilkan di dashboard. Untuk membuktikan backup benar-benar bisa dipulihkan, `restore.sh` menarik salinan ke folder uji terpisah, menolak menimpa folder data asli, lalu membandingkannya menggunakan `diff -r`.
>
> Di sisi web server, Apache dikonfigurasi lewat virtual host khusus dengan `DocumentRoot /var/www/html` dan `Options -Indexes`. User Apache `www-data` sengaja tidak diberi akses ke folder `data/` asli, melainkan hanya membaca salinan CSV bersih di `/var/www/html/datasets/`. Sekarang saya serahkan ke Favian untuk tahap Git dan auto-deploy.

### Slide 9 — Tahap 5: Version Control, Git Hooks & Auto-Deploy · **Favian** *(1:00 · 127 kata)*

> Terima kasih Marvin. Di tahap kelima, seluruh pengembangan tiga anggota dikelola di GitHub dengan alur branching `feature/*` menuju `dev` lewat Pull Request dan minimal satu review, lalu dirilis ke `main` menggunakan merge commit agar riwayat percabangan tetap utuh dan setiap milestone bisa ditandai annotated tag dari `v0.1.0` hingga `v1.0.0`.
>
> Untuk menjaga kualitas repositori, `.gitignore` mengecualikan folder runtime seperti `data/` dan `logs/`, diperkuat oleh hook `pre-commit` yang otomatis menolak file runtime meski dipaksa `git add -f`, menolak line ending CRLF, dan memeriksa sintaks dengan `bash -n`.
>
> Sementara di VM integrasi, hook `post-merge` hanya aktif pada branch `main` dan user `weatherflow`. Saat ada pembaruan masuk, hook memanggil `deploy.sh` untuk menerapkan ulang permission `700`/`600`, menyalin `style.css`, menjalankan ulang pipeline, dan mencatatnya di `logs/deploy.log`. Selanjutnya Marvin akan mengantar sesi live demo.

### Slide 10 — Pengantar Live Demo & Hasil Uji · **Marvin** *(0:30 · 65 kata)*

> Terima kasih Favian. Sebelum masuk ke demo langsung, sistem WeatherFlow di VM integrasi sudah lulus uji end-to-end 18 dari 18 langkah termasuk uji reboot, 33 uji data, 19 uji library, serta audit akhir sistem.
>
> Dalam lima menit ini kami akan mendemokan dashboard Apache, run pipeline, struktur data, cron dan log, uji permission, backup SSH, fallback offline, serta git hook dan auto-deploy. Silakan Favian buka dashboard-nya.

### Slide 11 — Kesimpulan *(ditutup setelah Demo, 14:35–15:00)* · **Marvin** *(0:25 · 54 kata)*

> Sebagai penutup, seluruh lima tahap **WeatherFlow** telah berjalan terintegrasi dari ujung ke ujung sesuai ketentuan, otomatis terjadwal dengan cron, aman lewat isolasi permission dan backup SSH key, serta tetap menyajikan portal saat offline lewat fallback. Seluruh kode juga terkelola rapi di GitHub dengan hook dan auto-deploy. Terima kasih Ibu Yesta, kami siap menerima pertanyaan.

---

## 4. Skenario Live Demo 5 Menit (10:00–14:35 + 0:25 Penutup)

**Ketentuan pelaksanaan demo:**
- Semua perintah dijalankan di **VM integrasi (`192.168.26.10`)** lewat terminal SSH sebagai user `favian`, dengan direktori aktif sudah di `/opt/weatherflow`.
- Semua perintah di bawah diambil persis dari panduan H4/H5 dan [`AUDIT_AKHIR.md`](../reports/AUDIT_AKHIR.md) §7.
- Tidak ada merge baru (code freeze 13 Des) dan seluruh langkah tetap berjalan tanpa koneksi internet.
- Nilai tanggal/angka yang bergantung pada waktu eksekusi 14 Des diberi tanda **(cek saat gladi)**.

### Langkah 1 — Dashboard di Browser Host *(10:00–10:35 · 35 detik)*
- **Yang mengetik / mengoperasikan:** Favian (browser Windows)
- **Pembicara:** Favian
- **Aksi:** Pindah ke tab browser `http://192.168.26.10`, tekan `Ctrl+F5`, lalu gulir perlahan melewati enam bagian dashboard.
- **Output yang diharapkan:** Halaman dashboard terbuka dari Apache VM melalui IP Host-Only `192.168.26.10` tanpa error, menampilkan keenam section: **Ringkasan hari ini**, **Suhu per jam**, **Dataset CSV**, **Akses web server**, **Kesehatan pipeline**, dan **Server** *(tangkapan akhir pasca-redesign: cek saat gladi)*.
- **Kalimat yang diucapkan (Favian):**
  > "Ini tampilan portal **WeatherFlow** yang disajikan Apache dari VM Debian di alamat Host-Only `192.168.26.10`. Halaman ini murni HTML dan CSS statis hasil generate Bash tanpa JavaScript. Di sini terlihat enam bagian utama: **Ringkasan hari ini**, data **Suhu per jam**, tautan unduh **Dataset CSV**, statistik **Akses web server**, panel **Kesehatan pipeline** beserta status backup, serta informasi **Server**. Sekarang Kia akan mendemokan eksekusi pipeline-nya di terminal."

### Langkah 2 — Satu Run Pipeline Manual & `last_run.status` *(10:35–11:15 · 40 detik)*
- **Yang mengetik:** Favian (terminal SSH di `/opt/weatherflow`)
- **Pembicara:** Kia
- **Perintah persis:**
  ```bash
  sudo -u weatherflow ./scripts/run_pipeline.sh 2>/dev/null | tail -1
  sudo cat logs/last_run.status
  ```
- **Output yang diharapkan** *(berdasarkan H4_KIA §2.2 & H5_FAVIAN §C2; angka durasi/timestamp aktual cek saat gladi)*:
  ```text
  STATUS=OK DATA_SOURCE=api FAILED_STEP=- DURATION=<N>s
  RUN_ID=20261214T<HHMMSS>
  STATUS=OK
  DATA_SOURCE=api
  STARTED_AT=2026-12-14T<HH:MM:SS>+07:00
  FINISHED_AT=2026-12-14T<HH:MM:SS>+07:00
  DURATION_SEC=<N>
  FAILED_STEP=
  ```
  *(Catatan: jika ruang demo tanpa internet, pipeline otomatis masuk fallback dan mencetak `STATUS=DEGRADED DATA_SOURCE=fallback` dengan exit `0` — tetap sukses tanpa error.)*
- **Kalimat yang diucapkan (Kia):**
  > "Kami jalankan `run_pipeline.sh` sebagai user `weatherflow`. Satu perintah ini menjalankan cek jaringan, tarik data Open-Meteo, ambil access log Apache, transformasi ke tiga CSV, arsip data lama, lalu render ulang dashboard. Terlihat ringkasannya selesai dengan `STATUS=OK` dan `DATA_SOURCE=api`, serta tujuh field di `logs/last_run.status` langsung terisi — file status inilah yang dibaca dashboard pada bagian **Kesehatan pipeline**."

### Langkah 3 — Struktur Folder `data/raw`, `data/clean`, `data/archive` *(11:15–11:40 · 25 detik)*
- **Yang mengetik:** Favian
- **Pembicara:** Kia
- **Perintah persis:**
  ```bash
  sudo find data -maxdepth 2 | sort
  ```
- **Output yang diharapkan** *(berdasarkan H5_KIA Langkah 2 & H5_FAVIAN §C2 uji 7; daftar tanggal aktual cek saat gladi)*:
  ```text
  data
  data/archive
  data/archive/<YYYY-MM-DD>.tar.gz
  data/clean
  data/clean/2026-12-14
  data/raw
  data/raw/2026-12-14
  ```
- **Kalimat yang diucapkan (Kia):**
  > "Hasil data mentah dan bersih dipisahkan otomatis dalam struktur `data/raw/YYYY-MM-DD` dan `data/clean/YYYY-MM-DD`, sedangkan folder yang umurnya melebihi tiga hari sudah diarsipkan ke `data/archive/` dalam format `.tar.gz`. Selanjutnya Marvin akan menunjukkan otomatisasi cron, hak akses, dan backup."

### Langkah 4 — Bukti Cron & `pipeline.log` *(11:40–12:10 · 30 detik)*
- **Yang mengetik:** Favian
- **Pembicara:** Marvin
- **Perintah persis:**
  ```bash
  sudo crontab -u weatherflow -l
  sudo grep -E '=== (mulai|selesai)' /opt/weatherflow/logs/pipeline.log | tail -6
  ```
- **Output yang diharapkan** *(berdasarkan H4_MARVIN Langkah 4.1 & H5_MARVIN Langkah 6; timestamp run pagi hari cek saat gladi)*:
  ```text
  SHELL=/bin/bash
  PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
  MAILTO=""
  0 * * * * /opt/weatherflow/scripts/run_pipeline.sh >> /opt/weatherflow/logs/cron.log 2>&1
  30 */6 * * * /opt/weatherflow/scripts/backup.sh >> /opt/weatherflow/logs/cron.log 2>&1
  ... [INFO] [run=20261214T070001] [run_pipeline] === mulai run, RUN_DATE=2026-12-14 ===
  ... [INFO] [run=20261214T070001] [run_pipeline] === selesai: STATUS=OK DATA_SOURCE=api (... s) ===
  ... [INFO] [run=20261214T<HHMMSS>] [run_pipeline] === mulai run, RUN_DATE=2026-12-14 ===
  ... [INFO] [run=20261214T<HHMMSS>] [run_pipeline] === selesai: STATUS=OK DATA_SOURCE=api (... s) ===
  ```
- **Kalimat yang diucapkan (Marvin):**
  > "Di `crontab -u weatherflow -l`, terlihat dua jadwal aktif: pipeline setiap jam di menit 0 dan backup setiap enam jam di menit 30 dengan `SHELL` dan `PATH` eksplisit. Di `pipeline.log`, `run` yang berakhiran `0001` membuktikan pipeline berjalan otomatis oleh cron tanpa disentuh manual, berdampingan dengan run manual yang baru saja kita jalankan."

### Langkah 5 — Uji Hak Akses Negatif (`Permission denied`) *(12:10–12:35 · 25 detik)*
- **Yang mengetik:** Favian (sebagai user biasa `favian`, **tanpa** `sudo`)
- **Pembicara:** Marvin
- **Perintah persis:**
  ```bash
  ./scripts/run_pipeline.sh; ls data
  ```
- **Output yang diharapkan** *(tercatat di H5_FAVIAN §C2 uji 11 & H5_MARVIN Langkah 3.2)*:
  ```text
  bash: ./scripts/run_pipeline.sh: Permission denied
  ls: cannot open directory 'data': Permission denied
  ```
- **Kalimat yang diucapkan (Marvin):**
  > "Untuk membuktikan isolasi hak akses, saat user biasa `favian` mencoba mengeksekusi script pipeline atau membuka folder `data`, keduanya langsung ditolak dengan `Permission denied`. Karena script bermode `700` dan folder `data` bermode `750` milik `weatherflow`, hanya user khusus pipeline tersebut yang berhak mengeksekusi dan menulis data."

### Langkah 6 — Backup `rsync` via SSH Key & `backup.status` *(12:35–13:00 · 25 detik)*
- **Yang mengetik:** Favian
- **Pembicara:** Marvin
- **Perintah persis:**
  ```bash
  sudo -H -u weatherflow ./scripts/backup.sh 2>/dev/null
  sudo cat logs/backup.status
  ```
- **Output yang diharapkan** *(tercatat di H4_MARVIN Langkah 3.2–3.3 & H5_FAVIAN §C2 uji 12; jumlah file & waktu cek saat gladi)*:
  ```text
  BACKUP_STATUS=OK files_transferred=<N> target=wfbackup@localhost:weatherflow-backup
  BACKUP_STATUS=OK
  BACKUP_AT=2026-12-14T<HH:MM:SS>+07:00
  BACKUP_TARGET=wfbackup@localhost:weatherflow-backup
  ```
- **Kalimat yang diucapkan (Marvin):**
  > "Sekarang kita uji backup ke user `wfbackup` memakai `rsync` lewat SSH key. Terlihat perintah langsung selesai tanpa permintaan password dengan `BACKUP_STATUS=OK`, dan `backup.status` mencatat waktu serta target backup-nya. Karena inkremental dan lokal ke `wfbackup@localhost`, prosesnya selesai dalam hitungan detik tanpa perlu internet. Berikutnya Kia akan menunjukkan simulasi saat API offline."

### Langkah 7 — Simulasi Fallback Offline & Pemulihan *(13:00–13:55 · 55 detik)*
- **Yang mengetik:** Favian (terminal + refresh browser)
- **Pembicara:** Kia
- **Perintah persis (simulasi offline, dari `AUDIT_AKHIR.md` §7 #4):**
  ```bash
  sudo -u weatherflow env API_HOST=offline.invalid ./scripts/run_pipeline.sh
  sudo cat logs/last_run.status
  ```
- **Output yang diharapkan** *(tercatat di H4_KIA Langkah 2.3 & `AUDIT_AKHIR.md` §7 #4; durasi/timestamp cek saat gladi)*:
  ```text
  ... [ERROR] ... [check_network] dns: offline.invalid tidak bisa di-resolve (cek /etc/resolv.conf)
  ... [WARN]  ... [run_pipeline] tahap check_network gagal (exit 3)
  ... [WARN]  ... [run_pipeline] API tidak bisa dipakai, memakai data fallback: /opt/weatherflow/sample/weather_fallback.json
  ... [INFO]  ... [run_pipeline] === selesai: STATUS=DEGRADED DATA_SOURCE=fallback (... s) ===
  STATUS=DEGRADED DATA_SOURCE=fallback FAILED_STEP=- DURATION=<N>s
  RUN_ID=20261214T<HHMMSS>
  STATUS=DEGRADED
  DATA_SOURCE=fallback
  STARTED_AT=2026-12-14T<HH:MM:SS>+07:00
  FINISHED_AT=2026-12-14T<HH:MM:SS>+07:00
  DURATION_SEC=<N>
  FAILED_STEP=
  ```
- **Aksi browser:** Pindah ke tab `http://192.168.26.10`, tekan `Ctrl+F5`, arahkan ke bagian **Kesehatan pipeline** untuk memperlihatkan status `DEGRADED` dan sumber data `fallback`.
- **Perintah persis (pulihkan ke kondisi normal, dari `AUDIT_AKHIR.md` §7 #4):**
  ```bash
  sudo -u weatherflow ./scripts/run_pipeline.sh
  ```
  *(Jika internet ruangan aktif, status kembali `OK` dan `DATA_SOURCE=api`; tekan `Ctrl+F5` sekilas di browser.)*
- **Kalimat yang diucapkan (Kia):**
  > "Untuk menguji ketahanan saat API tidak bisa dihubungi tanpa perlu mencabut adapter jaringan, kami jalankan pipeline dengan `API_HOST=offline.invalid`. Cek jaringan mendeteksi kegagalan di lapisan DNS dengan exit 3, lalu orkestrator otomatis memakai `sample/weather_fallback.json` dan mencatat `STATUS=DEGRADED` serta `DATA_SOURCE=fallback`. Kalau kita muat ulang dashboard, bagian **Kesehatan pipeline** jujur menampilkan status `DEGRADED` dan sumber `fallback`, sementara data cuaca tetap tampil. Sekarang kami jalankan run normal lagi agar status kembali `OK`, lalu Favian akan menutup demo dengan bukti git hook dan auto-deploy."

### Langkah 8 — Git Hook & Auto-Deploy *(13:55–14:35 · 40 detik)*
- **Yang mengetik:** Favian
- **Pembicara:** Favian
- **Perintah persis (Opsi B — direkomendasikan, 100% offline & mematuhi code freeze 13 Des):**
  ```bash
  sudo -u weatherflow git config core.hooksPath
  sudo tail -n 3 logs/deploy.log
  sudo -u weatherflow git log --graph --oneline -8 origin/main
  sudo -u weatherflow git tag -n
  ```
  *(Jika waktu tersisa ≥ 15 detik sebelum 14:35, jalankan juga `deploy.sh` lokal dari `H5_MARVIN.md` Langkah 1.1 untuk memperlihatkan alur deploy berjalan langsung:)*
  ```bash
  sudo -u weatherflow ./scripts/deploy.sh
  sudo tail -n 1 logs/deploy.log
  ```
  *(Alternatif jika Favian memilih Opsi A di §8 dan internet ruangan stabil: ganti blok kedua di atas dengan `sudo -u weatherflow git pull origin main` → output `Already up to date.`)*
- **Output yang diharapkan** *(berdasarkan H4_FAVIAN §A4/C2/C6, H5_FAVIAN §C2 uji 15 & 17, H5_MARVIN §1.1, `AUDIT_AKHIR.md` §7 #1 & #6; commit hash & jumlah baris akhir cek saat gladi)*:
  ```text
  hooks
  2026-12-11T... commit=<hash> branch=main status=OK pipeline=exit0 duration=...s
  2026-12-12T... commit=<hash> branch=main status=OK pipeline=exit0 duration=...s
  *   <hash> (HEAD -> main, tag: v1.0.0, origin/main) Merge pull request #... from favianzd/dev
  |\
  ...
  v0.1.0          Skeleton repo, kontrak arsitektur, dan pre-commit hook
  v0.2.0          Ingestion + network check
  v0.3.0          Cleaning, CSV, statistik, arsip
  v0.4.0          Cron, permission, resource, backup
  v0.5.0          Dashboard + auto-deploy
  v1.0.0          Rilis siap demo: E2E lulus, audit akhir, dan redesign UI
  ```
  *(Bila `deploy.sh` dijalankan: mencetak `mulai deploy main@<commit>`, `permission script diterapkan (700/600)`, `style.css disalin ke /var/www/html`, satu run `run_pipeline.sh`, dan `deploy OK`, lalu satu baris baru `status=OK pipeline=exit0` di `logs/deploy.log`.)*
- **Kalimat yang diucapkan (Favian):**
  > "Terakhir, di `/opt/weatherflow` terlihat `core.hooksPath` mengarah ke folder `hooks`, sehingga hook `post-merge` aktif di server ini. Di `logs/deploy.log` tercatat riwayat auto-deploy dari rilis-rilis sebelumnya pada branch `main` dengan status `OK`, sejalan dengan riwayat merge commit di `git log` dan annotated tag hingga `v1.0.0`. Karena sejak kemarin kami sudah code freeze tanpa merge baru, di produksi `git pull origin main` akan otomatis memicu `post-merge` lalu memanggil `deploy.sh` seperti yang sedang berjalan ini — menerapkan ulang permission `700`/`600`, menyalin `style.css`, menjalankan ulang pipeline, dan mencatat hasil deploy-nya. Sekarang kita kembali ke slide penutup bersama Marvin."

### Penutup Demo → Slide 11 Kesimpulan *(14:35–15:00 · 25 detik)*
- Favian beralih dari terminal ke **Slide 11 (Kesimpulan)**; Marvin membacakan naskah penutup Slide 11 (§3) dan membuka sesi Q&A.

---

## 5. Persiapan Sebelum Tampil (Checklist Pagi 14 Des 2026, Pukul 07.00–07.45)

### 5.1 Checklist Teknis VM & Laptop Integrasi
- [ ] **Laptop penuh daya & charger terpasang**; matikan notifikasi Windows (*Do Not Disturb* / *Focus Assist*) dan *screen timeout* / *sleep*.
- [ ] **Nyalakan VM Debian 13 integrasi** dari kondisi boot normal (jangan mengandalkan *saved state* / *suspend*).
- [ ] **Cek jam sistem & NTP** (penting bila VM sempat di-suspend agar sertifikat TLS tidak gagal):
  ```bash
  timedatectl
  ```
  Pastikan `Time zone: Asia/Jakarta` dan jam cocok dengan waktu aktual.
- [ ] **Cek IP Host-Only & ketiga service utama aktif** (`H5_FAVIAN.md` C2 uji 18):
  ```bash
  ip -4 addr show | grep 192.168.26.10
  systemctl is-active apache2 cron ssh
  ```
  Harus tampil alamat `192.168.26.10` dan `active` sebanyak 3 kali.
- [ ] **Cek status awal di `/opt/weatherflow`** (lakukan **di luar menit 58–02** agar tidak bentrok dengan cron):
  ```bash
  cd /opt/weatherflow
  sudo -u weatherflow ./scripts/run_pipeline.sh 2>/dev/null | tail -1
  sudo cat logs/last_run.status
  sudo cat logs/backup.status
  sudo grep -E '=== selesai' logs/pipeline.log | tail -4
  ```
  Pastikan `last_run.status` bernilai `OK` (atau `DEGRADED` jika kelas belum ada internet), `backup.status` bernilai `OK`, dan sudah ada entri run cron pagi hari (misalnya jam 07:00).
- [ ] **Bersihkan sisa folder uji** agar `/opt/weatherflow/tmp/` rapi:
  ```bash
  sudo -u weatherflow sh -c 'rm -rf /opt/weatherflow/tmp/restore-*'
  ```

### 5.2 Pengaturan Layar, Browser, dan Terminal
- [ ] **Mode proyektor:** gunakan **Duplicate** (bila menampilkan slide + live demo bergantian di satu layar) dan cek apakah seluruh jendela tidak terpotong di resolusi proyektor kelas.
- [ ] **Browser Windows** (1 jendela bersih, sembunyikan *bookmarks bar* dan tutup tab pribadi):
  - **Tab 1:** `http://192.168.26.10` (tekan `Ctrl+F5`, pastikan 6 section tampil normal).
  - **Tab 2 (opsional bila ada Wi-Fi):** `https://github.com/favianzd/mp-wsoj` (untuk cadangan bila dosen ingin melihat daftar PR atau Tags di GitHub).
- [ ] **File presentasi:** buka PPT dalam mode siap *Slide Show* di Slide 1, dan siapkan **salinan PDF** di folder lokal sebagai cadangan bila format PPT bergeser.
- [ ] **Folder bukti offline lokal:** simpan seluruh screenshot **S01–S23** di folder lokal laptop Favian (jangan hanya di Google Drive).
- [ ] **Terminal SSH** (`ssh favian@192.168.26.10`):
  - Pindah ke `/opt/weatherflow` dan jalankan `clear`.
  - **Ukuran font terminal: 16–18 pt** (cukup besar dibaca dari kursi belakang); pilih skema warna kontras tinggi sesuai pencahayaan proyektor ruangan.
  - Uji `sudo -v` satu kali sesaat sebelum giliran maju agar prompt password `sudo` tidak memakan waktu saat demo 5 menit.
- [ ] **Perhatikan jam mulai demo:** hindari menjalankan perintah manual `run_pipeline.sh` tepat di menit `59–01` karena cron berjalan di menit `00` dan memakai `flock`.

### 5.3 Rencana Cadangan (Contingency Plan)

| Skenario Gangguan | Dampak | Tindakan Cepat di Panggung |
|---|---|---|
| **VM mati / VirtualBox hang** | Browser & terminal ke `192.168.26.10` gagal | Jangan panik atau menghabiskan > 30 detik untuk reboot. Langsung buka folder lokal **screenshot S01–S23** (terutama S14, S13, S18, S07, S10, S21, S15) untuk memandu penjelasan demo; jika laptop cadangan Marvin (VM replika) siap menyala, pindahkan kabel HDMI ke laptop Marvin. |
| **API Open-Meteo mati / Wi-Fi kampus putus** | `check_network.sh` gagal di DNS/HTTPS; `git pull` gagal | **Demo tetap berjalan normal!** Dashboard diakses lewat Host-Only lokal; `run_pipeline.sh` otomatis beralih ke `sample/weather_fallback.json` (`STATUS=DEGRADED`, exit `0`); di Langkah 8 gunakan bukti lokal offline (`core.hooksPath`, `deploy.log`, `git log`, `git tag -n`, `deploy.sh`) tanpa `git pull`. Jelaskan kepada dosen bahwa situasi ini justru membuktikan ketahanan mode fallback. |
| **Proyektor resolusi rendah (1024×768)** | Tampilan sempit atau terminal cepat tergulir | Atur zoom browser ke 90% (redesign UI sudah menguji lebar 1024 px tanpa scroll horizontal); atur font terminal ke 14–16 pt dan pertahankan filter `tail -6` / `tail -3` / `-8` agar output selalu muat satu layar. |
| **Waktu demo hampir habis (menit 13:30+)** | Tidak cukup waktu menyelesaikan semua langkah | **Urutan pemangkasan aman (lewati dari atas ke bawah):**<br>1. Di Langkah 8, **lewati** eksekusi `deploy.sh` — cukup tunjukkan `tail -n 3 logs/deploy.log` dan `git tag -n`.<br>2. Di Langkah 6, **lewati** eksekusi `backup.sh` — cukup tampilkan `sudo cat logs/backup.status`.<br>3. Di akhir Langkah 7, **lewati** run pemulihan `run_pipeline.sh` — cukup tunjukkan `DEGRADED`/`fallback` lalu tutup dengan Slide 11.<br>**Wajib tetap tampil:** Langkah 1 (dashboard), Langkah 2 (run pipeline/`last_run.status`), Langkah 5 (`Permission denied`), dan inti Langkah 7 (fallback offline). |

---

## 6. Pembagian Q&A & Bank Pertanyaan (15:00–20:00)

### 6.1 Peta Penjawab per Topik

| Topik Pertanyaan | Penjawab Utama | Cadangan |
|---|---|---|
| Cek jaringan, Open-Meteo API, fallback offline (`DEGRADED` vs `FAIL`) | **Kia** | Favian |
| Access log Apache, Linux pipeline (`jq`/`sed`/`awk`/`grep`/`sort`/`uniq`), CSV, statistik, `test_data.sh` | **Kia** | Marvin |
| Render dashboard, XSS escaping, penyalinan `datasets/` | **Kia** | Favian |
| Crontab, `flock`, logging `common.sh`, `test_common.sh`, monitoring `top`/`ps` (`resource.log`) | **Marvin** | Kia |
| User `weatherflow`/`wfbackup`, hak akses `700`/`600`/`750`/`640`, Apache vhost & `Options -Indexes` | **Marvin** | Favian |
| Backup `rsync` via SSH key, keamanan `authorized_keys`, `restore.sh`, arsip `tar.gz` | **Marvin** | Favian |
| Git branching, PR & review, `.gitignore`, `pre-commit`, `post-merge`, `deploy.sh`, tag versi | **Favian** | Marvin |
| Template HTML/CSS statis tanpa JS, arsitektur integrasi, uji E2E 18 langkah & audit akhir | **Favian** | Kia |

> **Aturan Q&A:** Penjawab utama menjawab singkat dan langsung ke poin (maks. 30–40 detik per pertanyaan). Anggota cadangan hanya menambahkan jika ada detail penting yang terlewat.

### 6.2 Contoh Pertanyaan & Jawaban Singkat — **Kia (Data Engineer)**

1. **T: Apa yang terjadi jika API Open-Meteo mati saat demo atau di jam produksi?**  
   **J:** `check_network.sh` mendeteksi kegagalan di lapisan jaringan/HTTPS (exit `3`), atau `fetch_weather.sh` gagal validasi (exit `3`/`4`). `run_pipeline.sh` lalu memakai `sample/weather_fallback.json`, menandai `DATA_SOURCE=fallback` dan `STATUS=DEGRADED` dengan exit `0`. Dashboard tetap dirender dan bagian **Kesehatan pipeline** jujur menampilkan status `DEGRADED` serta sumber `fallback`.

2. **T: Apa bedanya status `DEGRADED` dan `FAIL`?**  
   **J:** `DEGRADED` berarti pipeline tetap menghasilkan dashboard tetapi data cuaca berasal dari file cadangan karena API tidak terjangkau (exit `0`). `FAIL` berarti tahap inti yang seharusnya tersedia lokal gagal — misalnya `fetch_access_log` atau `transform_weather` — sehingga keluar dengan exit `1` dan mencatat nama tahap yang gagal di `FAILED_STEP`. Dalam kedua kondisi, dashboard tetap dirender agar masalah langsung terlihat.

3. **T: Bagaimana kalian membuktikan angka statistik di CSV dan dashboard benar, bukan sekadar tampil?**  
   **J:** Kami membuat `tests/test_data.sh` (33 pemeriksaan) yang menghitung ulang setiap angka dengan cara berbeda dari script transform: `jq` membaca JSON mentah langsung, sedangkan `grep`, `cut`, `sort`, dan `uniq` membaca access log mentah langsung. Hasilnya dicocokkan dengan CSV, salinan di `/var/www/html/datasets/`, dan isi `index.html`. Saat kami uji merusak satu angka di CSV, 3 pemeriksaan langsung melaporkan `[GAGAL]`.

4. **T: Di mana saja keenam tool Linux pipeline (`grep`, `awk`, `sed`, `jq`, `sort`, `uniq`) dipakai, dan bagaimana mencegah XSS dari access log?**  
   **J:** `grep -hF` dipakai di `fetch_access_log.sh` untuk menyaring tanggal `RUN_DATE`; `jq` (`transpose | @csv`), `sed`, dan `awk` dipakai di `transform_weather.sh`; lalu `awk`, `cut`, `sort`, dan `uniq -c` dipakai di `transform_access_log.sh`. Untuk keamanan, koma di path di-encode menjadi `%2C` agar kolom CSV tidak bergeser, dan saat render HTML `render_dashboard.sh` meng-escape `&`, `<`, `>`, dan `"` menjadi entitas HTML sehingga payload seperti `<script>` hanya tampil sebagai teks.

5. **T: Kenapa di `transform_access_log.sh` memakai `awk 'NR <= 5'` bukan `head -5`, dan bagaimana jika `access.log` dirotasi di tengah hari?**  
   **J:** Semua script memakai `set -euo pipefail`. `head -5` menutup pipe lebih awal sehingga `sort` bisa menerima SIGPIPE dan menggagalkan pipeline; `awk 'NR <= 5'` membaca sampai habis tanpa memicu SIGPIPE. Untuk rotasi log, `fetch_access_log.sh` membaca `access.log.1` lebih dulu lalu `access.log`, dan semua script memakai `LC_ALL=C` agar format bulan Inggris seperti `Dec` selalu cocok dengan log Apache.

### 6.3 Contoh Pertanyaan & Jawaban Singkat — **Marvin (System Administrator)**

1. **T: Kenapa script diberi mode `700` bukan `755`, dan kenapa Apache tidak langsung membaca `data/clean/`?**  
   **J:** Dengan `755`, semua user di server bisa membaca dan mengeksekusi script. Mode `700` untuk script dan `600` untuk `lib/common.sh` milik `weatherflow` memastikan hanya user khusus pipeline yang bisa menjalankannya; admin mengakses lewat `sudo -u weatherflow` yang tercatat di `/var/log/auth.log`. Folder `data/` bermode `750`/`640` agar user Apache (`www-data`) tidak bisa melihat data mentah atau log; `render_dashboard.sh` hanya menyalin CSV bersih ke `/var/www/html/datasets/` bermode `755`/`644`, sementara Apache menutup daftar isi folder lewat `Options -Indexes`.

2. **T: Kunci SSH backup dibuat tanpa passphrase, apakah itu aman?**  
   **J:** Cron tidak bisa mengetik passphrase, jadi kunci memang harus tanpa passphrase. Risikonya kami batasi dengan empat lapis: file kunci privat bermode `600` milik `weatherflow`, akun tujuan `wfbackup` dikunci tanpa password (`usermod -p '*'`), di `/home/wfbackup/.ssh/authorized_keys` dipasang `from="127.0.0.1,::1",restrict` sehingga hanya berlaku dari mesin lokal tanpa terminal interaktif maupun port forwarding, dan `backup.sh` memakai `-o BatchMode=yes -o ConnectTimeout=10` agar langsung gagal rapi jika autentikasi bermasalah.

3. **T: Bagaimana membuktikan cron benar-benar berjalan sendiri, dan apa yang terjadi jika cron bertabrakan dengan deploy?**  
   **J:** Ada tiga bukti: `journalctl -u cron` mencatat setiap `CMD` milik `weatherflow`, `logs/cron.log` menyimpan output-nya, dan `RUN_ID` di `pipeline.log` atau `BACKUP_AT` di `backup.status` menunjukkan waktu tepat di menit jadwal (`00` dan `30`). Jika cron dan deploy berjalan bersamaan, `run_pipeline.sh` mengunci `logs/pipeline.lock` memakai `flock`: cron memakai `WF_LOCK_WAIT=0` (langsung batal dengan WARN), sedangkan deploy memakai `WF_LOCK_WAIT=120` (menunggu sampai run cron selesai).

4. **T: Kenapa pencatatan resource memakai `top -b -n 2 -d 1` (iterasi kedua), dan kenapa logging tidak cukup `echo` biasa?**  
   **J:** Saat kami uji di Debian 13 (7 Des), iterasi pertama `top` memberi angka `%Cpu(s)` yang tidak stabil, jadi `resource_snapshot` mengambil iterasi kedua berdasarkan label (`id`, `total`, `used`) plus `ps -o %cpu=,%mem=,rss=,etime=` untuk PID orkestrator. Untuk log, fungsi di `common.sh` selalu menulis format seragam `<ISO8601> [LEVEL] [run=<ID>] [<tahap>]`, sehingga seluruh jejak satu eksekusi mudah dilacak dengan `grep "run=<ID>"`, ditambah penulisan atomik (`wf_tmpfile` + `wf_commit`) agar file tidak pernah setengah jadi.

5. **T: Kenapa `backup.sh` tidak memakai `--delete`, dan kenapa `restore.sh` tidak langsung menimpa `data/`?**  
   **J:** Backup adalah salinan pengaman, bukan cermin satu arah; tanpa `--delete`, tanggal lama yang sudah diarsipkan atau terhapus di sumber tetap tersimpan di `wfbackup`. Sementara itu `restore.sh` sengaja menyalin ke folder uji `tmp/restore-<RUN_ID>` dan menolak `$WF_DATA_DIR` sebagai tujuan, lalu membandingkan dengan `diff -r`, supaya admin dapat memeriksa perbedaannya dulu tanpa risiko menimpa data live yang lebih baru.

### 6.4 Contoh Pertanyaan & Jawaban Singkat — **Favian (DevOps Engineer)**

1. **T: Bagaimana alur perubahan kode dari laptop anggota sampai memperbarui tampilan website Apache?**  
   **J:** Anggota bekerja di branch `feature/<role>-<topik>`, membuka PR ke `dev`, dan di-review minimal satu anggota lain sebelum merge. Saat siap rilis, dibuat PR `dev` → `main` dengan merge commit. Di VM integrasi (`/opt/weatherflow`), `sudo -u weatherflow git pull origin main` memicu `hooks/post-merge`. Hook memeriksa dua syarat — branch aktif `main` dan user `weatherflow` — lalu memanggil `scripts/deploy.sh`, yang menerapkan ulang permission `700`/`600`, menyalin `web/style.css` secara atomik, menjalankan ulang `run_pipeline.sh` (`WF_LOCK_WAIT=120`) untuk me-render `index.html`, dan mencatat hasilnya di `logs/deploy.log`.

2. **T: Bagaimana tim menguji seluruh sistem sebelum presentasi?**  
   **J:** Kami menjalankan 18 langkah uji end-to-end di VM integrasi sebagai user `weatherflow` pada kode yang di-deploy dari `main`, termasuk uji reboot layanan `apache2`/`cron`/`ssh`. Di luar itu ada uji otomatis `tests/test_common.sh` (19/19 lulus), `tests/test_data.sh` (33/33 lulus beserta uji perusakan), audit permission 10/10, latihan pemulihan file terhapus dari backup, serta audit akhir sistem pada 12 Des yang juga menemukan dan memperbaiki dua potensi bug di `restore.sh` (SIGPIPE) dan `render_dashboard.sh` (`ensure_dir data/clean`).

3. **T: Kenapa dashboard tidak memakai JavaScript, dan bagaimana grafik batang serta warna status bekerja?**  
   **J:** Ketentuan proyek meminta dashboard statis HTML dan CSS yang di-generate oleh Bash script (K7). Karena itu tidak ada JavaScript maupun backend dinamis: tinggi 24 batang suhu dihitung `awk` dalam rentang 10%–100% sebagai `style="height:NN%"`, warna status ditentukan CSS melalui atribut `data-status` (`OK`/`DEGRADED`/`FAIL`) dan `data-source` (`api`/`fallback`), dan pembaruan halaman otomatis memakai `<meta http-equiv="refresh" content="300">`.

4. **T: Bagaimana kalian mencegah data mentah atau script rusak masuk ke GitHub?**  
   **J:** Ada dua lapis pencegahan. Pertama, `.gitignore` mengecualikan folder runtime (`data/`, `logs/`, `backups/`, `tmp/`) dan file privat. Kedua, `hooks/pre-commit` yang diaktifkan lewat `git config core.hooksPath hooks` memeriksa seluruh file staged: menolak file runtime walaupun dipaksa `git add -f`, menolak line ending CRLF, menjalankan cek sintaks `bash -n`, serta memberi peringatan bila script belum bermode executable `100755`.

5. **T: Kenapa PR rilis `dev` → `main` wajib memakai merge commit (bukan squash), dan kenapa `git pull` tidak dijadwalkan di cron?**  
   **J:** Dengan merge commit, commit milestone dari `dev` tetap menjadi bagian riwayat `main`, sehingga annotated tag `v0.1.0`–`v1.0.0` dapat dipasang tepat pada merge commit fiturnya dan rilis berikutnya tidak konflik. Sementara itu `git pull` sengaja dijalankan manual (K27), bukan lewat cron, agar waktu deploy di VM integrasi selalu terkendali, tidak tiba-tiba menarik perubahan saat demo, dan alur deploy bisa diamati langkah demi langkah.

---

## 7. Jadwal Gladi (H6 & H7)

### H6 — Sabtu, 12 Desember 2026 (Target: 60–90 menit, setelah redesign di-deploy & tag `v1.0.0` terpasang)
1. **Verifikasi VM integrasi (15 menit):** jalankan seluruh daftar verifikasi di [`AUDIT_AKHIR.md`](../reports/AUDIT_AKHIR.md) §7, pastikan `test_common.sh` (19/19), `test_data.sh` (33/33), `backup.sh`/`restore.sh`, dan tag `v1.0.0` + 📸 S23 selesai.
2. **Finalisasi slide PPT (20 menit):** cocokkan 11 slide dengan §2, pastikan tidak ada slide yang melebihi 4 poin, pasang screenshot S01–S23 yang rapi, dan cek tampilan dashboard di resolusi proyektor (1024 px).
3. **Gladi 1 dengan stopwatch (30 menit):**
   - Latih presentasi Slide 1–10 penuh tanpa berhenti; **target 09:30–10:00**.
   - Latih Demo Langkah 1–8 + Slide 11 di VM integrasi; **target ≤ 05:00** (Langkah 1–8 ≤ 04:35, Slide 11 ≤ 0:25).
   - Catat durasi riil tiap perintah di VM dan lengkapi bagian bertanda `(cek saat gladi)` pada catatan pegangan tim.
4. **Evaluasi singkat (10 menit):** pangkas kalimat yang melebihi durasi dan pastikan transisi antar pembicara lancar.

### H7 — Minggu, 13 Desember 2026 (**Code Freeze** — tidak ada merge kode baru)
1. **Kumpul Laporan PBL (R21):** pastikan laporan lengkap 5 bagian + dokumentasi langkah kerja & koding terunggah ke link pengumpulan dari dosen paling lambat H-1 (13 Des).
2. **Gladi 2 — Simulasi Penuh 20 Menit (2× putaran, ±45 menit):**
   - **Putaran 1 (normal):** 10 menit presentasi + 5 menit demo + 5 menit Q&A (saling uji 15 pertanyaan dari §6 secara acak, termasuk pertanyaan lintas role).
   - **Putaran 2 (simulasi offline):** matikan Wi-Fi Windows, jalankan ulang Langkah 1–8 untuk memastikan tidak ada satu pun langkah demo yang macet saat offline.
3. **Finalisasi paket cadangan (10 menit):** salin PPT, versi PDF, dan folder screenshot S01–S23 ke folder lokal laptop Favian; kembalikan VM ke kondisi bersih (`STATUS=OK`, `BACKUP_STATUS=OK`, hapus `tmp/restore-*`), dan sinkronkan VM replika Marvin bila dibawa sebagai cadangan.

---

## 8. Perlu Keputusan Favian

| # | Hal yang Perlu Diputuskan | Opsi | Rekomendasi & Alasan |
|---|---|---|---|
| **1** | **Cara mendemokan Auto-Deploy saat code freeze 13 Des** (tanpa merge baru & tag `v1.0.0` sudah terpasang) | **Opsi A:** Tampilkan bukti deploy sebelumnya (`logs/deploy.log`, `git log`, `hooks/post-merge`), lalu jalankan `sudo -u weatherflow git pull origin main` (output `Already up to date.`) sambil menjelaskan alur pemicu `post-merge`.<br>**Opsi B:** Tampilkan bukti lokal yang 100% offline (`git config core.hooksPath`, `logs/deploy.log`, `git log --graph --oneline -8 origin/main`, `git tag -n`), lalu jalankan langsung `sudo -u weatherflow ./scripts/deploy.sh` (`H5_MARVIN.md` §1.1) untuk memperlihatkan alur deploy berjalan nyata (`chmod 700/600` → salin `style.css` → `run_pipeline.sh` → baris baru di `deploy.log`), sambil menjelaskan bahwa di produksi script ini dipicu otomatis oleh `hooks/post-merge`. | **Rekomendasi: Opsi B.** Tetap mematuhi code freeze (tidak ada merge/commit baru), **100% tidak bergantung pada internet ke GitHub** (`git pull` di Opsi A akan gagal bila Wi-Fi kelas mati), dan dosen tetap melihat proses deploy berjalan nyata. Jika waktu demo mepet, bagian `./scripts/deploy.sh` bisa dilewati tanpa mengganggu bukti lokal. |
| **2** | **Penempatan penyampaian Slide 11 (Kesimpulan)** terhadap pembagian waktu 10 + 5 menit | **Opsi A:** Urutan slide mengikuti R23 (`Slide 10 Demo` → `Slide 11 Kesimpulan`). Presentasi 00:00–10:00 sampai Slide 10, Demo 10:00–14:35, lalu tutup dengan Slide 11 pada 14:35–15:00 sebelum Q&A.<br>**Opsi B:** Sampaikan seluruh slide termasuk Kesimpulan di 00:00–10:00, lalu pakai penuh 10:00–15:00 untuk demo murni. | **Rekomendasi: Opsi A.** Mengikuti urutan resmi R23 (`Demo` lalu `Kesimpulan`) secara alami dan meninggalkan Slide 11 di proyektor sebagai latar yang rapi selama sesi Q&A. |
| **3** | **Operator keyboard selama Live Demo 5 menit** | **Opsi A:** Satu operator (Favian) mengetik seluruh perintah di laptop VM integrasi; masing-masing pemilik role menjadi narator untuk bagiannya.<br>**Opsi B:** Bergantian mengetik di depan laptop sesuai pemilik tahap. | **Rekomendasi: Opsi A.** Menghemat 20–30 detik waktu perpindahan dan mengurangi risiko salah ketik di keyboard yang bukan miliknya. |
| **4** | **Diagram arsitektur di Slide 4 (temuan audit A11)** | **Opsi A:** Gunakan diagram [`ARCHITECTURE.md`](../architecture/ARCHITECTURE.md) §2 yang diselaraskan dengan kode aktual (`archive_old_data.sh` sebelum `render_dashboard.sh`, serta `grep` di `fetch_access_log.sh`).<br>**Opsi B:** Tempel diagram §2 apa adanya lalu jelaskan perbedaannya secara lisan. | **Rekomendasi: Opsi A.** Mencegah ketidakkonsistenan apabila dosen mencocokkan diagram slide dengan isi `run_pipeline.sh` dan `fetch_access_log.sh` saat Q&A. |
| **5** | **VM cadangan fisik saat hari H (14 Des)** | **Opsi A:** Marvin membawa laptop dengan VM replika integrasi (sudah siap sejak H5) yang di-pull ke `v1.0.0` sebagai cadangan jika laptop Favian bermasalah.<br>**Opsi B:** Cukup laptop Favian + folder lokal screenshot S01–S23. | **Rekomendasi: Opsi A.** Tidak memerlukan setup ulang karena VM Marvin sudah menjadi replika VM integrasi sejak H5, dan memberi lapis pengaman tambahan bila VirtualBox di laptop utama terkendala. |
