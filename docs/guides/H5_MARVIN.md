# H5 — Marvin (System Administrator)

**Tanggal:** 11–12 Desember 2026 (sesi kedua, setelah H4) · **Waktu:** ±2 jam (VM harus menyala minimal 2 jam) · **Branch:** tidak ada branch baru
**Reviewer PR-mu:** tidak ada PR hari ini · **Kamu me-review:** PR CSS Favian (`feature/do-css-aksen`) dan PR rilis Favian (`dev` → `main`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| Hasil | Bukti |
|---|---|
| VM-mu menjadi replika VM integrasi (`/opt/weatherflow` di branch `main`, cron aktif) | `deploy.log` |
| Cron menjalankan pipeline sendiri di jam berurutan | 📸 S18 (R09, R10) |
| Log sumber daya dari `top` dan `ps` | 📸 S19 (R11) |
| Audit permission seluruh sistem | Tabel Langkah 3 (R12) |
| Latihan pemulihan: file data hilang → dipulihkan dari backup | Langkah 5 (R13) |

H5 adalah hari **uji**. Kamu tidak membuat script baru. Kamu membuktikan bahwa bagian sistem administrasi bekerja **tanpa disentuh manual**: cron, log, monitoring, permission, dan backup.

**Selesai jika:** minimal 2 run cron tercatat, 📸 S18 dan S19 tersimpan, tabel audit permission sesuai, latihan pemulihan berhasil, dan PR Favian sudah di-review.

| Langkah | Kapan | Perkiraan waktu |
|---|---|---|
| 1. `/opt` ke `main` + deploy + pasang cron | **Paling awal** (cron butuh waktu) | 15 menit |
| 2. Review PR Favian | Saat Favian meminta | 10 menit |
| 3. Audit permission | Sambil menunggu cron | 25 menit |
| 4. Log sumber daya (📸 S19) | Setelah run cron pertama | 15 menit |
| 5. Latihan pemulihan backup | Jangan di menit 55–05 (ada run cron) | 20 menit |
| 6. Bukti cron (📸 S18) | Setelah minimal 2 run cron | 15 menit |

**Screenshot:** simpan di Google Drive tim, folder `Laporan WeatherFlow/Screenshot Laporan/`, dengan nama file yang tertulis di setiap tanda 📸. Jangan tampilkan isi kunci privat SSH.

---

## Langkah 1 — Jadikan VM-mu replika VM integrasi

Di H4, `/opt/weatherflow` di VM-mu dikembalikan ke `dev` dan crontab dihapus. Sekarang `main` sudah berisi semua kode H2–H4, jadi VM-mu bisa menjalankan sistem lengkap, sama seperti VM integrasi.

**1.1 Pindah ke `main` dan deploy:**
```bash
cd /opt/weatherflow
sudo -u weatherflow git fetch origin
sudo -u weatherflow git switch main
sudo -u weatherflow git pull origin main
sudo -u weatherflow ./scripts/deploy.sh
```
**Diharapkan:**
```
branch 'main' set up to track 'origin/main'.
Switched to a new branch 'main'
…
Already up to date.
… [INFO] … [deploy] mulai deploy main@<commit>
… [INFO] … [deploy] permission script diterapkan (700/600)
… [INFO] … [deploy] style.css disalin ke /var/www/html
… [INFO] … [run_pipeline] === mulai run, RUN_DATE=2026-12-1x ===
…
STATUS=OK DATA_SOURCE=api FAILED_STEP=- DURATION=…s
… [INFO] … [deploy] deploy OK (<commit>, …s) -> logs/deploy.log
```
`git switch` dan `Already up to date.` tidak memicu hook `post-merge`, karena tidak ada merge. Karena itu `deploy.sh` dijalankan manual sekali.

**1.2 Pasang cron dan catat waktunya:**
```bash
sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
sudo crontab -u weatherflow -l | grep -v '^#' | grep -v '^$'
date
```
**Diharapkan:** 5 baris aktif. Run cron pertama terjadi di menit 0 jam berikutnya. Biarkan VM menyala sampai Langkah 6.

---

## Langkah 2 — Review PR Favian

Hari ini Favian membuat dua PR untukmu.

**2.1 PR `feature/do-css-aksen` → `dev`** (perubahan warna untuk bukti auto-deploy 📸 S16):
```bash
cd ~/weatherflow
git fetch origin
git diff origin/dev origin/feature/do-css-aksen --stat
git diff origin/dev origin/feature/do-css-aksen
```
**Diharapkan:** `1 file changed, 2 insertions(+), 2 deletions(-)` di `web/style.css`: `--accent` menjadi `#0f766e` dan warna awal gradien batang menjadi `#2dd4bf`. Tidak ada perubahan di `web/template.html`.

Jika sesuai: **Approve** → **Merge pull request**.

**2.2 PR rilis `dev` → `main`** (isi H5: uji data Kia, CSS Favian, panduan): periksa seperti di H4 Langkah 6, lalu **Approve** dan merge dengan **Create a merge commit**.

> **PERHATIAN:** Setelah rilis ini di-merge, `main` di VM-mu tertinggal. Itu tidak masalah. Jika ingin VM-mu ikut terbaru, jalankan `cd /opt/weatherflow && sudo -u weatherflow git pull origin main`. Karena ada merge, hook `post-merge` akan men-deploy otomatis.

---

## Langkah 3 — Audit permission seluruh sistem (R12)

Di H3 (📸 S07) kamu menguji 4 penolakan. Sekarang semua komponen sudah ada, jadi audit dilakukan menyeluruh: script, library, data, log, web root, kunci SSH, dan user Apache.

**3.1 Mode dan pemilik:**
```bash
cd /opt/weatherflow
D="$(date +%F)"
sudo stat -c '%a %U:%G %n' scripts/run_pipeline.sh scripts/backup.sh scripts/lib/common.sh \
    data data/clean logs logs/pipeline.log /var/www/html /var/www/html/index.html \
    /home/weatherflow/.ssh/wf_backup_ed25519
```
**Diharapkan:**
```
700 weatherflow:weatherflow scripts/run_pipeline.sh
700 weatherflow:weatherflow scripts/backup.sh
600 weatherflow:weatherflow scripts/lib/common.sh
750 weatherflow:weatherflow data
750 weatherflow:weatherflow data/clean
750 weatherflow:weatherflow logs
640 weatherflow:weatherflow logs/pipeline.log
755 weatherflow:www-data /var/www/html
644 weatherflow:weatherflow /var/www/html/index.html
600 weatherflow:weatherflow /home/weatherflow/.ssh/wf_backup_ed25519
```

**3.2 Uji akses sebagai user-mu sendiri dan sebagai Apache (`www-data`):**

| # | Perintah (jalankan di `/opt/weatherflow`) | Hasil yang diharapkan | Arti |
|---|---|---|---|
| 1 | `./scripts/run_pipeline.sh` | `Permission denied` | Hanya `weatherflow` yang bisa menjalankan pipeline |
| 2 | `cat scripts/lib/common.sh` | `Permission denied` | Isi library tidak bisa dibaca user lain |
| 3 | `ls data/clean` | `Permission denied` | Data hanya untuk `weatherflow` |
| 4 | `cat logs/pipeline.log` | `Permission denied` | Log tidak bisa dibaca user lain |
| 5 | `touch /var/www/html/coba.txt` | `Permission denied` | Hanya `weatherflow` yang bisa menulis web root |
| 6 | `cat /home/weatherflow/.ssh/wf_backup_ed25519` | `Permission denied` | Kunci backup aman |
| 7 | `sudo -u www-data cat "data/clean/$D/weather_summary.csv"` | `Permission denied` | Apache tidak bisa membaca data asli |
| 8 | `sudo -u www-data head -c 15 /var/www/html/index.html; echo` | `<!DOCTYPE html>` | Apache bisa membaca halaman |
| 9 | `sudo -u www-data head -1 "/var/www/html/datasets/$D/weather_hourly.csv"` | header CSV | Apache bisa membaca **salinan** dataset |
| 10 | `sudo -u weatherflow ./scripts/check_network.sh 2>/dev/null \| tail -1` | `HASIL: ONLINE` | User pipeline tetap bisa bekerja |

Uji 7 dan 9 membuktikan pemisahan data: Apache hanya bisa membaca salinan yang sengaja diterbitkan `render_dashboard.sh` (`--chmod=D755,F644`), bukan folder data asli (`750/640`).

**Contoh jawaban Q&A — "Kenapa Apache tidak langsung membaca `data/clean/`?"** Folder `data/` berisi data mentah dan log yang tidak perlu dilihat publik. Dengan mode `750`, user `www-data` tidak bisa masuk. `render_dashboard.sh` menyalin hanya CSV bersih ke `/var/www/html/datasets/` dengan mode `644`. Jadi yang bisa diakses web hanya file yang memang ingin diterbitkan.

---

## Langkah 4 — Log sumber daya (📸 S19, R11)

Setelah run cron pertama (lewat menit 0):
```bash
sudo head -1 /opt/weatherflow/logs/resource.log
sudo tail -6 /opt/weatherflow/logs/resource.log
top -b -n 1 | head -4
```
**Diharapkan** (angka berbeda):
```
timestamp,run_id,phase,load_1m,cpu_idle_pct,mem_used_mib,mem_total_mib,proc_cpu_pct,proc_mem_pct,proc_rss_kb,proc_elapsed
2026-12-1xT…:00:01+07:00,2026121xT…0001,start,0.08,98.0,412.3,1987.0,0.0,0.1,3968,00:01
2026-12-1xT…:00:09+07:00,2026121xT…0001,end,0.15,97.5,420.8,1987.0,1.2,0.1,4100,00:09
…
```
Setiap run menulis dua baris dengan `run_id` yang sama: `start` sebelum tahap pertama dan `end` setelah render. Kolom `mem_total_mib` harus sama dengan baris `MiB Mem` di `top`.

> 📸 **S19 — Screenshot wajib (R11).** Isi layar: header dan 6 baris terakhir `resource.log`, plus `top -b -n 1 | head -4` sebagai pembanding. Nama file: `S19_marvin_resource_log.png`.

**Penjelasan kolom:**

| Kolom | Sumber | Arti |
|---|---|---|
| `load_1m` | `top` baris `load average` | Rata-rata antrean proses 1 menit terakhir |
| `cpu_idle_pct` | `top` baris `%Cpu(s)`, nilai `id` (iterasi kedua `top -n 2`) | Persentase CPU yang menganggur |
| `mem_used_mib`, `mem_total_mib` | `top` baris `MiB Mem` | Memori sistem terpakai dan total |
| `proc_cpu_pct`, `proc_mem_pct`, `proc_rss_kb`, `proc_elapsed` | `ps -o %cpu=,%mem=,rss=,etime= -p <PID orkestrator>` | Pemakaian sumber daya proses pipeline itu sendiri |

---

## Langkah 5 — Latihan pemulihan dari backup (R13)

**Tujuan:** membuktikan backup benar-benar bisa dipakai saat data hilang. Lakukan **di luar menit 55–05**, supaya tidak bertabrakan dengan run cron.

```bash
cd /opt/weatherflow
D="$(date +%F)"
sudo -H -u weatherflow ./scripts/backup.sh 2>/dev/null                    # backup terbaru
sudo -u weatherflow rm "data/clean/$D/access_summary.csv"                 # simulasi: file hilang
sudo -H -u weatherflow ./scripts/restore.sh 2>/dev/null                   # ambil backup ke folder uji
R="$(sudo sh -c 'ls -d /opt/weatherflow/tmp/restore-*' | tail -1)"
sudo -u weatherflow cp -p "$R/clean/$D/access_summary.csv" "data/clean/$D/"   # pulihkan satu file
sudo diff -r data/clean "$R/clean" && echo "PULIH: data/clean identik dengan backup"
sudo -u weatherflow sh -c 'rm -rf /opt/weatherflow/tmp/restore-*'
```
**Diharapkan:**
```
BACKUP_STATUS=OK files_transferred=… target=wfbackup@localhost:weatherflow-backup
DIFF clean: BERBEDA (1 baris perbedaan)
Only in /opt/weatherflow/tmp/restore-…/clean/2026-12-1x: access_summary.csv
DIFF archive: IDENTIK
RESTORE_DIR=/opt/weatherflow/tmp/restore-…
PULIH: data/clean identik dengan backup
```
`BERBEDA` di sini adalah hasil yang benar: file yang hilang hanya ada di backup. Setelah disalin kembali, `diff -r` tidak menemukan perbedaan.

**Kenapa restore tidak langsung menimpa `data/`?** Admin harus melihat dulu apa yang berbeda. Jika ada run baru setelah backup, menimpa seluruh folder bisa menghapus data yang lebih baru. Karena itu restore selalu ke folder uji, lalu admin memilih file yang dipulihkan.

**Backup otomatis:** jadwal `30 */6` berjalan pukul 00.30, 06.30, 12.30, dan 18.30. Jika sesimu melewati salah satu jam itu, cek `sudo cat logs/backup.status`: `BACKUP_AT` harus tepat di menit 30. Jika tidak, bukti cron backup dari H4 (uji `*/2`, journal `CMD`) sudah cukup.

---

## Langkah 6 — Bukti cron berjalan sendiri (📸 S18, R09, R10)

Setelah minimal 2 run cron (misalnya cron dipasang 19.20, cek setelah 21.00):
```bash
sudo journalctl -u cron --since today --no-pager | grep 'CMD (/opt/weatherflow/scripts/run_pipeline.sh'
sudo grep -E '=== (mulai|selesai)' /opt/weatherflow/logs/pipeline.log | tail -6
sudo tail -2 /opt/weatherflow/logs/cron.log
```
**Diharapkan:**
```
Dec 1x 20:00:01 debian CRON[…]: (weatherflow) CMD (/opt/weatherflow/scripts/run_pipeline.sh >> /opt/weatherflow/logs/cron.log 2>&1)
Dec 1x 21:00:01 debian CRON[…]: (weatherflow) CMD (/opt/weatherflow/scripts/run_pipeline.sh >> /opt/weatherflow/logs/cron.log 2>&1)
… [INFO] [run=2026121xT200001] [run_pipeline] === mulai run, RUN_DATE=2026-12-1x ===
… [INFO] [run=2026121xT200001] [run_pipeline] === selesai: STATUS=OK DATA_SOURCE=api (… s) ===
… [INFO] [run=2026121xT210001] [run_pipeline] === mulai run, RUN_DATE=2026-12-1x ===
… [INFO] [run=2026121xT210001] [run_pipeline] === selesai: STATUS=OK DATA_SOURCE=api (… s) ===
…
STATUS=OK DATA_SOURCE=api FAILED_STEP=- DURATION=…s
```
`RUN_ID` yang berakhiran `0000`–`0005` di jam berurutan adalah run dari cron. Run manual (Langkah 1.1) punya menit lain.

> 📸 **S18 — Screenshot wajib (R09, R10).** Isi layar: ketiga perintah dan output Langkah 6 (minimal 2 run cron di jam berurutan). Nama file: `S18_marvin_cron_log.png`.

Setelah S18 tersimpan, crontab di VM-mu boleh dibiarkan atau dihapus (`sudo crontab -u weatherflow -r`). Jadwal asli untuk demo berjalan di VM integrasi.

**Contoh jawaban Q&A — "Bagaimana jika cron menjalankan pipeline saat deploy sedang berjalan?"** `run_pipeline.sh` memakai kunci `flock` pada `logs/pipeline.lock`. Run dari cron memakai `WF_LOCK_WAIT=0`, jadi jika kunci sedang dipakai, run itu langsung batal dengan WARN dan exit 1. Deploy memakai `WF_LOCK_WAIT=120`, jadi deploy menunggu sampai run cron selesai. Dua pipeline tidak pernah menulis data yang sama secara bersamaan.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `git switch main`: `invalid reference: main` | `origin/main` belum diambil | `sudo -u weatherflow git fetch origin`, lalu ulangi |
| `deploy harus dijalankan sebagai weatherflow` | `sudo -u weatherflow` terlewat | Ulangi dengan `sudo -u weatherflow ./scripts/deploy.sh` |
| `cron.log` belum ada | Belum lewat menit 0 sejak crontab dipasang | Tunggu run pertama; cek `date` |
| Journal tidak memuat `CMD` | VM sempat mati, atau crontab belum terpasang | `sudo crontab -u weatherflow -l`; `systemctl status cron` |
| Kolom sistem di `resource.log` kosong | `top` gagal dibaca saat itu | Lihat `[WARN] resource: …` di `pipeline.log`; kirim ke grup |
| Langkah 5: `cp: cannot stat … access_summary.csv` | Backup diambil sebelum file itu ada | Ulangi Langkah 5 dari baris `backup.sh` |

## Checklist akhir H5

- [ ] `/opt/weatherflow` di VM-mu di branch `main`; `deploy.sh` → `deploy OK`.
- [ ] Audit permission: 10 uji di tabel 3.2 sesuai.
- [ ] Latihan pemulihan: `PULIH: data/clean identik dengan backup`.
- [ ] 📸 S18 (minimal 2 run cron) dan S19 tersimpan di Drive.
- [ ] PR CSS dan PR rilis Favian di-review; rilis di-merge dengan **Create a merge commit**.
- [ ] Laporan harian dikirim ke grup.

**Persiapan H6:** tulis bagian laporan System Administrator: user dan permission, SSH key untuk backup, cron, log, dan monitoring sumber daya, dengan bukti S06–S08, S10–S12, S18, S19.
