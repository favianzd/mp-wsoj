# REQUIREMENT CHECKLIST — Traceability Matrix
# Mini Project Workshop Sistem Operasi dan Jaringan

Sumber ketentuan dosen (dosen: Yesta Medya Mahardhika, M.T.):

| Kode | Dokumen | Isi |
|---|---|---|
| **[PPT]** | `Mini Project_1796012351477.pptx` (5 slide) | Gambaran proyek, 5 tahap, role, laporan, jadwal presentasi |
| **[PDF]** | `Alur Kerja Mini Project.pdf` (1 halaman, diterima 3 Des 2026) | Rincian teknis 5 tahap: tool, struktur folder, SSH, rsync, tagging, jenis hook |

Kedua dokumen **sama-sama wajib**. PDF memperinci PPT dan tidak bertentangan dengannya.

Diperbarui: 12 Desember 2026 · Status proyek: **`v1.0.0` (versi demo) terpasang** setelah audit akhir, redesign UI, dan uji ulang di VM integrasi; berikutnya laporan, slide, gladi, dan presentasi

## Cara membaca dokumen ini

| Kolom | Arti |
|---|---|
| **Ketentuan Dosen** | Isi asli PPT/PDF (dikutip/diparafrase sedekat mungkin) + sumbernya. Ini **wajib**. |
| **Rencana Implementasi** | **Rekomendasi teknis** Technical Lead (rinciannya di `docs/architecture/ARCHITECTURE.md`). |
| **Role** | Pemilik tugas. Dosen tidak memetakan tugas ke role — ini kesepakatan tim. |
| **Verifikasi** | Bukti yang harus ada sebelum status boleh diubah menjadi ✅. |
| **Status** | ⬜ Belum · 🟨 Sedang dikerjakan · ✅ Terverifikasi |

Role (disepakati 2 Des 2026): **DE** = Data Engineer (**Kia**), **SA** = System Administrator (**Marvin**), **DO** = DevOps Engineer (**Favian**), **ALL** = seluruh tim.

`†` = baris yang **baru atau berubah** karena PDF (3 Des).

---

## A. Gambaran besar [PPT slide 2]

Judul wajib: **"End-to-End Automated Data Pipeline & Self-Hosted Data Portal"**.

> sistem otomatis yang menarik data dari luar (API publik) dan dalam (log Web Server), membersihkannya menggunakan Bash & Linux Pipeline, mencadangkannya secara aman, menyajikannya kembali di Web Server lokal, serta mengelola seluruh kode dan deployment-nya menggunakan Git.

Kelima tahap di bawah harus **tersambung** menjadi satu alur.

---

## B. Ketentuan teknis

### B1. Data Ingestion & Network Check — *(Jaringan & Protokol)*

| ID | Ketentuan Dosen | Rencana Implementasi | Role | Verifikasi | Status |
|---|---|---|---|---|---|
| R01 † | Bash script untuk mengecek konektivitas jaringan **(`ping`/`nc`)** [PPT, PDF] | `check_network.sh` per lapisan: gateway (`ping`), DNS (`getent hosts`), **port TCP 443 API (`nc -z`)**, HTTP (`curl`) | DE | Online → lolos; adapter VM dicabut → gagal dengan pesan lapisan yang gagal | ✅ 11 Des — uji E2E #1 (`HASIL: ONLINE`) · 📸 S01 (ONLINE dan OFFLINE) |
| R02 | Cek jaringan **sebelum** menarik data mentah [PPT, PDF] | `run_pipeline.sh` memanggil `check_network.sh` paling awal; gagal → fallback + dicatat | DE | Log menunjukkan urutan network check → fetch | ✅ 11 Des — uji E2E #2–6 · 📸 S13 (urutan network → fetch → transform → render) |
| R03 † | Menarik data mentah dari API publik **dengan `curl`/`wget`** (contoh dosen: gempa BMKG, **cuaca**, kurs) [PPT, PDF] | `fetch_weather.sh`: `curl` ke Open-Meteo (cuaca), simpan JSON mentah, validasi `jq` | DE | File JSON mentah di folder tanggal; `jq empty` sukses | ✅ 11 Des — uji E2E #2–6 (`STATUS=OK DATA_SOURCE=api`) · 📸 S02 |
| R04 | Mengambil access log dari web server lokal [PPT, PDF] | `fetch_access_log.sh`: baris hari ini dari `/var/log/apache2/access.log` | DE (akses disiapkan SA) | File log mentah per tanggal berisi baris bertanggal benar | ✅ 11 Des — uji E2E #2–6 · 📸 S03 |

### B2. Data Cleaning & Transformation — *(Pipeline & File Manipulation)*

| ID | Ketentuan Dosen | Rencana Implementasi | Role | Verifikasi | Status |
|---|---|---|---|---|---|
| R05 † | Mengolah data dengan Linux Pipeline **(`grep`, `awk`, `sed`, `jq`, `sort`, `uniq`)** [PPT, PDF] | Keenam tool dipakai: `jq`+`sed`+`awk` (cuaca), `grep`+`awk`+`sort`+`uniq` (access log) | DE | Setiap tool yang disebut dosen muncul di kode dan bisa dijelaskan | ✅ 11 Des — transform di PR #11 (Kia), uji E2E #2–6 · 📸 S04, S05 |
| R06 | Format **CSV bersih** [PPT, PDF] | `weather_hourly.csv`, `weather_summary.csv`, `access_summary.csv` (kontrak di ARCHITECTURE §6) | DE | Jumlah kolom seragam (`awk -F, '{print NF}' \| sort -u` → 1 nilai) | ✅ 11 Des — uji E2E #2–6: `test_data.sh` 33 lulus (header, 25 baris, 5 kolom) · 📸 S04 |
| R07 | **Ringkasan statistik sederhana** [PPT, PDF] | Cuaca: min/max/rata-rata suhu, total hujan, dll. Log: total request, IP unik, status code, top path | DE | Angka dicocokkan dengan perhitungan manual | ✅ 11 Des — uji E2E #2–6: `test_data.sh` menghitung ulang min/max/avg/sum dari JSON mentah dan access log mentah · 📸 S04, S05 |
| R08 † | Simpan terstruktur per tanggal: **`data/raw/YYYY-MM-DD/` dan `data/clean/YYYY-MM-DD/`** [PPT, PDF] | Persis nama folder dari dosen (sebelumnya kita memakai `processed`, sekarang diganti `clean`) | DE | `ls data/raw data/clean` menunjukkan folder per tanggal | ✅ 11 Des — uji E2E #7 · 📸 S20 |
| R25 † | **Mengarsipkan data lama (`tar`/`gzip`)** [PDF] | `archive_old_data.sh`: folder tanggal lebih tua dari N hari → `data/archive/YYYY-MM-DD.tar.gz`, cek isi arsip (`tar -tzf`), baru hapus folder asal | SA | Arsip terbentuk, isinya bisa dibaca, folder asal hilang hanya setelah arsip valid | ✅ 11 Des — uji E2E #7 + `test_data.sh` (`tar -tzf`) · 📸 S08, S20 |

### B3. Otomatisasi, Keamanan & Backup — *(Process, Permission & SSH)*

| ID | Ketentuan Dosen | Rencana Implementasi | Role | Verifikasi | Status |
|---|---|---|---|---|---|
| R09 | Pipeline otomatis dengan **cron** [PPT, PDF] | Crontab user `weatherflow`, path absolut, `flock` | SA | Ada entri log yang dibuat **oleh cron** di jam terjadwal | ✅ 11 Des — uji E2E #8 (3 run cron hari ini) · 📸 S12, S18 (run 22:00 dan 23:00) |
| R10 | **Mencatat log eksekusi** [PPT, PDF] | `logs/pipeline.log` lewat `lib/common.sh` | SA | Log berisi run sukses **dan** run gagal | ✅ 11 Des — uji E2E #9 (log run OK dan FAIL) · 📸 S13, S18 |
| R11 † | Mencatat penggunaan resource **(`ps`/`top`)** [PPT, PDF] | `resource_snapshot`: `top -b -n 2 -d 1` iterasi kedua (load, CPU, memori sistem) + `ps -o %cpu=,%mem=,rss=,etime= -p <pid pipeline>` → `logs/resource.log` | SA | Baris per run, nilai masuk akal, sumbernya `ps`/`top` | ✅ 11 Des — uji E2E #10 (baris `start`/`end`) · 📸 S19 |
| R12 † | Hak akses ketat (`chmod`/`chown`): **hanya user khusus pipeline yang bisa mengeksekusi script dan menulis ke folder data** [PPT, PDF] | Scripts `700` dan data `750`/`640`, milik `weatherflow`; anggota tim mengakses lewat `sudo -u weatherflow` | SA | Uji negatif: user biasa → `Permission denied` saat menjalankan script **dan** menulis ke `data/` | ✅ 11 Des — uji E2E #11 (2× `Permission denied` sebagai `favian`) · audit mode dan pemilik 10/10 sesuai di VM Marvin (12 Des) · 📸 S06, S07 |
| R13 † | Backup otomatis **hasil data bersih ke direktori/user lain (atau VM lain) dengan `rsync` via SSH key-based authentication** [PPT, PDF] | `backup.sh`: `rsync -az` `data/clean/` + `data/archive/` → user `wfbackup@localhost` dengan kunci SSH ed25519 (tanpa password, dibatasi di `authorized_keys`); dijadwalkan cron | SA | Backup masuk ke home `wfbackup` tanpa prompt password; restore ke folder uji lalu `diff -r` cocok | ✅ 11 Des — uji E2E #12 (`BACKUP_STATUS=OK`, restore `IDENTIK`) · latihan pemulihan di VM Marvin (12 Des): file CSV dihapus, `restore.sh` mendeteksi `BERBEDA` (1 file), file disalin kembali, `diff -r` identik · 📸 S10, S11 |
| R26 † | Komponen SSH (judul tahap 3: "Process, Permission **& SSH**") [PDF] | `openssh-server` di VM integrasi, login berbasis kunci untuk backup (R13) | SA | `ssh -o BatchMode=yes wfbackup@localhost true` sukses tanpa password | ✅ 11 Des — uji E2E #12 (rsync via SSH key, `BatchMode=yes`) · 📸 S06, S10 |

### B4. Data Serving — *(Web Server)*

| ID | Ketentuan Dosen | Rencana Implementasi | Role | Verifikasi | Status |
|---|---|---|---|---|---|
| R14 | **Apache** (PDF: "Nginx atau Apache") [PPT, PDF] | `apache2`, DocumentRoot `/var/www/html` | SA | Halaman terbuka dari browser host | ✅ 11 Des — uji E2E #13 (`/` → 200, `/datasets/` → 403) · 📸 S14 |
| R15 † | Dashboard **statis**, **HTML yang di-generate oleh Bash script**, HTML + CSS [PPT, PDF] | `render_dashboard.sh` mengisi `web/template.html`; tanpa JavaScript/backend | DO (template) + DE (render) | Halaman menampilkan data terbaru setelah pipeline jalan | ✅ 11 Des — uji E2E #14 (bagian 4 `test_data.sh` lulus) · 📸 S14 · 12 Des: dashboard hasil redesign (#26) di-deploy lewat `post-merge`, `test_data.sh` 33/33 (mode `api` dan `fallback`) |
| R27 † | Dashboard berisi **ringkasan data terbaru** [PDF] | Kartu statistik cuaca + ringkasan access log | DO + DE | Angka di dashboard = isi CSV terbaru | ✅ 11 Des — uji E2E #14 (angka dashboard = CSV) · 📸 S14 |
| R28 † | Dashboard berisi **tautan unduh dataset bersih (CSV)** [PDF] | Render menyalin CSV bersih ke `/var/www/html/datasets/YYYY-MM-DD/` dan membuat tautannya | DE (+ DO untuk tampilan) | Klik tautan → file CSV terunduh dan isinya benar | ✅ 11 Des — uji E2E #14 (tautan unduh ada) · 📸 S22 |
| R29 † | Dashboard berisi **status kesehatan pipeline** [PDF] | Panel dari `last_run.status` + `backup.status`: status, waktu run, sumber data, durasi, tahap gagal, backup terakhir | DO + DE | Paksa run gagal → panel menunjukkan FAIL dan tahap yang gagal | ✅ 11 Des — uji E2E #9 (`FAILED_STEP=fetch_access_log`) · 📸 S21 (DEGRADED dan FAIL) |

### B5. Version Control & Auto-Deploy — *(Git Advance)*

| ID | Ketentuan Dosen | Rencana Implementasi | Role | Verifikasi | Status |
|---|---|---|---|---|---|
| R16 † | Alur branching **(`main`, `dev`, fitur)** [PPT, PDF] | `main` ← `dev` ← `feature/<role>-<topik>`, merge via PR (sebelumnya `develop`, diganti `dev` sesuai dosen) | DO | Riwayat Git: branch fitur, PR, merge dari ketiga anggota | ✅ 11 Des — uji E2E #15; PR dari ketiga anggota (#1–#20), rilis `dev` → `main` dengan merge commit · 📸 S17 |
| R30 † | **`.gitignore` agar data mentah tidak ikut ter-commit** [PDF] | `.gitignore` mengecualikan `data/`, `logs/`, `backups/` + hook `pre-commit` menolak file tersebut | DO | `git check-ignore data/raw/x` cocok; commit paksa ditolak hook | ✅ 11 Des — `pre-commit` menolak file `data/` dan script ber-syntax error · 📸 S09 |
| R31 † | **Tagging versi** [PDF] | Annotated tag di `main` setiap milestone: `v0.1.0` skeleton … `v1.0.0` siap demo | DO | `git tag -n` menampilkan tag; tag ada di GitHub | ✅ 12 Des — `v0.1.0`–`v1.0.0` ada di GitHub; `v1.0.0` di merge commit rilis #28 (`0c1a214`) setelah uji VM lulus (K27) · 📸 S23 |
| R17 † | **Git hook (`post-merge` atau `post-commit`)** [PPT, PDF] | `post-merge` di VM integrasi (+ `pre-commit` untuk validasi di semua VM) | DO | `git pull` yang membawa perubahan → hook berjalan (terlihat di `logs/deploy.log`) | ✅ 11 Des — uji E2E #16 (`post-merge` berjalan saat `git pull` rilis H4 dan H5) · 📸 S15 |
| R18 † | Setiap pembaruan script di **`main`** → **pipeline otomatis dijalankan ulang** dan **memperbarui tampilan** web server [PPT, PDF] | `post-merge` (hanya di `main`) → `deploy.sh` (salin aset web) → `run_pipeline.sh` (ambil data, olah, render ulang) | DO | Ubah script/CSS → merge ke `main` → `git pull` → `pipeline.log` mencatat run baru dan tampilan berubah | ✅ 11 Des — uji E2E #17 (deploy H4 dan H5 `status=OK`, warna aksen berubah) · 📸 S15, S16 |

---

## C. Ketentuan tim & administrasi [PPT slide 3–4]

| ID | Ketentuan Dosen | Rencana | Role | Verifikasi | Status |
|---|---|---|---|---|---|
| R19 | Tim **3 mahasiswa**: **Data Engineer, SysAdmin, DevOps** | Dicatat di `TEAM_RESPONSIBILITIES.md` | ALL | Setiap ketentuan teknis punya pemilik | ✅ (2 Des; R25–R31 dipetakan 3 Des) |
| R20 | **Laporan PBL**: Latar Belakang, Tujuan, Manfaat, Dokumentasi hasil (**langkah kerja dan koding**), Kesimpulan | Kumpulkan bukti sejak awal tiap fase | ALL | Laporan memuat kelima bagian | ⬜ |
| R21 | Laporan dikumpulkan **H-1 sebelum demo** via link Drive (slide 3) | Target 12 Des, paling lambat **13 Desember 2026** | ALL | File terunggah | ⬜ |
| R22 | Presentasi **Senin, 14 Desember 2026, 08.00** | Demo di laptop integrasi, fallback siap | ALL | — | ⬜ |
| R23 | PPT demo: Latar Belakang, Tujuan, Manfaat, **Demo**, Kesimpulan | Slide arsitektur boleh ditambahkan (rekomendasi) | ALL | Slide memuat kelima bagian | ⬜ |
| R24 | **Presentasi 10 menit, Demo 5 menit, QnA 5 menit** | Skrip demo 5 menit yang dilatih | ALL | Gladi dengan stopwatch | ⬜ |

(Nomor R25–R31 ditambahkan 3 Des; nomor lama tidak diubah agar referensi di dokumen lain tetap berlaku.)

---

## D. Ambiguitas

| # | Teks dosen | Ambiguitas | Sikap | Status |
|---|---|---|---|---|
| A1 | "mengambil akses log dari web server local" | Web server yang mana? | Apache yang sama dengan portal | Tetap |
| A2 | "pipelining otomatis untuk update tampilan" | Deploy kode atau data ter-update? | — | **Terjawab oleh PDF**: hook di `main` menjalankan ulang pipeline (R18) |
| A3 | "ada git hook" | Jenis hook? | — | **Terjawab oleh PDF**: `post-merge` atau `post-commit` (R17) |
| A4 | "HTML dan CSS" | JavaScript boleh? | Hindari JS | Tetap; PDF menegaskan "dashboard statis" |
| A5 | "ringkasan statistik sederhana" | API saja atau juga log? | Keduanya | Tetap |
| A6 | "mengatur hak akses" | Objek mana? | — | **Diperjelas PDF**: eksekusi script & tulis ke folder data hanya user pipeline (R12) |
| A7 | Tugas per role | Tidak dirinci dosen | Pemetaan tim di `TEAM_RESPONSIBILITIES.md` | Tetap |
| A8 | "mencadangkannya secara aman" | Seberapa aman? | — | **Diperjelas PDF**: `rsync` via SSH key ke direktori/user/VM lain (R13) |
| A9 † | "mengarsipkan data lama" | Berapa lama dianggap "lama"? Raw saja atau juga clean? | Folder raw **dan** clean yang lebih tua dari N hari (config, default 3) diarsipkan per tanggal. Script menerima argumen hari agar bisa didemokan | Baru |
| A10 † | "direktori/user lain (atau VM lain)" | Tujuan backup | User lain (`wfbackup`) di VM yang sama → demo tidak bergantung pada VM kedua. VM lain jadi pengembangan opsional | Baru |

---

## E. Hal yang BUKAN ketentuan dosen

- Nama "WeatherFlow" → disetujui 12 Des (K2).
- Open-Meteo → pilihan tim (dosen hanya memberi contoh "cuaca").
- Info server (uptime/load/disk) di dashboard → rekomendasi. **Status kesehatan pipeline sekarang wajib** (R29).
- Data fallback → rekomendasi keandalan demo.
- Pull Request di GitHub → rekomendasi cara merge.
- Hook `pre-commit` → rekomendasi tambahan (dosen mewajibkan `post-merge`/`post-commit`).
- Dokumen `TROUBLESHOOTING.md` dan `PERSONAL_LEARNING_NOTES.md` (gitignored), dll → standar kerja tim (dibuat 12 Des 2026).
