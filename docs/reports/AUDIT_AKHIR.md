# Laporan Audit Akhir Sistem — WeatherFlow

- **Tanggal audit:** 12 Desember 2026
- **Branch / baseline:** `dev` @ `3a6b59e` (PR #22); perbaikan dikerjakan di `feature/do-audit-akhir`
- **Verdict:** **SIAP DENGAN CATATAN**

## 1. Ringkasan

Seluruh komponen teknis pipeline **WeatherFlow** (ingestion + cek jaringan, cleaning & transformasi CSV/statistik, arsip `tar.gz`, cron, logging eksekusi & resource `top`/`ps`, hak akses `700`/`600`/`750`/`640`, backup & restore `rsync` via SSH key, dashboard HTML+CSS statis tanpa JavaScript di Apache2, `.gitignore`, branching, serta git hooks `pre-commit` dan `post-merge` + auto-deploy) telah terimplementasi secara nyata dan konsisten dengan kontrak integrasi di `docs/architecture/ARCHITECTURE.md`. Tidak ditemukan temuan **Kritis**, kebocoran secret/kredensial, file runtime yang ter-commit, syntax error Bash, CRLF, maupun mode executable yang salah.

Verdict ditetapkan **SIAP DENGAN CATATAN** karena:
1. Ditemukan **2 bug tingkat Sedang** pada script (`scripts/restore.sh` rentan SIGPIPE di bawah `pipefail` dan `scripts/render_dashboard.sh` belum memastikan `$WF_DATA_DIR/clean` ada sebelum `rsync`) — keduanya **sudah diperbaiki** di commit `3fae879`, namun wajib diverifikasi ulang di VM Debian integrasi.
2. Ditemukan ketidaksinkronan dokumentasi (status basi di `README.md`, `IMPLEMENTATION_ROADMAP.md`, `PROJECT_CONTEXT.md`, kontradiksi URL & item terbuka di `ARCHITECTURE.md`, perintah `top` di `REQUIREMENT_CHECKLIST.md`, rujukan bagian di `TEAM_RESPONSIBILITIES.md` dan `FASE2_SETUP_VM.md`) — seluruhnya **sudah diperbaiki** di commit `1fcd4ab`.
3. Tugas pra-presentasi yang memang terjadwal setelah audit ini masih tersisa: redesign UI (`web/template.html` & `web/style.css`), rilis `dev` → `main` + pemasangan tag `v1.0.0` (R31, K27) beserta 📸 S23, laporan PBL & PPT presentasi (R20–R24), serta dokumen standar tim `TROUBLESHOOTING.md` dan `PERSONAL_LEARNING_NOTES.md` (`CLAUDE.md §10`).

| Tingkat | Total | Diperbaiki | Tidak diubah |
|---|---:|---:|---:|
| Kritis | 0 | 0 | 0 |
| Sedang | 8 | 7 | 1 |
| Minor | 9 | 2 | 7 |
| **Jumlah** | **17** | **9** | **8** |

---

## 2. Lingkup & Metode

### Yang diaudit di host (Windows + Git Bash `bash 5.3.15`)
1. **Ketertelusuran ketentuan dosen:** pencocokan seluruh R01–R31 di `REQUIREMENT_CHECKLIST.md` terhadap dokumen sumber asli `Mini Project_1796012351477.pptx` (5 slide) dan `Alur Kerja Mini Project.pdf` (1 halaman), implementasi aktual di repo, serta catatan bukti uji H2–H5.
2. **Konsistensi kontrak integrasi:** verifikasi `docs/architecture/ARCHITECTURE.md` terhadap `config/weatherflow.conf`, `config/weatherflow.cron`, `config/apache/weatherflow.conf`, seluruh `scripts/**/*.sh`, `hooks/*`, `web/template.html`, `web/style.css`, dan `tests/*.sh` (termasuk kecocokan 19 placeholder `{{...}}` dan 5 blok `<!-- BLOCK:... -->`).
3. **Kualitas script Bash:** `bash -n` pada 19 file (13 script `scripts/`, 3 script `tests/`, 2 hook `hooks/`, dan `config/weatherflow.conf`), pemeriksaan `set -euo pipefail`, kode exit, quoting variabel, trap cleanup file sementara, line ending LF pada seluruh 52 file tracked, serta mode executable di Git (`git ls-files -s`).
4. **Uji yang berjalan di host:** `tests/test_common.sh`, `tests/test_data.sh`, `tests/preview_template.sh`, uji terisolasi di direktori temporer untuk `fetch_access_log.sh`, `transform_access_log.sh`, dan `archive_old_data.sh` memakai `sample/access_sample.log`, serta reproduksi bug SIGPIPE `pipefail` + `head`.
5. **Keamanan & kebersihan repo:** pemeriksaan `git ls-files`, `git check-ignore`, pola secret/private key/token/password/email/link pengumpulan Drive pada seluruh file tracked.
6. **Dokumentasi & kesiapan demo:** pemeriksaan seluruh link relatif markdown di semua `.md`, status proyek, angka hasil uji, validitas JSON `sample/weather_fallback.json`, jalur fallback offline di `run_pipeline.sh`, dan atribusi Open-Meteo (CC BY 4.0) di dashboard.

### Yang tidak dapat diverifikasi di host (dan alasannya)
- **VM Debian 13 integrasi (`192.168.26.10`) tidak terjangkau** dari lingkungan audit ini.
- **Perintah Linux yang tidak tersedia di Git Bash Windows:** `jq`, `rsync`, `flock`, `nc`, `ip`, `getent`, `top`, `uptime`, `apache2`, `cron`, `systemctl`, dan `ps` versi `procps` (sehingga `check_network.sh`, `fetch_weather.sh`, `transform_weather.sh`, `render_dashboard.sh`, `run_pipeline.sh`, `backup.sh`, `restore.sh`, serta bagian `resource_snapshot` tidak dapat dijalankan end-to-end di host).
- **Hak akses POSIX (`chmod 700`/`600`/`750`/`640`, `umask 027`, kepemilikan `weatherflow`/`wfbackup`/`www-data`):** filesystem NTFS pada Windows tidak menerapkan bit permission POSIX sebagaimana Linux.
- **Script administrasi & deploy (`setup_system.sh`, `deploy.sh`, `backup.sh`, `restore.sh`):** sengaja tidak dijalankan di host karena menyentuh path sistem (`/opt`, `/var/www`, `/etc`, `sudo`, `systemctl`, SSH).

---

## 3. Tabel Ketertelusuran Requirement (R01–R31)

| Kode | Ketentuan singkat (PPT/PDF) | File implementasi | Bukti | Status audit |
|---|---|---|---|---|
| R01 | Bash script cek konektivitas jaringan (`ping`/`nc`) | `scripts/check_network.sh` (`ip`, `ping`, `getent`, `nc -z`, `curl`) | E2E #1 (`HASIL: ONLINE`), 📸 S01; `bash -n` OK | **OK** |
| R02 | Cek jaringan sebelum menarik data mentah | `scripts/run_pipeline.sh:73` (`check_network.sh` sebelum `fetch_weather.sh`) | E2E #2–6, 📸 S13 | **OK** |
| R03 | Tarik data API publik dengan `curl`/`wget` | `scripts/fetch_weather.sh` (`curl` ke Open-Meteo + validasi `jq`) | E2E #2–6 (`DATA_SOURCE=api`), 📸 S02 | **OK** |
| R04 | Ambil access log dari web server lokal | `scripts/fetch_access_log.sh` (`access.log.1` + `access.log`) | E2E #2–6, 📸 S03; uji host pada `sample/access_sample.log` (17 baris) lulus | **OK** |
| R05 | Pengolahan dengan Linux Pipeline (`grep`, `awk`, `sed`, `jq`, `sort`, `uniq`) | `scripts/fetch_access_log.sh` (`grep`), `scripts/transform_weather.sh` (`jq`, `sed`, `awk`), `scripts/transform_access_log.sh` (`awk`, `cut`, `sort`, `uniq`) | PR #11, E2E #2–6, 📸 S04–S05; keenam tool ada di kode (lihat catatan A11 soal letak `grep`) | **OK** |
| R06 | Output format CSV bersih | `scripts/transform_weather.sh` (`weather_hourly.csv`, `weather_summary.csv`), `scripts/transform_access_log.sh` (`access_summary.csv`) | `test_data.sh` 33 lulus di VM, 📸 S04; uji host `access_summary.csv` valid | **OK** |
| R07 | Ringkasan statistik sederhana | `scripts/transform_weather.sh:78-90`, `scripts/transform_access_log.sh:42-54` | `test_data.sh` menghitung ulang dari data mentah (33 lulus), 📸 S04–S05 | **OK** |
| R08 | Simpan terstruktur `data/raw/YYYY-MM-DD/` dan `data/clean/YYYY-MM-DD/` | `scripts/fetch_weather.sh:20`, `scripts/fetch_access_log.sh:36`, `scripts/transform_weather.sh:41`, `scripts/transform_access_log.sh:18` | E2E #7, `test_data.sh` bagian 5, 📸 S20 | **OK** |
| R09 | Pipeline otomatis dengan `cron` | `config/weatherflow.cron` (`0 * * * * run_pipeline.sh`, `30 */6 * * * backup.sh`) | E2E #8, run cron otomatis VM Marvin 22:00 & 23:00, 📸 S12, S18 | **OK** |
| R10 | Mencatat log eksekusi | `scripts/lib/common.sh:43-55` (`logs/pipeline.log`) | E2E #9 (OK & FAIL), `test_common.sh` lulus bagian log di host & VM, 📸 S13, S18 | **OK** |
| R11 | Mencatat penggunaan resource (`ps`/`top`) | `scripts/lib/common.sh:131-191` (`top -b -n 2 -d 1` iterasi ke-2 + `ps`) | E2E #10, `test_common.sh` 19/19 di VM, 📸 S19; deskripsi `top` di checklist diperbaiki (A05) | **OK** |
| R12 | Hak akses ketat (`chmod`/`chown`): hanya user pipeline bisa eksekusi script & tulis `data/` | `scripts/admin/setup_system.sh:95-112`, `scripts/deploy.sh:34-38`, `scripts/lib/common.sh:33` (`umask 027`) | E2E #11 (2× `Permission denied`), audit permission 10/10 di VM Marvin (12 Des), 📸 S06–S07 | **OK** |
| R13 | Backup otomatis data bersih ke user/dir/VM lain dengan `rsync` via SSH key | `scripts/backup.sh`, `scripts/restore.sh`, `scripts/admin/setup_system.sh:115-157`, `config/weatherflow.cron:20` | E2E #12 (`BACKUP_STATUS=OK`, `IDENTIK`), latihan pemulihan VM Marvin (12 Des), 📸 S10–S11; perbaikan SIGPIPE di `restore.sh` (A01) perlu diuji ulang di VM | **Catatan** |
| R14 | Web server Apache menyajikan portal | `config/apache/weatherflow.conf` (`DocumentRoot /var/www/html`, `Options -Indexes`) | E2E #13 (`/` → 200, `/datasets/` → 403), Fase 2 §H, 📸 S14 | **OK** |
| R15 | Dashboard statis HTML+CSS di-generate Bash (tanpa JS) | `web/template.html`, `web/style.css`, `scripts/render_dashboard.sh` | E2E #14, `preview_template.sh` lulus di host, 0 JS; perbaikan `ensure_dir` (A02) perlu diuji ulang di VM | **Catatan** |
| R16 | Alur branching (`main`, `dev`, fitur) | `.git` + GitHub ruleset (`docs/git/GIT_WORKFLOW.md`) | Riwayat Git: `main`, `dev`, branch `feature/de-*`, `feature/sa-*`, `feature/do-*`, PR #1–#22, 📸 S17 | **OK** |
| R17 | Git hook (`post-merge` atau `post-commit`) | `hooks/post-merge` (+ `hooks/pre-commit`) | E2E #16 (`post-merge` berjalan di H4 & H5), `pre-commit` aktif & lulus di host, 📸 S15 | **OK** |
| R18 | Update script di `main` → pipeline otomatis jalan ulang & perbarui web | `hooks/post-merge` → `scripts/deploy.sh` → `scripts/run_pipeline.sh` → `scripts/render_dashboard.sh` | E2E #17 (deploy H4 & H5 `status=OK`, perubahan CSS aksen teal), 📸 S15–S16 | **OK** |
| R19 | Tim 3 mahasiswa (DE, SA, DO) | `TEAM_RESPONSIBILITIES.md`, `docs/architecture/ARCHITECTURE.md` §0 | Role disepakati 2 Des (Kia=DE, Marvin=SA, Favian=DO), PR dari ketiga anggota | **OK** |
| R20 | Laporan PBL (5 bagian wajib + langkah kerja & koding) | Belum dibuat (jadwal H6, 12 Des) | Daftar 23 screenshot (📸 S01–S22 tersedia, S23 menyusul) di `RENCANA_KERJA.md` §8 | **Catatan** |
| R21 | Pengumpulan laporan H-1 sebelum demo (paling lambat 13 Des) | Belum diunggah | Target 12–13 Des (PPT slide 3) | **Catatan** |
| R22 | Presentasi Senin, 14 Desember 2026, 08.00 | Jadwal presentasi | Belum berlangsung | **Catatan** |
| R23 | PPT demo (Latar Belakang, Tujuan, Manfaat, Demo, Kesimpulan) | Belum dibuat (jadwal H6) | Belum tersedia | **Catatan** |
| R24 | Presentasi 10 menit, Demo 5 menit, QnA 5 menit | Belum gladi (jadwal H6–H7) | Belum dilaksanakan | **Catatan** |
| R25 | Mengarsipkan data lama (`tar`/`gzip`) | `scripts/archive_old_data.sh` | E2E #7, `test_data.sh` (`tar -tzf`), 📸 S08, S20; uji host di folder temp lulus (arsip valid & folder asal terhapus) | **OK** |
| R26 | Komponen SSH (Process, Permission & SSH) | `scripts/admin/setup_system.sh:49,115-157`, `scripts/backup.sh` (`BatchMode=yes`, `from=127.0.0.1,::1,restrict`) | E2E #12, 📸 S06, S10 | **OK** |
| R27 | Dashboard berisi ringkasan data terbaru | `web/template.html:36-97`, `scripts/render_dashboard.sh:72-136` | E2E #14 (`test_data.sh` cocokkan nilai CSV vs HTML), 📸 S14 | **OK** |
| R28 | Dashboard berisi tautan unduh dataset bersih (CSV) | `scripts/render_dashboard.sh:61,139-150`, `web/template.html:121-128` | E2E #14 (`datasets/` identik `data/clean/`), 📸 S22 | **OK** |
| R29 | Dashboard berisi status kesehatan pipeline | `web/template.html:100-110`, `scripts/render_dashboard.sh:65-80,94-95`, `scripts/run_pipeline.sh:60-69,104-108` | E2E #9 (`FAILED_STEP=fetch_access_log`), 📸 S21 (`DEGRADED` & `FAIL`) | **OK** |
| R30 | `.gitignore` agar data mentah tidak ter-commit | `.gitignore:3-7` + `hooks/pre-commit:33-38` | `git ls-files` bersih dari `data/`, `logs/`, `backups/`, `tmp/`; `git check-ignore` cocok; 📸 S09 | **OK** |
| R31 | Tagging versi | Annotated tags di Git (`v0.1.0`–`v0.5.0`) | `git tag -n` menampilkan `v0.1.0`–`v0.5.0`; `v1.0.0` belum dipasang (menunggu audit & redesign, K27) + 📸 S23 menyusul | **Catatan** |

---

## 4. Temuan Audit

| ID | Tingkat | Lokasi (`file:baris`) | Deskripsi | Bukti | Tindakan |
|---|---|---|---|---|---|
| A01 | **Sedang** | `scripts/restore.sh:14,36` | `printf '%s\n' "$diff_out" \| head -10` di bawah `set -euo pipefail` dapat gagal dengan exit `141` (SIGPIPE) saat output `diff -r` melebihi buffer pipe, sehingga script terhenti sebelum memeriksa `archive` dan mencetak `RESTORE_DIR`. Pola yang sama sebelumnya sudah dihindari di `scripts/transform_access_log.sh:50-53`. | Reproduksi di Git Bash (`set -euo pipefail; printf '%s\n' "$(seq 1 50000)" \| head -10`) menghasilkan exit `141`; dengan `awk 'NR <= 10'` menghasilkan exit `0`. | **Diperbaiki di commit `3fae879`** (tambah `awk` di `require_cmd`, ganti `head -10` → `awk 'NR <= 10'`). |
| A02 | **Sedang** | `scripts/render_dashboard.sh:57-62` | `rsync` membaca `"$WF_DATA_DIR/clean/"` tanpa memanggil `ensure_dir "$WF_DATA_DIR/clean"` lebih dulu. Jika `run_pipeline.sh` gagal di tahap awal (`fetch_weather` tanpa fallback) pada direktori kerja baru di mana `data/clean` belum ada, `render_dashboard.sh` ikut gagal (exit 5) dan panel kesehatan `FAIL` gagal dirender (melanggar K26). | `scripts/render_dashboard.sh:57-61` hanya memanggil `ensure_dir` untuk `$WF_WEB_ROOT` dan `$WF_WEB_ROOT/datasets`; bandingkan dengan `scripts/backup.sh:38` yang sudah memanggil `ensure_dir "$WF_DATA_DIR/clean"`. | **Diperbaiki di commit `3fae879`** (tambah `ensure_dir "$WF_DATA_DIR/clean"` sebelum `rsync`). |
| A03 | **Sedang** | `README.md:13` | Status proyek masih tertulis `tahap persiapan — kode pipeline belum ditulis`, bertentangan langsung dengan kondisi aktual repo pasca-H5. | `README.md:13` vs 18 script + 2 hook yang sudah ter-commit dan `REQUIREMENT_CHECKLIST.md:13`. | **Diperbaiki di commit `1fcd4ab`** (perbarui status ke kondisi aktual 12 Des). |
| A04 | **Sedang** | `docs/architecture/ARCHITECTURE.md:3,81,101,118,499,501` | Beberapa bagian bertentangan dengan keputusan yang sudah disetujui di dokumen yang sama: (1) diagram §2 baris 81 masih menulis `http://localhost:8080`, bertentangan dengan K21/§9 (`http://192.168.26.10`); (2) §11 masih membiarkan belum tercentang keputusan `git pull` (sudah diputuskan manual di K27) dan uji API/`top` di VM Debian (sudah terverifikasi 7 Des); (3) header tanggal masih 3 Des dan baris 101/118 menyisakan label parsial `✔ draf`/`✔ dibuat`. | Kontradiksi internal antara baris 81 vs 47/467, baris 499 vs 53/457, dan baris 501 vs 246/282. | **Diperbaiki di commit `1fcd4ab`** (diff minimal pada baris 3, 81, 101, 118, 499, 501; isi K01–K27 tidak diubah). |
| A05 | **Sedang** | `REQUIREMENT_CHECKLIST.md:68` | Rencana implementasi R11 masih mencatat `top -b -n 1`, padahal sejak temuan 7 Des (K18) implementasi memakai `top -b -n 2 -d 1` (iterasi kedua) agar pembacaan `%Cpu(s)` stabil. | `REQUIREMENT_CHECKLIST.md:68` vs `scripts/lib/common.sh:139` dan `ARCHITECTURE.md:44,243`. | **Diperbaiki di commit `1fcd4ab`** (perbarui ke `top -b -n 2 -d 1` iterasi kedua + opsi `ps` tanpa header). |
| A06 | **Sedang** | `IMPLEMENTATION_ROADMAP.md:6` | Status fase masih menyatakan `Current phase: Phase 3 onward ... Phase 2 completed`, padahal Fase 0–8 (termasuk uji E2E 18/18) selesai pada 11 Des. | `IMPLEMENTATION_ROADMAP.md:6` vs `REQUIREMENT_CHECKLIST.md:13` dan `docs/plan/RENCANA_KERJA.md:60-65`. | **Diperbaiki di commit `1fcd4ab`** (perbarui status ke Fase 9). |
| A07 | **Sedang** | `PROJECT_CONTEXT.md:13,289,295` | Kontradiksi internal & status basi: baris 13 menyebut dataset belum dikonfirmasi (padahal baris 289 menyebut `Confirmed 2 Dec 2026: Open-Meteo, Surabaya`); baris 289 masih meminta uji ulang dari VM Debian (sudah lulus 7 & 11 Des); baris 295 masih `Pending` untuk `git pull` cron (sudah diputuskan manual di K27). | `PROJECT_CONTEXT.md:13,289,295` vs `ARCHITECTURE.md:53,457` dan `docs/guides/FASE2_SETUP_VM.md:269`. | **Diperbaiki di commit `1fcd4ab`** (diff minimal pada baris 13, 289, 295). |
| A08 | **Sedang** | Root repo (`CLAUDE.md` §10) | Dua dokumen wajib standar kerja tim menurut `CLAUDE.md` §10 belum dibuat: `TROUBLESHOOTING.md` (juga disebut di `IMPLEMENTATION_ROADMAP.md:338`) dan `PERSONAL_LEARNING_NOTES.md` (gitignored, untuk persiapan Q&A pribadi). | `git ls-files` dan pengecekan direktori utama; hanya 5 dari 7 dokumen `CLAUDE.md` §10 yang ada. | **Tidak diubah** — sesuai batas tugas audit (jangan membuat kedua dokumen ini; dilaporkan untuk disiapkan di H6–H7). |
| A09 | **Minor** | `TEAM_RESPONSIBILITIES.md:3,60` | Baris 3 merujuk `ARCHITECTURE.md §3 dan §9`, padahal tabel ringkasan komponen per pemilik ada di `§10` (`§9` adalah Lingkungan integrasi). Baris 60 masih menyebut `port forwarding`, bertentangan dengan K21 (Host-Only `192.168.26.10`). | `TEAM_RESPONSIBILITIES.md:3,60` vs `ARCHITECTURE.md:47,461,474`. | **Diperbaiki di commit `1fcd4ab`** (`§9` → `§10` di baris 3; selaraskan ke Host-Only K21 di baris 60). |
| A10 | **Minor** | `docs/guides/FASE2_SETUP_VM.md:5` | Rujukan `tabel §10` tidak ada di dokumen; bagian tabel checkpoint adalah `## H. Checkpoint — hasil per VM` (`§H`, sebagaimana dirujuk pada baris 119). | `docs/guides/FASE2_SETUP_VM.md:5,119,259`. | **Diperbaiki di commit `1fcd4ab`** (`§10` → `§H`). |
| A11 | **Minor** | `docs/architecture/ARCHITECTURE.md:73-79` | Diagram §2 menulis urutan `render_dashboard` (6) sebelum `archive_old_data` (7) dan mencantumkan `grep` pada `transform_access_log.sh`. Di kode aktual (`scripts/run_pipeline.sh:71-108`), `archive_old_data.sh` jalan **sebelum** `render_dashboard.sh` (lebih tepat agar tanggal terarsip langsung hilang dari web), dan `grep` dipakai di `scripts/fetch_access_log.sh:44` (sedangkan `transform_access_log.sh` memakai `awk\|cut\|sort\|uniq`). | Perbandingan `ARCHITECTURE.md:73-79` vs `scripts/run_pipeline.sh:71-108`, `scripts/fetch_access_log.sh:44`, `scripts/transform_access_log.sh:13`. | **Tidak diubah** — diagram bersifat konseptual dan perilaku kode sudah tepat; dicatat agar tim akurat saat Q&A dan masuk "Perlu keputusan". |
| A12 | **Minor** | `scripts/restore.sh:17-20` | Penolakan tujuan restore hanya memeriksa `$dest != $live` (`$WF_DATA_DIR`), belum menolak subdirektori di dalamnya (misalnya `$WF_DATA_DIR/clean`), dan `ensure_dir "$dest"` dieksekusi sebelum pengecekan. | `scripts/restore.sh:17-20`. | **Tidak diubah** — bukan bug pada penggunaan standar sesuai K26; dicatat di "Perlu keputusan". |
| A13 | **Minor** | `scripts/backup.sh:49`, `scripts/restore.sh:24` | `$BACKUP_SSH_KEY` tidak dikutip di dalam argumen `-e "ssh -i $BACKUP_SSH_KEY ..."`. Jika path kunci suatu saat mengandung spasi, argumen akan terpecah. | `scripts/backup.sh:49`, `scripts/restore.sh:24`. | **Tidak diubah** — path default di Debian (`/home/weatherflow/.ssh/wf_backup_ed25519`) tidak mengandung spasi; perbaikan defensif di luar diff minimal. |
| A14 | **Minor** | `scripts/check_network.sh:65`, `scripts/admin/setup_system.sh:15` | (1) `check_network.sh` membangun `probe_url` dari `$API_HOST`, sehingga override `API_BASE_URL` saja (K24) tidak memengaruhi probe; (2) `setup_system.sh:15` belum memasukkan `BACKUP_SSH_HOST` pada daftar `unset`. | `scripts/check_network.sh:65`, `scripts/admin/setup_system.sh:15`, `config/weatherflow.conf:20-21,34`. | **Tidak diubah** — demo offline memakai `API_HOST=offline.invalid` dan `sudo` standar Debian memakai `env_reset`; dicatat sebagai catatan defensif. |
| A15 | **Minor** | `web/style.css:13,88` | Pasca-PR #18 (aksen teal `#0f766e`), `.bar-fill:hover` masih memakai warna biru lama (`#1d4ed8`) dan variabel `--accent-soft: #dbeafe` tidak terpakai. | `web/style.css:12-13,88`. | **Tidak diubah** — `web/style.css` dilarang diubah pada audit ini; akan ditangani di PR redesign UI. |
| A16 | **Minor** | `README.md:1`, `ARCHITECTURE.md:28,500`, `PROJECT_CONTEXT.md:6,290`, `REQUIREMENT_CHECKLIST.md:129` | Nama proyek "WeatherFlow" masih berstatus **Provisional** (K2) di dokumen, meski sudah dipakai konsisten di seluruh path, config, script, dan dashboard. | `ARCHITECTURE.md:28,500` (K2). | **Tidak diubah** — merupakan keputusan tim (K2); masuk bagian "Perlu keputusan". |
| A17 | **Minor** | `REQUIREMENT_CHECKLIST.md:89`, Git tags & `origin/main` | Tag `v1.0.0` (R31) belum dipasang, dan `origin/dev` berada 2 PR dokumentasi (#21, #22) di depan `origin/main` (`4b17148`). | `git tag -n` (`v0.1.0`–`v0.5.0`) dan `git log --oneline origin/main..origin/dev`. | **Tidak diubah** — sesuai K27 dan batas tugas (tidak membuat tag/merge); masuk daftar verifikasi sebelum demo. |

---

## 5. Hasil Uji yang Dijalankan di Host

### 5.1 Cek syntax (`bash -n`), line ending LF, dan mode Git
- **Perintah:** `bash -n` pada 19 file (`hooks/pre-commit`, `hooks/post-merge`, `config/weatherflow.conf`, 13 file `scripts/**/*.sh`, 3 file `tests/*.sh`); cek byte `0x0D` (CR) pada seluruh 52 file tracked; `git ls-files -s scripts hooks tests`.
- **Hasil:**
  - `bash -n`: **19/19 OK** (0 syntax error), diuji ulang juga setelah commit `3fae879`.
  - Line ending: **0 file CRLF** di seluruh file tracked (semua LF).
  - Mode Git: seluruh 12 script eksekusi di `scripts/`, 2 file di `hooks/`, dan 3 file di `tests/` bermode **`100755`**; `scripts/lib/common.sh` bermode **`100644`** (sesuai K25).
  - Keamanan & `.gitignore`: `git ls-files` tidak memuat `data/`, `logs/`, `backups/`, `tmp/`, `*.pptx`, `Alur Kerja Mini Project.pdf`, `CLAUDE.md`, maupun secret/private key/link Google Drive; `git check-ignore` cocok untuk seluruh pola runtime dan dokumen privat.
  - Link relatif markdown: **0 link rusak** di seluruh file `.md` (termasuk `docs/guides/H*_*.md`).
  - Validasi `sample/weather_fallback.json`: JSON valid, `lat=-7.2759223`, `lon=112.785774`, `tz=Asia/Jakarta`, tepat **24 jam** (`2026-12-08T00:00`–`23:00`), 4 variabel array masing-masing 24 elemen, **0 nilai `null`**.
  - Validasi `web/template.html` vs `scripts/render_dashboard.sh` vs `tests/preview_template.sh`: **19/19 placeholder** dan **5/5 blok** cocok persis, **0 JavaScript**, atribusi Open-Meteo (CC BY 4.0) hadir di footer (`web/template.html:134-135`).

### 5.2 `bash tests/test_common.sh`
- **Hasil:** `15 lulus, 4 gagal` (exit code `1`).
- **Ringkasan output:**
  - Lulus: pembuatan & format `pipeline.log`, level WARN, seluruh 5 uji kode exit (`require_cmd`, `die`, trap ERR), pembuatan folder & exit 5 pada `/proc/...`, penulisan atomik & pembersihan `.tmp`, pembuatan header `resource.log` (1 kali).
  - Gagal (seluruhnya **karena keterbatasan lingkungan Windows/Git Bash**, bukan bug script):
    - 3 uji permission (`pipeline.log ber-permission 640`, `folder baru ber-permission 750`, `file tujuan ber-permission 640`): NTFS/Git Bash tidak menerapkan `umask 027` / `chmod 640`/`750`.
    - 1 uji resource (`baris start dan end berisi 11 kolom tanpa kolom kosong`): `top` tidak tersedia di Git Bash dan `ps` MSYS2 tidak mendukung flag `procps` `-o %cpu=,%mem=,rss=,etime=` → log mencatat WARN sesuai desain fallback dan menulis kolom kosong.
  - Catatan: di VM Debian 13 (Marvin, H2 PR #4), `tests/test_common.sh` sudah lulus **19/19**.

### 5.3 `bash tests/test_data.sh`
- **Hasil:** `2 lulus, 7 gagal` (exit code `1`).
- **Ringkasan output:**
  - Lulus: `nama folder raw/ dan clean/ berformat YYYY-MM-DD`, `semua arsip .tar.gz bisa dibaca (tar -tzf)`.
  - Gagal (seluruhnya **karena lingkungan host Windows**, bukan bug script): default `$WF_DATA_DIR=/opt/weatherflow/data` dan `$WF_WEB_ROOT=/var/www/html` tidak ada di host Windows, serta `jq` tidak terpasang sehingga pipeline tidak dapat dijalankan di host.
  - Catatan: di VM Debian 13 (Kia & Favian, H5 PR #19 + E2E), `tests/test_data.sh` sudah lulus **33/33** (termasuk uji perusakan 30 lulus / 3 gagal).

### 5.4 Uji komponen yang dapat dijalankan di host (direktori temporer)
- **`./tests/preview_template.sh "$tmpd/preview"`:** `preview: OK -> .../index.html` (`11206` byte, 0 placeholder/blok tersisa, exit `0`).
- **`fetch_access_log.sh` + `transform_access_log.sh` pada `sample/access_sample.log` (`RUN_DATE=2026-12-08`):**
  - `fetch_access_log.sh`: mengambil `17` baris bertanggal `08/Dec/2026` (exit `0`).
  - `transform_access_log.sh`: melewati `2` baris rusak/tanpa method (`WARN`), menghasilkan `total_requests=15`, `unique_ips=4`, `status 200=9 / 304=2 / 404=4`, `top_path` 5 baris dengan koma ter-encode `%2C` (`/a%2Cb`), exit `0`.
- **`archive_old_data.sh --days 3` (`RUN_DATE=2026-12-08`, folder uji `2026-12-01`):**
  - Membuat `data/archive/2026-12-01.tar.gz`, terverifikasi `tar -tzf` memuat `raw/2026-12-01/` & `clean/2026-12-01/`, menghapus folder asal setelah arsip valid (`diarsipkan: 1`, exit `0`).
- **Uji HTML escaping (`render_dashboard.sh`) di Bash 5.3 & `awk`:** karakter `& < > "` dan `%2C` ter-escape dengan benar tanpa ekspansi `&` tak diinginkan.
- **Reproduksi SIGPIPE (`restore.sh`, A01):** `set -euo pipefail; printf '%s\n' "$(seq 1 50000)" | head -10` → exit `141`; setelah diganti `awk 'NR <= 10'` → exit `0`.

---

## 6. Perlu Keputusan Tim / Favian

1. **Finalisasi nama proyek "WeatherFlow" (K2, temuan A16)**
   - *Opsi A (direkomendasikan):* Tetapkan "WeatherFlow" sebagai nama final (hapus label `*(nama provisional)*` di `README.md`, `ARCHITECTURE.md`, `PROJECT_CONTEXT.md`, `REQUIREMENT_CHECKLIST.md`) sebelum code freeze 13 Des karena nama ini sudah terpakai di seluruh kode dan path `/opt/weatherflow`.
   - *Opsi B:* Ganti nama proyek — tidak disarankan mendekati code freeze (risiko tinggi mengubah path/config/screenshot).
2. **Dokumen standar tim `TROUBLESHOOTING.md` dan `PERSONAL_LEARNING_NOTES.md` (temuan A08)**
   - *Opsi A (direkomendasikan):* Buat `TROUBLESHOOTING.md` (berisi temuan nyata H2–H5: vhost lama, `top` iterasi 1, izin folder preview `750`, SIGPIPE `pipefail` + `head`, mode `core.fileMode`) sebagai bahan laporan & Q&A, serta buat `PERSONAL_LEARNING_NOTES.md` (tetap gitignored) untuk latihan Q&A H7.
   - *Opsi B:* Gabungkan catatan troubleshooting langsung ke laporan PBL saja dan hapus rujukan `TROUBLESHOOTING.md` di dokumen repo.
3. **Pengetatan validasi subdirektori di `scripts/restore.sh:17-20` (temuan A12)**
   - *Opsi A (direkomendasikan jika sempat sebelum freeze):* Tolak juga `$dest == "$live"/*` dan pindahkan pengecekan sebelum `ensure_dir "$dest"` agar tidak sengaja mencemari subdirektori `data/clean/`.
   - *Opsi B:* Pertahankan implementasi saat ini karena kontrak K26 hanya mewajibkan penolakan `$WF_DATA_DIR`.
4. **Sisa warna biru di `web/style.css:13,88` (temuan A15)**
   - *Opsi A (direkomendasikan):* Sekalian bersihkan saat PR redesign UI (selaraskan `.bar-fill:hover` ke palet baru dan hapus variabel tak terpakai).
   - *Opsi B:* Biarkan jika tidak mengganggu desain baru.
5. **Diagram §2 `ARCHITECTURE.md` (urutan `archive_old_data` → `render_dashboard` & letak `grep`, temuan A11)**
   - *Opsi A (direkomendasikan):* Perbarui diagram saat menyusun slide/laporan agar persis sama dengan urutan `run_pipeline.sh` dan memudahkan jawaban saat Q&A.
   - *Opsi B:* Biarkan diagram konseptual di `ARCHITECTURE.md`, cukup jelaskan urutan aktual di laporan/slide.

---

## 7. Verifikasi yang Tetap Harus Dilakukan di VM Sebelum Demo

Jalankan di **VM Debian 13 integrasi** (`192.168.26.10`) setelah PR audit akhir dan PR redesign UI di-merge ke `dev` → `main` (sebelum code freeze 13 Des):

```bash
# 1. Tarik rilis terbaru ke /opt/weatherflow (memicu post-merge -> deploy.sh -> run_pipeline.sh)
cd /opt/weatherflow
sudo -u weatherflow git pull origin main
sudo tail -n 3 logs/deploy.log

# 2. Verifikasi ulang seluruh uji otomatis di Debian (termasuk perbaikan render_dashboard.sh & restore.sh)
./tests/test_common.sh
sudo -u weatherflow ./tests/test_data.sh

# 3. Verifikasi perbaikan restore.sh & backup.sh
sudo -u weatherflow ./scripts/backup.sh
sudo -u weatherflow ./scripts/restore.sh

# 4. Verifikasi mode offline/fallback untuk demo (tanpa mencabut jaringan)
sudo -u weatherflow env API_HOST=offline.invalid ./scripts/run_pipeline.sh
sudo cat logs/last_run.status    # pastikan STATUS=DEGRADED, DATA_SOURCE=fallback
# Kembalikan ke status OK dari API asli:
sudo -u weatherflow ./scripts/run_pipeline.sh

# 5. Verifikasi permission, cron, resource.log, dan web Apache
sudo stat -c '%a %U:%G %n' scripts/run_pipeline.sh scripts/restore.sh scripts/render_dashboard.sh scripts/lib/common.sh data logs /var/www/html/index.html
sudo crontab -u weatherflow -l
sudo tail -n 4 logs/resource.log
curl -sI http://localhost | head -1
curl -sI http://localhost/datasets/ | head -1   # harus 403 Forbidden

# 6. Pasang tag v1.0.0 di merge commit main (di clone pengembangan Favian) + ambil 📸 S23
git checkout main && git pull origin main
git tag -a v1.0.0 -m "Rilis siap demo: E2E lulus, audit akhir, dan redesign UI"
git push origin v1.0.0
git tag -n
```

---

## 8. Hasil Verifikasi di VM Integrasi (12 Des 2026, setelah rilis #28)

Dijalankan Favian di `/opt/weatherflow` setelah `sudo -u weatherflow git pull origin main` (`main` = `0c1a214`).

| Uji | Perintah | Hasil |
|---|---|---|
| Auto-deploy | `git pull origin main` → `post-merge` → `deploy.sh` | `deploy OK (0c1a214, 6s)`, pipeline `STATUS=OK DATA_SOURCE=api` |
| Data + dashboard (mode `api`) | `sudo -u weatherflow ./tests/test_data.sh` | `Hasil: 33 lulus, 0 gagal` |
| Fungsi bersama | `sudo -u weatherflow ./tests/test_common.sh` | `Hasil: 19 lulus, 0 gagal` |
| Backup + restore (A01) | `backup.sh` lalu `restore.sh` | `BACKUP_STATUS=OK files_transferred=6`; `DIFF clean: IDENTIK`, `DIFF archive: IDENTIK` |
| Render tanpa `data/clean` (A02) | `render_dashboard.sh` dengan `WF_DATA_DIR`/`WF_WEB_ROOT` di `/tmp/wf-a02` | `exit=0`, halaman berisi "Belum ada data cuaca" |
| Fallback offline | `env API_HOST=offline.invalid ./scripts/run_pipeline.sh` | `STATUS=DEGRADED DATA_SOURCE=fallback`; badge kuning dan chip `sumber: fallback` tampil; `test_data.sh` 33/33 |
| Pemulihan | `./scripts/run_pipeline.sh` | `STATUS=OK DATA_SOURCE=api` |
| Tag | `git tag -a v1.0.0 0c1a214` + `git push origin v1.0.0` | Tag ada di GitHub; `git tag -n` menampilkan `v0.1.0`–`v1.0.0` |

Kesimpulan: semua catatan verdict §1 yang bisa diuji di VM sudah tertutup. Sisa pekerjaan adalah laporan PBL, slide, dan gladi (R20–R24).
