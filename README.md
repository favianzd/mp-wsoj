<div align="center">

# 🌦️ WeatherFlow

**End-to-End Automated Data Pipeline & Self-Hosted Data Portal**

Pipeline data otomatis berbasis Bash di Debian 13. Sistem ini mengambil data cuaca Surabaya dan access log Apache, mengolahnya menjadi CSV dan statistik, lalu menyajikannya di dashboard web yang diperbarui setiap jam.

![Versi](https://img.shields.io/badge/versi-v1.0.0-2563EB)
![Debian](https://img.shields.io/badge/Debian-13-A81D33?logo=debian&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-5-4EAA25?logo=gnubash&logoColor=white)
![Apache](https://img.shields.io/badge/Apache-2.4-D22128?logo=apache&logoColor=white)
![Uji E2E](https://img.shields.io/badge/uji%20E2E-18%2F18-15803D)
![test_data](https://img.shields.io/badge/test__data-33%2F33-15803D)

*Mini Project Workshop Sistem Operasi dan Jaringan · Kelompok 5 · PENS 2026*

</div>

---

## Daftar isi

- [Ringkasan](#ringkasan)
- [Fitur per tahap](#fitur-per-tahap)
- [Arsitektur](#arsitektur)
- [Struktur repository](#struktur-repository)
- [Instalasi di VM](#instalasi-di-vm)
- [Menjalankan dan menguji](#menjalankan-dan-menguji)
- [Alur Git dan rilis](#alur-git-dan-rilis)
- [Hasil pengujian](#hasil-pengujian)
- [Dokumentasi](#dokumentasi)
- [Tim](#tim)
- [Atribusi data](#atribusi-data)

## Ringkasan

Setiap jam, cron menjalankan satu run pipeline sebagai user khusus `weatherflow`:

1. **Cek jaringan** sampai ke server API (gateway, DNS, TCP 443, HTTPS).
2. **Ambil data** cuaca per jam dari [Open-Meteo](https://open-meteo.com/) dan baris access log Apache untuk tanggal yang sama. Jika API tidak bisa dijangkau, pipeline memakai data cadangan dan status run menjadi `DEGRADED`.
3. **Olah data** dengan Linux pipeline (`jq`, `sed`, `awk`, `grep`, `cut`, `sort`, `uniq`) menjadi 3 file CSV, lalu simpan per tanggal.
4. **Arsipkan** data yang berumur lebih dari 3 hari, catat log dan penggunaan resource, lalu tulis status run.
5. **Render dashboard** HTML + CSS statis (tanpa JavaScript) ke web root Apache.

Backup berjalan terpisah setiap 6 jam dengan `rsync` melalui SSH key. Setiap rilis ke branch `main` otomatis di-deploy lewat git hook `post-merge`.

> **Status:** versi demo **`v1.0.0`** (12 Des 2026). Lulus uji end-to-end 18/18, audit akhir tanpa temuan kritis, dan uji ulang di VM integrasi setelah redesign dashboard.

## Fitur per tahap

| Tahap | Yang dibangun | Script utama |
|---|---|---|
| **1. Ingestion & cek jaringan** | Cek 4 lapis (`ping`, `getent`, `nc -z`, `curl`), ambil JSON 24 jam dari Open-Meteo, ambil access log dari `access.log.1` dan `access.log` | `check_network.sh` · `fetch_weather.sh` · `fetch_access_log.sh` |
| **2. Cleaning & transformasi** | JSON → CSV per jam (`jq` → `sed` → `awk`), ringkasan harian, statistik akses (`awk` → `cut` → `sort` → `uniq`), folder per tanggal, arsip `tar.gz` | `transform_weather.sh` · `transform_access_log.sh` · `archive_old_data.sh` |
| **3. Otomasi, permission & SSH** | Crontab per jam, `flock`, `pipeline.log`, `resource.log` (`top` + `ps`), mode 700/750/640, backup `rsync` via SSH key yang dibatasi, uji restore `diff -r` | `run_pipeline.sh` · `lib/common.sh` · `backup.sh` · `restore.sh` · `setup_system.sh` |
| **4. Web server & dashboard** | Virtual host Apache (`Options -Indexes`), dashboard statis berisi ringkasan cuaca, grafik per jam, unduh CSV, statistik akses, kesehatan pipeline, dan info server | `render_dashboard.sh` · `web/template.html` · `web/style.css` |
| **5. Git & deployment** | Branch `feature/*` → `dev` → `main`, pull request + review, hook `pre-commit` dan `post-merge`, deploy otomatis, tag versi | `hooks/` · `deploy.sh` |

## Arsitektur

```mermaid
flowchart LR
    CRON["cron<br/>0 * * * *"] --> RUN
    API[("Open-Meteo API")] --> RUN
    LOG[("Apache<br/>access.log")] --> RUN

    subgraph RUN["run_pipeline.sh · user weatherflow · /opt/weatherflow"]
        direction TB
        S1["1. check_network"] --> S2["2. fetch_weather<br/>(fallback jika gagal)"]
        S2 --> S3["3. transform_weather"] --> S4["4. fetch_access_log"]
        S4 --> S5["5. transform_access_log"] --> S6["6. archive_old_data"]
        S6 --> S7["7. last_run.status<br/>+ render_dashboard"]
    end

    RUN --> DATA["data/raw · clean · archive<br/>per tanggal"]
    RUN --> LOGS["logs/<br/>pipeline · resource · status"]
    RUN --> WEB["/var/www/html<br/>http://192.168.26.10"]

    BK["cron 30 */6 * * *<br/>backup.sh"] -- "rsync + SSH key" --> WFB[("wfbackup@localhost")]
    GH["GitHub main"] -- "git pull" --> HOOK["post-merge → deploy.sh"] --> RUN
```

| Status run | Arti |
|---|---|
| `OK` | Semua tahap berhasil dengan data dari API |
| `DEGRADED` | API tidak terjangkau, data cuaca memakai `sample/weather_fallback.json`; dashboard tetap terisi |
| `FAIL` | Ada tahap inti yang gagal; dashboard tetap di-render dan menunjukkan tahap yang gagal |

Kontrak lengkap antar komponen (path, kolom CSV, format file status, kode exit) ada di [`docs/architecture/ARCHITECTURE.md`](docs/architecture/ARCHITECTURE.md).

## Struktur repository

```
mp-wsoj/
├── config/
│   ├── weatherflow.conf          # semua path dan parameter API (tidak ada path di dalam script)
│   ├── weatherflow.cron          # jadwal pipeline dan backup
│   └── apache/weatherflow.conf   # virtual host Apache
├── scripts/
│   ├── run_pipeline.sh           # orkestrator satu run
│   ├── check_network.sh  fetch_weather.sh  fetch_access_log.sh
│   ├── transform_weather.sh  transform_access_log.sh  archive_old_data.sh
│   ├── render_dashboard.sh  deploy.sh  backup.sh  restore.sh
│   ├── lib/common.sh             # log, resource, error handling, tulis atomik
│   └── admin/setup_system.sh     # user, folder, permission, SSH key backup
├── hooks/                        # pre-commit, post-merge
├── web/                          # template.html, style.css
├── sample/                       # data fallback dan contoh access log
├── tests/                        # test_common.sh, test_data.sh, preview_template.sh
└── docs/                         # arsitektur, panduan, rencana, laporan audit
```

`data/`, `logs/`, `backups/`, dan `tmp/` adalah output runtime. Folder ini diabaikan `.gitignore` dan ditolak oleh hook `pre-commit`.

## Instalasi di VM

Langkah untuk VM Debian 13 baru. Panduan lengkap dengan penjelasan ada di [`docs/guides/FASE2_SETUP_VM.md`](docs/guides/FASE2_SETUP_VM.md).

**1. Pasang paket**

```bash
sudo apt install -y curl jq git apache2 cron rsync openssh-server netcat-openbsd iputils-ping dnsutils procps
```

**2. Clone repository**

```bash
git clone https://github.com/favianzd/mp-wsoj.git ~/weatherflow
cd ~/weatherflow
git config core.hooksPath hooks
```

**3. Siapkan sistem** (user `weatherflow` dan `wfbackup`, clone ke `/opt/weatherflow`, permission, SSH key backup). Script ini aman dijalankan ulang.

```bash
sudo ./scripts/admin/setup_system.sh
```

**4. Aktifkan virtual host Apache**

```bash
sudo cp config/apache/weatherflow.conf /etc/apache2/sites-available/
sudo a2ensite weatherflow
sudo systemctl reload apache2
```

**5. Pasang jadwal cron**

```bash
sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
```

Setelah itu buka `http://<IP-VM>` dari browser. Di VM integrasi tim, alamatnya `http://192.168.26.10` (adapter Host-Only VirtualBox).

## Menjalankan dan menguji

Semua perintah dijalankan dari `/opt/weatherflow` sebagai user `weatherflow`.

| Tujuan | Perintah | Hasil yang diharapkan |
|---|---|---|
| Satu run manual | `sudo -u weatherflow ./scripts/run_pipeline.sh` | `STATUS=OK DATA_SOURCE=api …` |
| Simulasi API mati | `sudo -u weatherflow env API_HOST=offline.invalid ./scripts/run_pipeline.sh` | `STATUS=DEGRADED DATA_SOURCE=fallback` |
| Uji kebenaran data | `sudo -u weatherflow ./tests/test_data.sh` | `Hasil: 33 lulus, 0 gagal` |
| Uji fungsi bersama | `sudo -u weatherflow ./tests/test_common.sh` | `Hasil: 19 lulus, 0 gagal` |
| Backup | `sudo -H -u weatherflow ./scripts/backup.sh` | `BACKUP_STATUS=OK …` |
| Uji restore | `sudo -H -u weatherflow ./scripts/restore.sh` | `DIFF clean: IDENTIK`, `DIFF archive: IDENTIK` |
| Status run terakhir | `sudo cat logs/last_run.status` | 7 kunci, `STATUS=OK` |

`tests/test_data.sh` menghitung ulang setiap angka dengan cara yang berbeda dari script transform (`jq` dari JSON mentah dan `grep` dari access log mentah), lalu mencocokkannya dengan CSV, dataset web, dan isi dashboard. Untuk melihat tampilan dashboard tanpa VM, jalankan `./tests/preview_template.sh` (hasilnya di `tmp/preview/index.html`).

Kode exit yang dipakai semua script: `0` sukses, `1` umum, `2` dependency atau konfigurasi, `3` jaringan, `4` data atau API, `5` file atau permission, `6` backup.

Masalah yang pernah terjadi beserta solusinya: [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md).

## Alur Git dan rilis

```
feature/de-*  ┐
feature/sa-*  ├── PR + review ──► dev ──► PR rilis (merge commit) ──► main ──► tag vX.Y.Z
feature/do-*  ┘                                                        │
                                       git pull di /opt/weatherflow ◄──┘ → post-merge → deploy.sh
```

- **`pre-commit`** menolak file runtime, script ber-line-ending CRLF, dan script yang gagal `bash -n`.
- **`post-merge`** hanya berjalan di branch `main` dan untuk user `weatherflow`. Hook ini memanggil `deploy.sh`, yang menerapkan ulang permission, menyalin `style.css`, lalu menjalankan ulang pipeline.

| Tag | Milestone |
|---|---|
| `v0.1.0` | Kerangka repository, kontrak arsitektur, hook pre-commit |
| `v0.2.0` | Ingestion dan cek jaringan |
| `v0.3.0` | Cleaning, CSV, statistik, arsip |
| `v0.4.0` | Cron, permission, resource, backup |
| `v0.5.0` | Dashboard dan auto-deploy |
| **`v1.0.0`** | **Rilis demo: uji E2E lulus, audit akhir, redesign dashboard** |

Panduan kerja Git tim: [`docs/git/GIT_WORKFLOW.md`](docs/git/GIT_WORKFLOW.md).

## Hasil pengujian

| Pengujian | Hasil |
|---|---|
| Uji end-to-end di VM integrasi (11 Des) | ✅ 18/18 lulus, termasuk tahan reboot |
| `tests/test_data.sh`, mode `api` dan `fallback` | ✅ 33/33 |
| `tests/test_common.sh` | ✅ 19/19 |
| Backup dan restore | ✅ `clean` dan `archive` identik |
| Audit akhir (12 Des) | ✅ 17 temuan, 0 kritis, perbaikan diuji ulang di VM |

Rincian: [`docs/reports/AUDIT_AKHIR.md`](docs/reports/AUDIT_AKHIR.md) dan [`REQUIREMENT_CHECKLIST.md`](REQUIREMENT_CHECKLIST.md).

## Dokumentasi

| Dokumen | Isi |
|---|---|
| [REQUIREMENT_CHECKLIST.md](REQUIREMENT_CHECKLIST.md) | Ketentuan dosen (R01–R31) beserta implementasi dan bukti |
| [docs/architecture/ARCHITECTURE.md](docs/architecture/ARCHITECTURE.md) | Arsitektur, log keputusan K1–K27, dan kontrak integrasi |
| [docs/architecture/ANALISIS_TAHAP_0.md](docs/architecture/ANALISIS_TAHAP_0.md) | Evaluasi API, risiko, alasan keputusan awal |
| [docs/reports/AUDIT_AKHIR.md](docs/reports/AUDIT_AKHIR.md) | Laporan audit akhir dan verifikasi di VM |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Masalah nyata, solusi, verifikasi, rencana cadangan demo |
| [docs/guides/PRESENTASI_DEMO.md](docs/guides/PRESENTASI_DEMO.md) | Naskah presentasi, skenario demo, pembagian Q&A |
| [docs/guides/FASE2_SETUP_VM.md](docs/guides/FASE2_SETUP_VM.md) | Setup Debian 13 dan Apache |
| [docs/plan/RENCANA_KERJA.md](docs/plan/RENCANA_KERJA.md) | Jadwal harian H2–H8 dan tautan panduan harian |
| [docs/plan/REDESIGN_UI.md](docs/plan/REDESIGN_UI.md) | Batasan dan keputusan redesign dashboard |
| [TEAM_RESPONSIBILITIES.md](TEAM_RESPONSIBILITIES.md) | Pembagian peran dan tanggung jawab |
| [IMPLEMENTATION_ROADMAP.md](IMPLEMENTATION_ROADMAP.md) | Fase pengerjaan proyek |

## Tim

| Anggota | Peran | Tanggung jawab |
|---|---|---|
| **Favian Zada Putra** | DevOps Engineer | Repository dan alur Git, hooks, deploy, template dashboard, rilis, integrasi |
| **Saskia Tifani Amelia** | Data Engineer | Ingestion, transformasi CSV dan statistik, orkestrator pipeline, render dashboard |
| **Marvin Febrian Agyantra** | System Administrator | Setup Debian dan Apache, user dan permission, cron, log, resource, arsip, backup |

Dosen pengampu: Yesta Medya Mahardhika, S.Tr.Kom., M.T. · Program Studi Sains Data Terapan, Politeknik Elektronika Negeri Surabaya.

## Atribusi data

Weather data by [Open-Meteo.com](https://open-meteo.com/), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
