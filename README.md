# WeatherFlow

**End-to-End Automated Data Pipeline & Self-Hosted Data Portal**
Mini Project Workshop Sistem Operasi dan Jaringan.

Sistem yang secara otomatis:
1. Mengecek konektivitas jaringan, lalu mengambil data cuaca dari API publik [Open-Meteo](https://open-meteo.com/) dan access log dari web server Apache lokal.
2. Membersihkan dan mengolah data dengan Bash & Linux pipeline menjadi CSV dan ringkasan statistik, tersimpan per tanggal.
3. Berjalan terjadwal lewat cron, dengan log eksekusi, pencatatan resource, hak akses yang diatur, dan backup otomatis.
4. Menyajikan hasilnya di dashboard HTML + CSS melalui Apache.
5. Dikelola dengan Git: alur branching, git hook, dan deploy otomatis.

> Status: **implementasi & uji E2E selesai (11 Des 2026)** — seluruh pipeline, cron, backup/restore, hooks, dan dashboard lolos uji E2E 18/18 di VM integrasi (`v0.1.0`–`v0.5.0`); berikutnya audit akhir, redesign UI, tag `v1.0.0`, laporan, dan presentasi.

## Tim

| Anggota | Role |
|---|---|
| Favian | DevOps Engineer |
| Kia | Data Engineer |
| Marvin | System Administrator |

## Lingkungan target

Debian 13 (VirtualBox) · Bash · curl · jq · awk/sed/grep · cron · Apache2 · Git

## Mulai cepat (setiap anggota)

```bash
git clone https://github.com/favianzd/mp-wsoj.git
cd mp-wsoj
git config core.hooksPath hooks     # aktifkan git hook tim
git checkout dev
```

Panduan lengkap: [`docs/git/GIT_WORKFLOW.md`](docs/git/GIT_WORKFLOW.md).

## Struktur

```
config/    konfigurasi bersama (path, parameter API) & crontab
scripts/   script pipeline, backup, deploy; scripts/lib = fungsi bersama
hooks/     git hooks (pre-commit, post-merge)
web/       template HTML & CSS dashboard
sample/    data fallback & contoh access log untuk pengujian
tests/     script uji per komponen
docs/      arsitektur, panduan, laporan
```

`data/`, `logs/`, `backups/` adalah output runtime dan tidak di-commit.

## Dokumentasi

| Dokumen | Isi |
|---|---|
| [REQUIREMENT_CHECKLIST.md](REQUIREMENT_CHECKLIST.md) | Ketentuan dosen ↔ rencana implementasi ↔ status |
| [docs/architecture/ARCHITECTURE.md](docs/architecture/ARCHITECTURE.md) | Arsitektur & kontrak integrasi antar komponen |
| [docs/architecture/ANALISIS_TAHAP_0.md](docs/architecture/ANALISIS_TAHAP_0.md) | Evaluasi API, risiko, alasan keputusan |
| [TEAM_RESPONSIBILITIES.md](TEAM_RESPONSIBILITIES.md) | Pembagian role |
| [IMPLEMENTATION_ROADMAP.md](IMPLEMENTATION_ROADMAP.md) | Fase pengerjaan |
| [docs/guides/FASE2_SETUP_VM.md](docs/guides/FASE2_SETUP_VM.md) | Setup Debian 13 & Apache |
| [docs/plan/RENCANA_KERJA.md](docs/plan/RENCANA_KERJA.md) | Jadwal harian H2–H8 per anggota + tautan panduan harian |
| [docs/plan/REDESIGN_UI.md](docs/plan/REDESIGN_UI.md) | Rencana redesign dashboard (batasan, langkah, keputusan) |
| [docs/reports/AUDIT_AKHIR.md](docs/reports/AUDIT_AKHIR.md) | Laporan audit akhir sistem (12 Des) |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Catatan masalah nyata, solusi, verifikasi, dan rencana cadangan demo |

## Atribusi data

Weather data by [Open-Meteo.com](https://open-meteo.com/), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
