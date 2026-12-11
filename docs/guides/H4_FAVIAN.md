# H4 — Favian (DevOps Engineer)

**Tanggal:** Jumat, 11 Desember 2026 (sesi pertama; H5 menyusul di hari yang sama) · **Waktu:** ±2 jam (dibagi 3 bagian) · **Branch:** tidak ada branch baru; kamu membuat 2 PR rilis `dev` → `main`
**Reviewer PR-mu:** Marvin · **Kamu me-review:** PR Kia (`feature/de-pipeline-dashboard`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| Hasil | Bukti |
|---|---|
| `main` berisi semua kode H2–H4, dengan tag `v0.2.0`–`v0.5.0` | `git tag -n`, halaman Tags di GitHub |
| `/opt/weatherflow` di VM integrasi (user `weatherflow`, branch `main`) | `setup_system.sh` selesai tanpa `[GAGAL]` |
| Auto-deploy asli: `git pull origin main` → `post-merge` → `deploy.sh` → pipeline | 📸 S15 |
| Dashboard asli di `http://192.168.26.10` | 📸 S14 |
| Cron terpasang di VM integrasi, backup pertama sukses | `crontab -l`, `backup.status` |
| Riwayat Git dengan branch dan PR | 📸 S17 |

**Selesai jika:** semua bagian di bawah selesai, 3 screenshot wajib (📸 S14, S15, S17) tersimpan, PR Kia sudah di-review, dan semua PR H4 sudah di-merge.

Pekerjaanmu bergantung pada PR anggota lain, jadi sesimu dibagi 3 bagian:

| Bagian | Kapan | Perkiraan waktu |
|---|---|---|
| A. Rilis pertama + setup VM integrasi | Awal sesi | 40 menit |
| B. Review PR Kia | Setelah Kia membuat PR | 25 menit |
| C. Rilis kedua + auto-deploy asli + cron + tag | Setelah PR Kia **dan** Marvin di-merge ke `dev` | 50 menit |

**Screenshot:** simpan di Google Drive tim, folder `Laporan WeatherFlow/Screenshot Laporan/`, dengan nama file yang tertulis di setiap tanda 📸.

---

## Bagian A — Rilis pertama dan setup VM integrasi

### A0. Persiapan

```bash
echo "$WF_HOME"                    # harus /home/favian/weatherflow
cd ~/weatherflow
git switch dev
git pull origin dev
git log --oneline -1               # merge PR panduan H4
```

### A1. PR rilis pertama (`dev` → `main`)

`main` masih berisi skeleton awal (`v0.1.0`). Semua kode H2–H3 sudah di-review di `dev`, jadi sekarang dinaikkan ke `main`.

1. Buka `https://github.com/favianzd/mp-wsoj/compare/main...dev`, lalu klik **Create pull request**.
2. Judul: `release: H2–H3 (ingest, transform, arsip, deploy hook)`.
3. Deskripsi:
   ```
   Rilis isi dev ke main: PR #3–#12 (ingest, template dashboard, common.sh,
   transform, arsip, setup_system, deploy hook, panduan). Semua sudah di-review di dev.
   Merge dengan "Create a merge commit" (bukan squash/rebase), supaya tag
   v0.2.0 dan v0.3.0 bisa dipasang di merge commit PR #6 dan #11.
   ```
4. Reviewer: **Marvin**. Kirim pesan ke grup agar Marvin me-review sekarang.

> **PERHATIAN:** PR `dev` → `main` harus di-merge dengan **Create a merge commit**. Squash membuat isi `main` sama, tetapi riwayatnya berbeda dari `dev`. Akibatnya merge commit yang akan diberi tag tidak ada di `main`, dan PR rilis kedua bisa konflik.

### A2. Sambil menunggu: cek kondisi VM integrasi

```bash
id weatherflow                                    # "no such user" (setup belum pernah dijalankan di VM ini)
ls /opt
sudo apache2ctl -S 2>&1 | grep -i weatherflow     # vhost K22 aktif
curl -sI http://localhost/ | head -1              # HTTP/1.1 200 OK
```

### A3. Setelah Marvin merge: cek `main` dan pasang tag `v0.2.0`, `v0.3.0`

```bash
cd ~/weatherflow
git fetch origin --tags
git log --oneline -1 origin/main
git merge-base --is-ancestor 63b4cae origin/main && echo "63b4cae (PR #6) ada di main"
git merge-base --is-ancestor 809b62d origin/main && echo "809b62d (PR #11) ada di main"
```
**Diharapkan:** `Merge pull request #<nomor> from favianzd/dev`, lalu dua baris `ada di main`. Jika satu baris tidak muncul, PR di-merge dengan squash. Berhenti dan kirim output ke grup.

```bash
git tag -a v0.2.0 63b4cae -m "Ingestion + network check"
git tag -a v0.3.0 809b62d -m "Cleaning, CSV, statistik, arsip"
git push origin v0.2.0 v0.3.0
git tag -n
```
**Diharapkan:** `git tag -n` menampilkan `v0.1.0`, `v0.2.0`, dan `v0.3.0` dengan pesannya.

| Tag | Commit | Isi (ARCHITECTURE.md §8.1) |
|---|---|---|
| `v0.2.0` | `63b4cae` merge PR #6 | Ingestion + network check |
| `v0.3.0` | `809b62d` merge PR #11 | Cleaning, CSV, statistik, arsip (H3 terakhir di-merge) |

### A4. Jalankan `setup_system.sh` (buatan Marvin) di VM integrasi

```bash
cd ~/weatherflow
sudo ./scripts/admin/setup_system.sh
```
Tanpa `--branch`, script meng-clone branch **`main`** ke `/opt/weatherflow`.

**Diharapkan:** bagian `== 0.` sampai `== 5.` hanya berisi `[OK]` dan `[INFO]`, lalu:
```
Setup selesai.
uid=…(weatherflow) gid=…(weatherflow) groups=…(weatherflow),4(adm)
drwxr-xr-x … weatherflow weatherflow … /opt/weatherflow
drwxr-x--- … weatherflow weatherflow … /opt/weatherflow/data
drwxr-x--- … weatherflow weatherflow … /opt/weatherflow/logs
drwxr-xr-x … weatherflow www-data    … /var/www/html
```

**Verifikasi:**
```bash
cd /opt/weatherflow
sudo -u weatherflow git branch --show-current                    # main
sudo -u weatherflow git log --oneline -1                         # sama dengan origin/main di A3
sudo -u weatherflow git config core.hooksPath                    # hooks
sudo -u weatherflow ./scripts/check_network.sh 2>/dev/null | tail -1   # HASIL: ONLINE
./scripts/check_network.sh; echo "exit=$?"                       # Permission denied, exit=126
```
Perintah terakhir dijalankan sebagai `favian`, jadi harus ditolak (R12).

> **CATATAN:** Dashboard di `http://192.168.26.10` belum berubah. `run_pipeline.sh` dan `render_dashboard.sh` baru masuk `main` di Bagian C.

---

## Bagian B — Review PR Kia (`feature/de-pipeline-dashboard`)

PR ini berisi `render_dashboard.sh` dan `run_pipeline.sh`. Uji di mode pengembangan (`~/weatherflow`, user `favian`).

```bash
cd ~/weatherflow
git fetch origin
git switch feature/de-pipeline-dashboard

./scripts/run_pipeline.sh 2>/dev/null; echo "exit=$?"
API_HOST=offline.invalid ./scripts/run_pipeline.sh 2>/dev/null; echo "exit=$?"
WF_APACHE_LOG=/tidak/ada.log ./scripts/run_pipeline.sh 2>/dev/null; echo "exit=$?"
./scripts/run_pipeline.sh 2>/dev/null; echo "exit=$?"
cat logs/last_run.status
grep -c '{{' tmp/www/index.html
find data tmp -name '*.tmp'
git ls-files -s scripts/run_pipeline.sh scripts/render_dashboard.sh
```
**Diharapkan:**
```
STATUS=OK DATA_SOURCE=api FAILED_STEP=- DURATION=…s
exit=0
STATUS=DEGRADED DATA_SOURCE=fallback FAILED_STEP=- DURATION=…s
exit=0
STATUS=FAIL DATA_SOURCE=api FAILED_STEP=fetch_access_log DURATION=…s
exit=1
STATUS=OK DATA_SOURCE=api FAILED_STEP=- DURATION=…s
exit=0
RUN_ID=…
STATUS=OK
…
0
100755 … scripts/render_dashboard.sh
100755 … scripts/run_pipeline.sh
```
`find` tidak menampilkan apa pun.

**Lihat tampilannya dari Windows:**
```bash
sudo rm -rf /var/www/html/preview && sudo cp -r tmp/www /var/www/html/preview && sudo chmod -R a+rX /var/www/html/preview
```
`chmod -R a+rX` wajib. `tmp/www` dibuat pipeline dengan `umask 027`, jadi foldernya bermode `750`. `cp -r` menyalin mode itu, sehingga Apache (`www-data`) tidak bisa masuk folder dan menampilkan **403 Forbidden**. `a+rX` memberi izin baca untuk file dan izin masuk untuk folder.

Buka `http://192.168.26.10/preview/`. Periksa: grafik 24 batang, badge `Pipeline OK`, tabel per jam, panel kesehatan, dan tautan unduh CSV.
Lalu hapus: `sudo rm -rf /var/www/html/preview`.

**Daftar periksa:**
- [ ] 4 run sesuai output di atas.
- [ ] Tampilan preview benar.
- [ ] Deskripsi PR memuat output `run_pipeline.sh` dan hasil uji lock dari VM Kia.
- [ ] Kedua script `100755`.

Jika semua tercentang: **Approve** → **Merge pull request**. Lalu `git switch dev && git pull origin dev`.

---

## Bagian C — Rilis kedua, auto-deploy asli, cron, dan tag

Mulai bagian ini setelah PR Kia **dan** PR Marvin (`feature/sa-backup-cron`) sudah di-merge ke `dev`.
```bash
cd ~/weatherflow
git switch dev && git pull origin dev
ls scripts/run_pipeline.sh scripts/render_dashboard.sh scripts/backup.sh scripts/restore.sh config/weatherflow.cron
```

### C1. PR rilis kedua

Sama seperti A1, dengan judul `release: H4 (pipeline, dashboard, backup, cron)` dan deskripsi yang menyebut PR H4 Kia dan Marvin. Reviewer: **Marvin**, merge dengan **Create a merge commit**.

> **CATATAN:** H5 dikerjakan di hari yang sama. Selesaikan C2–C6 sebelum anggota mulai H5, karena uji H5 memakai VM integrasi yang sudah ter-deploy. Jika rilis kedua tertunda, kabari grup.

### C2. Auto-deploy asli (R17, R18)

Ini bukti utama hook. Tarik `main` sebagai user `weatherflow` di `/opt/weatherflow`:
```bash
cd /opt/weatherflow
sudo -u weatherflow git pull origin main
```
**Diharapkan** (urutan penting, angka berbeda):
```
From https://github.com/favianzd/mp-wsoj
 * branch            main       -> FETCH_HEAD
Updating <lama>..<baru>
Fast-forward
 config/weatherflow.cron       | …
 scripts/backup.sh             | …
 scripts/render_dashboard.sh   | …
 scripts/restore.sh            | …
 scripts/run_pipeline.sh       | …
 …
post-merge: branch 'main' diperbarui, menjalankan scripts/deploy.sh
… [INFO] … [deploy] mulai deploy main@<baru>
… [INFO] … [deploy] permission script diterapkan (700/600)
… [INFO] … [deploy] style.css disalin ke /var/www/html
… [INFO] … [run_pipeline] === mulai run, RUN_DATE=2026-12-11 ===
… (check_network, fetch_weather, transform, access log, arsip, render)
… [INFO] … [run_pipeline] === selesai: STATUS=OK DATA_SOURCE=api (… s) ===
STATUS=OK DATA_SOURCE=api FAILED_STEP=- DURATION=…s
… [INFO] … [deploy] deploy OK (<baru>, …s) -> logs/deploy.log
post-merge: deploy selesai (exit 0), lihat logs/deploy.log
```
Lalu:
```bash
sudo tail -1 logs/deploy.log
sudo grep '=== selesai' logs/pipeline.log | tail -1
ls -l /var/www/html
```
**Diharapkan:** `… commit=<baru> branch=main status=OK pipeline=exit0 duration=…s`, satu baris `=== selesai: STATUS=OK …`, lalu `datasets/`, `index.html`, dan `style.css` milik `weatherflow`.

> 📸 **S15 — Screenshot wajib (R17, R18).** Isi layar: perintah `git pull` dan seluruh output C2 (boleh 2 gambar jika panjang). Nama file: `S15_favian_autodeploy.png`.

### C3. Dashboard dari Windows

Buka `http://192.168.26.10` di browser Windows (tekan `Ctrl+F5` agar tidak memakai cache). Periksa: badge `Pipeline OK`, `Diperbarui` = waktu C2, grafik 24 batang, statistik akses, panel server, dan tautan unduh CSV.

> 📸 **S14 — Screenshot wajib (R14, R15, R27).** Isi: dashboard **satu halaman penuh** (Firefox: klik kanan → *Take Screenshot* → *Save full page*; Edge: `Ctrl+Shift+S` → *Capture full page*). Tangkapan halaman penuh tidak memuat address bar, jadi tulis URL `http://192.168.26.10` di keterangan gambar laporan. Nama file: `S14_favian_dashboard.png`.

### C4. Pasang cron dan jalankan backup pertama

```bash
cd /opt/weatherflow
sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
sudo crontab -u weatherflow -l | grep -v '^#' | grep -v '^$'
sudo -H -u weatherflow ./scripts/backup.sh
sudo -u weatherflow ./scripts/render_dashboard.sh >/dev/null 2>&1
```
**Diharapkan:** 5 baris aktif crontab, lalu `BACKUP_STATUS=OK files_transferred=… target=wfbackup@localhost:weatherflow-backup`. Muat ulang dashboard: panel kesehatan menampilkan `Backup terakhir OK`.

Setelah lewat menit 0 jam berikutnya, cek bahwa cron menjalankan pipeline sendiri:
```bash
sudo tail -2 /opt/weatherflow/logs/cron.log
```
**Diharapkan:** `=== selesai: STATUS=OK …` dan ringkasan `STATUS=OK …` dengan waktu tepat di menit 0. Bukti lengkap selama beberapa jam (📸 S18) diambil Marvin di H5.

### C5. Tag `v0.4.0` dan `v0.5.0`

```bash
cd ~/weatherflow
git fetch origin --tags
M="$(git log --merges --format=%h -1 --grep='sa-backup-cron' origin/main)"
R="$(git log --merges --format=%h -1 origin/main)"
git show -s --oneline "$M" "$R"
```
**Diharapkan:** baris pertama `Merge pull request #… from favianzd/feature/sa-backup-cron`, baris kedua `Merge pull request #… from favianzd/dev` (rilis kedua).
```bash
git tag -a v0.4.0 "$M" -m "Cron, permission, resource, backup"
git tag -a v0.5.0 "$R" -m "Dashboard + auto-deploy"
git push origin v0.4.0 v0.5.0
git tag -n
```

### C6. Bukti riwayat Git (R16)

```bash
git log --graph --oneline --decorate -16 origin/main
```
Buka juga `https://github.com/favianzd/mp-wsoj/pulls?q=is%3Apr+is%3Aclosed`.

> 📸 **S17 — Screenshot wajib (R16).** Isi: satu layar output `git log --graph` (16 commit sudah cukup, tidak perlu scroll). Yang harus terlihat: merge rilis `dev` → `main` (#13, #16), merge `feature/*` → `dev` (#14, #15, #11), dan tag `v0.3.0`–`v0.5.0`. Tambahkan daftar PR closed di GitHub (2 gambar boleh). Nama file: `S17_favian_git_history.png`.

> **CATATAN:** 📸 S16 (tampilan sebelum dan sesudah perubahan CSS lewat `main`) dipindah ke H5. Uji itu butuh satu perubahan CSS kecil lewat PR, dan waktunya tidak cukup hari ini.

---

## Penjelasan

**Alur rilis dan deploy:**
```
feature/* ──PR──► dev ──PR rilis (merge commit)──► main
                                                    │
          sudo -u weatherflow git pull origin main  ▼  (di /opt/weatherflow)
                 └─► hooks/post-merge (branch main + user weatherflow?)
                       └─► scripts/deploy.sh
                             ├─ chmod 700/600
                             ├─ style.css → /var/www/html
                             ├─ run_pipeline.sh (WF_LOCK_WAIT=120) → index.html baru
                             └─ 1 baris di logs/deploy.log
```

| Keputusan | Alasan |
|---|---|
| Tag dipasang di merge commit lama, bukan di ujung `main` | Tag menunjukkan versi saat fitur itu selesai di-review. Dengan merge commit, commit lama tetap ada di riwayat `main` |
| `git pull` dijalankan sebagai `weatherflow` | Repo `/opt` dan semua file runtime milik `weatherflow`. Hook hanya deploy jika user-nya `weatherflow`, jadi `git pull` oleh user lain tidak mengubah situs |
| Fast-forward tetap memicu `post-merge` | `git pull` = `fetch` + `merge`. Merge fast-forward tetap menjalankan hook `post-merge` |
| Render ulang setelah backup pertama | Dashboard membaca `backup.status` saat render. Tanpa render, badge backup baru berubah di run cron berikutnya |

**Contoh jawaban Q&A — "Bagaimana perubahan kode sampai ke website?"** Anggota membuat PR ke `dev`, lalu di-review dan di-merge. Rilis dibuat dengan PR `dev` → `main`. Di server, user `weatherflow` menjalankan `git pull origin main`. Git lalu menjalankan hook `post-merge`. Hook memastikan branch-nya `main` dan user-nya `weatherflow`, lalu memanggil `deploy.sh`. `deploy.sh` memperbarui permission dan CSS, menjalankan pipeline untuk membuat `index.html` baru, dan mencatat hasilnya di `deploy.log`.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `setup_system.sh`: `[GAGAL] perintah belum ada: …` | Paket kurang | `sudo apt install <paket>` sesuai pesan, lalu ulangi |
| `setup_system.sh`: `[GAGAL] SSH … gagal tanpa password` | Service SSH atau `authorized_keys` bermasalah | `sudo tail /var/log/auth.log`; jalankan ulang setup (idempoten) |
| `git pull` tidak mencetak `post-merge: …` | `Already up to date.` (tidak ada merge) atau `core.hooksPath` kosong | `sudo -u weatherflow git log --oneline -1 origin/main`; `sudo -u weatherflow git config core.hooksPath` |
| `post-merge: user 'favian' bukan 'weatherflow'` | `git pull` tanpa `sudo -u weatherflow` | Ulangi dengan `sudo -u weatherflow git pull origin main`. Karena `main` sudah terbaru, jalankan deploy manual: `sudo -u weatherflow ./scripts/deploy.sh` |
| `deploy … status=FAIL pipeline=exit1` | Salah satu tahap pipeline gagal | `sudo grep -E 'WARN\|ERROR' logs/pipeline.log \| tail -5` |
| `pipeline lain masih berjalan` saat deploy | Cron menjalankan pipeline lebih dari 120 detik | Tunggu, lalu `sudo -u weatherflow ./scripts/deploy.sh` |
| Dashboard di Windows masih halaman lama | Cache browser | `Ctrl+F5` |
| Tag ditolak saat push: `already exists` | Tag sudah pernah di-push | `git ls-remote --tags origin`; jangan menimpa tag |

## Checklist akhir H4

- [ ] Rilis pertama di-merge dengan merge commit; tag `v0.2.0`, `v0.3.0` di-push.
- [ ] `setup_system.sh` di VM integrasi tanpa `[GAGAL]`; `/opt/weatherflow` di branch `main`.
- [ ] PR Kia di-review dan di-merge.
- [ ] Rilis kedua di-merge; `git pull` memicu deploy; `deploy.log` `status=OK`.
- [ ] Dashboard asli tampil dari Windows.
- [ ] Cron terpasang; backup pertama `OK`; run cron pertama tercatat di `cron.log`.
- [ ] Tag `v0.4.0`, `v0.5.0` di-push.
- [ ] 📸 S14, S15, S17 tersimpan di Drive.
- [ ] Laporan ketiga anggota dikumpulkan dan dikirim ke Claude Code untuk panduan H5.
