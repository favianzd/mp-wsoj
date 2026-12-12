# TEAM RESPONSIBILITIES — Materi Briefing Pembagian Role

Status: **Role sudah disepakati 2 Desember 2026** (tugas diperbarui 3 Des sesuai `Alur Kerja Mini Project.pdf`) — Favian (DevOps Engineer), Kia (Data Engineer), Marvin (System Administrator); dashboard memakai Opsi A. Lihat §7. Rincian file per anggota ada di `docs/architecture/ARCHITECTURE.md` §3 dan §10.

---

## 1. Pembuka briefing (bisa dibacakan)

> Dosen meminta kita membangun **"End-to-End Automated Data Pipeline & Self-Hosted Data Portal"**: sistem yang otomatis menarik data cuaca dari API publik dan access log dari web server kita sendiri, mengolahnya dengan Bash dan Linux pipeline, mem-backup-nya, menampilkannya di website Apache, dan semua kodenya dikelola dengan Git.
>
> Dosen menetapkan tiga role: **Data Engineer, SysAdmin, dan DevOps**. Pembagian tugas detailnya tidak dirinci dosen, jadi yang saya sampaikan ini **usulan** yang bisa kita ubah bersama.
>
> Silakan kalian pilih role duluan. Saya ambil yang tersisa. Apa pun role-nya, **kita bertiga wajib paham seluruh sistem**, karena saat Q&A dosen bisa bertanya ke siapa saja.

### Sistem dalam satu kalimat per role

- **Data Engineer** → *mengurus datanya*: ambil, bersihkan, ubah jadi CSV dan statistik.
- **System Administrator** → *mengurus servernya*: Debian, Apache, user & permission, cron, log, backup.
- **DevOps Engineer** → *mengurus alur kodenya*: GitHub, branching, git hook, deploy otomatis, integrasi.

---

## 2. Rincian per role

### 2.1 Data Engineer

**Tujuan:** mengubah data mentah (JSON dari API + access log Apache) menjadi CSV bersih dan ringkasan statistik yang tersimpan per tanggal.

**Ketentuan dosen yang ditanggung:** R01–R08, R28 (dataset CSV untuk diunduh); bersama Favian: R15, R27, R29 (isi dashboard).

**Pekerjaan utama:**
- Script cek konektivitas jaringan (gateway, DNS, HTTP).
- Script mengambil data API dengan `curl` dan memvalidasinya dengan `jq`.
- Script mengambil access log Apache hari ini.
- Transformasi JSON → CSV dengan Linux pipeline (`jq`, `sed`, `awk`).
- Statistik sederhana (min, max, rata-rata, total; hitungan status code & IP untuk log).
- Penyimpanan per tanggal (`data/raw/YYYY-MM-DD`, `data/clean/YYYY-MM-DD`). Pengarsipan data lama pindah ke SA (K23, 7 Des).
- Orkestrator `run_pipeline.sh` dan data fallback.

**Hasil yang diserahkan:** script pipeline, file CSV, kontrak format CSV, data fallback.

**Bergantung pada:** SA (Apache terpasang & log bisa dibaca), DO (repo siap).
**Dibutuhkan oleh:** SA (pipeline untuk dijadwalkan cron), dashboard (CSV untuk ditampilkan).

**Yang akan dipelajari:** Bash scripting, `curl`, `ping`/`nc`, JSON & `jq`, `grep`/`awk`/`sed`/`sort`/`uniq`, `tar`/`gzip`, konsep HTTP & DNS, format log Apache.

**Profil beban kerja:** paling padat di **awal–tengah** proyek (4–7 Des). Banyak logika dan detail format data.

**Yang ditunjukkan saat demo:** menjalankan pipeline, isi CSV dan ringkasan statistik, folder `raw`/`clean` per tanggal, fallback saat offline.

---

### 2.2 System Administrator

**Tujuan:** menyiapkan dan mengamankan server Debian tempat semuanya berjalan, serta membuat pipeline berjalan otomatis dan aman.

**Ketentuan dosen yang ditanggung:** R09–R14, R25 (arsip data lama, sejak 7 Des), R26 (SSH).

**Pekerjaan utama:**
- Menyiapkan Debian 13 di VM integrasi: paket, zona waktu, jaringan VirtualBox (Host-Only `http://192.168.26.10` sesuai K21, agar dashboard bisa dibuka dari host).
- Instalasi dan konfigurasi Apache; memahami DocumentRoot dan lokasi log.
- User khusus pipeline, grup, `chown`/`chmod`, akses baca log Apache.
- Cron untuk pipeline dan backup.
- Log eksekusi dan pencatatan resource (CPU load, RAM, disk, durasi).
- Backup otomatis dengan `rsync` via **SSH key-based authentication** ke user lain (`wfbackup`), **dan** uji restore.
- Pencatatan resource memakai `ps`/`top`; hanya user pipeline yang boleh mengeksekusi script & menulis ke `data/`.
- Pengarsipan data lama dengan `tar`/`gzip` (`archive_old_data.sh`, K23).

**Hasil yang diserahkan:** VM integrasi siap, crontab, `lib/common.sh` (fungsi log & resource), script backup/restore, dokumentasi permission.

**Bergantung pada:** DE (pipeline yang akan dijadwalkan), DO (repo).
**Dibutuhkan oleh:** DE (Apache & log), DO (web root & permission untuk deploy).

**Yang akan dipelajari:** administrasi Debian, `systemctl`, Apache, model permission Linux, cron, `ps`/`top`, SSH & autentikasi berbasis kunci, `rsync`, jaringan VirtualBox.

**Profil beban kerja:** padat di **awal** (setup lingkungan, 3–4 Des) dan **tengah** (cron, permission, backup). Banyak pengujian, termasuk uji "gagal" (permission ditolak, restore backup).

**Yang ditunjukkan saat demo:** crontab dan bukti log hasil cron, resource log, uji permission ditolak, backup rsync via SSH tanpa password, restore, dan arsip `.tar.gz`.

---

### 2.3 DevOps Engineer

**Tujuan:** memastikan kode tiga orang bisa disatukan dengan rapi dan perubahan tampilan web ter-deploy otomatis ke Apache.

**Ketentuan dosen yang ditanggung:** R16–R18, R30 (`.gitignore`), R31 (tagging versi); bersama Kia: R15, R27, R29 (template dashboard); plus koordinasi integrasi.

**Pekerjaan utama:**
- Membuat repo GitHub, mengundang anggota, struktur folder, `.gitignore`, `.gitattributes`.
- Menetapkan alur branching (`main` ← `dev` ← `feature/*`), Pull Request, dan tagging versi.
- Git hook: `pre-commit` (validasi script) dan `post-merge` (setiap update di `main` → pipeline dijalankan ulang).
- Script `deploy.sh` ke web root Apache.
- Template HTML + CSS dashboard (Opsi A).
- Memimpin integrasi di laptop utama dan uji end-to-end.

**Hasil yang diserahkan:** repo GitHub siap pakai, panduan Git singkat untuk tim, hook, script deploy, laporan uji integrasi.

**Bergantung pada:** SA (web root & permission), DE (output yang akan ditampilkan).
**Dibutuhkan oleh:** semua anggota sejak hari pertama (repo & alur kerja).

**Yang akan dipelajari:** Git lanjutan (branch, merge, konflik, PR), git hooks, otomasi deploy, debugging integrasi.

**Profil beban kerja:** padat di **hari pertama** (repo harus siap sebelum yang lain mulai) dan di **akhir** (integrasi 8–11 Des). Di tengah relatif lebih longgar.

**Yang ditunjukkan saat demo:** riwayat branch, PR & tag versi, hook menolak commit rusak, merge ke `main` → `git pull` → pipeline jalan ulang → tampilan web berubah otomatis.

---

## 3. Satu tugas yang perlu disepakati: siapa pemilik dashboard?

Dashboard HTML/CSS (R15) tidak jelas milik role mana. Dua opsi:

| Opsi | Pembagian | Kelebihan | Kekurangan |
|---|---|---|---|
| **A (direkomendasikan)** | DO membuat template HTML + CSS; DE membuat `render_dashboard.sh` yang mengisi template dari CSV | Beban lebih seimbang (DO lebih longgar di tengah proyek); DO langsung punya bahan untuk demo auto-deploy ("ubah CSS → tampilan berubah") | Perlu kontrak template yang jelas antara DO dan DE |
| B | DE memegang seluruh dashboard | Satu orang, tanpa koordinasi | DE menjadi role terberat |

---

## 4. Perbandingan beban kerja (estimasi kasar)

| Aspek | Data Engineer | System Administrator | DevOps Engineer |
|---|---|---|---|
| Jumlah ketentuan dosen | 9 (R01–R08, R28) | 8 (R09–R14, R25, R26) | 5 (R16–R18, R30, R31) + template dashboard + integrasi |
| Fokus | Logika data, ketelitian format | Konfigurasi sistem, keamanan, pengujian | Koordinasi, alur kerja, otomasi |
| Waktu tersibuk | Tengah | Awal & tengah | Hari pertama & akhir |
| Interaksi dengan anggota lain | Sedang | Sedang | Tinggi (integrasi) |

Dengan opsi A, ketiganya kira-kira seimbang. Tidak ada role yang "lebih mudah"; yang berbeda adalah jenis pekerjaannya.

---

## 5. Kewajiban bersama (semua role)

- Bekerja di branch masing-masing; tidak push langsung ke `main`.
- Menyepakati kontrak data (path, nama file, kolom CSV) **sebelum** mulai coding.
- Mencatat bukti kerja (screenshot, output terminal) untuk laporan sejak awal.
- Ikut integrasi dan uji end-to-end di laptop utama.
- Menulis bagian laporan sesuai komponennya.
- Memahami seluruh arsitektur untuk Q&A.

---

## 6. Cara memilih role (usulan proses)

1. Bacakan bagian 1–5.
2. Masing-masing anggota menyebut role yang **diminati** dan alasannya (minat atau ingin belajar apa — bukan harus sudah bisa).
3. Jika dua orang memilih role yang sama, diskusikan; pertimbangkan jadwal sibuk masing-masing (lihat "profil beban kerja").
4. Role tersisa diambil Member A.
5. Catat hasilnya di tabel bawah, lalu konfirmasi bersama.

## 7. Hasil pembagian role

| Anggota | Role | Tanggal disepakati |
|---|---|---|
| Aku (Favian) | DevOps Engineer | 02/12/26 |
| Kia | Data Engineer | 02/12/26 |
| Marvin | System Administrator | 02/12/26 |
| Pemilik dashboard (opsi A/B) | Opsi A | 02/12/26 |
