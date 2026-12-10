# H4 — Marvin (System Administrator)

**Tanggal:** Jumat, 11 Desember 2026 (sesi pertama; H5 menyusul di hari yang sama) · **Waktu:** ±2 jam · **Branch:** `feature/sa-backup-cron`
**Reviewer PR-mu:** Kia · **Kamu me-review:** PR rilis Favian (`dev` → `main`), bisa 2 kali hari ini
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `scripts/backup.sh` | Salin `data/clean/` dan `data/archive/` ke user `wfbackup` lewat rsync + SSH key, tanpa password; tulis `logs/backup.status` (R13, R26) |
| `scripts/restore.sh` | Ambil kembali backup ke folder uji, lalu bandingkan dengan data asli memakai `diff -r` (R13) |
| `config/weatherflow.cron` | Jadwal user `weatherflow`: pipeline setiap jam, backup setiap 6 jam (R09) |

**Selesai jika:** backup sukses tanpa prompt password, restore `IDENTIK`, cron terbukti berjalan sendiri, 3 screenshot wajib (📸 S10–S12) tersimpan, dan PR dibuat.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan | 5 menit |
| 1. Buat 3 file + uji di mode pengembangan | 20 menit |
| 2. Push, lalu pindahkan `/opt/weatherflow` ke branch-mu | 10 menit |
| 3. Backup dan restore sebagai `weatherflow` | 30 menit |
| 4. Pasang dan uji cron | 25 menit |
| 5. Kembalikan `/opt`, buat PR | 10 menit |
| 6. Review PR rilis Favian | 10 menit |

---

## Langkah 0 — Persiapan

```bash
echo "$WF_HOME"                    # harus /home/<user>/weatherflow
cd ~/weatherflow
git switch dev
git pull origin dev
git switch -c feature/sa-backup-cron
(cd /opt/weatherflow && sudo -u weatherflow git branch --show-current)   # dev (dari setup_system --branch dev di H3)
```
Jika `echo "$WF_HOME"` kosong, jalankan Langkah 0.2 di [H2_MARVIN.md](H2_MARVIN.md) lebih dulu.

**Cara menempel kode:** sama seperti H2–H3. Salin seluruh blok, lalu tempel di terminal, di folder `~/weatherflow`.

**Screenshot:** simpan di Google Drive tim, folder `Laporan WeatherFlow/Screenshot Laporan/`, dengan nama file yang tertulis di setiap tanda 📸. Jangan tampilkan isi kunci privat (`wf_backup_ed25519` tanpa `.pub`).

---

## Langkah 1 — Buat 3 file

**1.1 `scripts/backup.sh`:**
```bash
cat > scripts/backup.sh <<'WF_EOF'
#!/usr/bin/env bash
# backup.sh — salin data bersih dan arsip ke user lain lewat rsync + SSH key (tanpa password).
# Input : $WF_DATA_DIR/clean/, $WF_DATA_DIR/archive/, kunci $BACKUP_SSH_KEY
# Output: <BACKUP_SSH_USER>@<BACKUP_SSH_HOST>:<BACKUP_DEST_DIR>/clean/ dan .../archive/,
#         $WF_LOG_DIR/backup.status (§6.3)
# Exit  : 0 = sukses, 2 = dependency, 6 = backup/SSH gagal
# Dijalankan sebagai user weatherflow (cron tiap 6 jam, K11):
#   sudo -u weatherflow /opt/weatherflow/scripts/backup.sh
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §7.2.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd rsync ssh date

target="$BACKUP_SSH_USER@$BACKUP_SSH_HOST:$BACKUP_DEST_DIR/"

# write_backup_status <OK|FAIL>: tulis logs/backup.status secara atomik.
write_backup_status() {
    local tmp
    wf_tmpfile tmp "$WF_LOG_DIR/backup.status"
    printf 'BACKUP_STATUS=%s\nBACKUP_AT=%s\nBACKUP_TARGET=%s\n' \
        "$1" "$(date +%Y-%m-%dT%H:%M:%S%:z)" "${target%/}" > "$tmp"
    wf_commit "$tmp" "$WF_LOG_DIR/backup.status"
}

# backup_fail <pesan>: catat FAIL di status dan log, lalu keluar dengan exit 6.
backup_fail() {
    write_backup_status FAIL
    die "$E_BACKUP" "$1"
}

[[ -r "$BACKUP_SSH_KEY" ]] || backup_fail "kunci SSH tidak bisa dibaca: $BACKUP_SSH_KEY (jalankan sebagai weatherflow)"

# Folder sumber harus ada; rsync gagal jika sumber tidak ditemukan.
ensure_dir "$WF_DATA_DIR/clean"
ensure_dir "$WF_DATA_DIR/archive"

log_info "backup ke $target dimulai"
# -a  : arsip (rekursif, pertahankan waktu dan permission)
# -z  : kompres saat transfer
# Sumber TANPA "/" di akhir → tujuan berisi folder clean/ dan archive/ (tidak tercampur).
# Tanpa --delete: data yang sudah diarsipkan/dihapus di sumber tetap aman di backup.
# BatchMode=yes: jika kunci ditolak, SSH langsung gagal, tidak menunggu password.
rsync_rc=0
rsync_stats="$(rsync -az --stats \
    -e "ssh -i $BACKUP_SSH_KEY -o BatchMode=yes -o ConnectTimeout=10" \
    "$WF_DATA_DIR/clean" "$WF_DATA_DIR/archive" "$target" 2>&1)" || rsync_rc=$?

if (( rsync_rc != 0 )); then
    log_error "rsync: $(tail -1 <<< "$rsync_stats")"
    backup_fail "rsync gagal (exit $rsync_rc). Cek: sudo -u weatherflow ssh -i $BACKUP_SSH_KEY -o BatchMode=yes $BACKUP_SSH_USER@$BACKUP_SSH_HOST true"
fi

sent_files="$(awk -F': ' '/Number of regular files transferred/ { print $2 }' <<< "$rsync_stats")"
write_backup_status OK
log_info "backup OK: ${sent_files:-0} file baru/berubah dikirim ke ${target%/}"
echo "BACKUP_STATUS=OK files_transferred=${sent_files:-0} target=${target%/}"
WF_EOF
chmod +x scripts/backup.sh
```

**1.2 `scripts/restore.sh`:**
```bash
cat > scripts/restore.sh <<'WF_EOF'
#!/usr/bin/env bash
# restore.sh — ambil kembali backup dari user wfbackup ke folder UJI, lalu bandingkan dengan data asli.
# Pemakaian: restore.sh [folder_tujuan]    (default: $WF_HOME/tmp/restore-<RUN_ID>)
# Folder data asli ($WF_DATA_DIR) sengaja ditolak sebagai tujuan, supaya restore tidak menimpa data live.
# Output: folder_tujuan/clean/, folder_tujuan/archive/; hasil diff -r di stdout
# Exit  : 0 = restore berhasil (lihat baris DIFF untuk hasil perbandingan), 2 = tujuan ditolak, 6 = rsync/SSH gagal
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §7.2.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd rsync ssh diff

dest="${1:-$WF_HOME/tmp/restore-$RUN_ID}"
ensure_dir "$dest"
dest="$(cd "$dest" && pwd)"
live="$(cd "$WF_DATA_DIR" 2>/dev/null && pwd || true)"
[[ "$dest" != "$live" ]] || die "$E_CONFIG" "tujuan restore tidak boleh folder data asli ($WF_DATA_DIR)"

source_remote="$BACKUP_SSH_USER@$BACKUP_SSH_HOST:$BACKUP_DEST_DIR/"
log_info "restore dari $source_remote ke $dest"
rsync -az -e "ssh -i $BACKUP_SSH_KEY -o BatchMode=yes -o ConnectTimeout=10" "$source_remote" "$dest/" \
    || die "$E_BACKUP" "rsync restore gagal dari $source_remote"

# Bandingkan hasil restore dengan data asli. Perbedaan bisa wajar jika ada run baru setelah backup.
for part in clean archive; do
    if [[ ! -d "$WF_DATA_DIR/$part" ]]; then
        echo "DIFF $part: folder asli tidak ada, dilewati"
    elif diff_out="$(diff -r "$WF_DATA_DIR/$part" "$dest/$part" 2>&1)"; then
        echo "DIFF $part: IDENTIK"
        log_info "restore $part identik dengan data asli"
    else
        echo "DIFF $part: BERBEDA ($(grep -c '' <<< "$diff_out") baris perbedaan)"
        printf '%s\n' "$diff_out" | head -10
        log_warn "restore $part berbeda dengan data asli (wajar jika ada run baru setelah backup terakhir)"
    fi
done
echo "RESTORE_DIR=$dest"
WF_EOF
chmod +x scripts/restore.sh
```

**1.3 `config/weatherflow.cron`:**
```bash
cat > config/weatherflow.cron <<'WF_EOF'
# weatherflow.cron — jadwal otomatis untuk user weatherflow (K9, K11).
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §2, §7.
#
# Pasang (menggantikan seluruh crontab user weatherflow):
#   sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
# Periksa:
#   sudo crontab -u weatherflow -l
#
# Format: menit jam tanggal bulan hari-dalam-minggu perintah
# Cron memakai environment minimal, jadi SHELL dan PATH ditulis eksplisit.
# HOME diisi cron dari /etc/passwd (/home/weatherflow), dipakai backup.sh untuk SSH key.
SHELL=/bin/bash
PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
MAILTO=""

# Pipeline setiap jam, menit 0
0 * * * * /opt/weatherflow/scripts/run_pipeline.sh >> /opt/weatherflow/logs/cron.log 2>&1

# Backup setiap 6 jam, menit 30 (00:30, 06:30, 12:30, 18:30)
30 */6 * * * /opt/weatherflow/scripts/backup.sh >> /opt/weatherflow/logs/cron.log 2>&1
WF_EOF
```

**1.4 Uji di mode pengembangan** (user-mu sendiri tidak punya kunci backup, jadi hasilnya harus gagal dengan rapi):
```bash
bash -n scripts/backup.sh && bash -n scripts/restore.sh && echo "sintaks OK"
./scripts/backup.sh; echo "exit=$?"
cat logs/backup.status
./scripts/restore.sh "$WF_HOME/data"; echo "exit=$?"
```
**Diharapkan:**
```
sintaks OK
… [ERROR] … [backup] kunci SSH tidak bisa dibaca: /home/<user>/.ssh/wf_backup_ed25519 (jalankan sebagai weatherflow)
exit=6
BACKUP_STATUS=FAIL
BACKUP_AT=2026-12-11T…+07:00
BACKUP_TARGET=wfbackup@localhost:weatherflow-backup
… [ERROR] … [restore] tujuan restore tidak boleh folder data asli (/home/<user>/weatherflow/data)
exit=2
```
Exit `6` adalah kode `E_BACKUP` dari `common.sh`. `backup.status` tetap ditulis saat gagal, supaya dashboard menampilkan badge merah.

Hapus status uji ini: `rm logs/backup.status`.

---

## Langkah 2 — Push, lalu pindahkan `/opt/weatherflow` ke branch-mu

Backup asli harus diuji sebagai user `weatherflow`, karena hanya user itu yang punya kunci SSH. Caranya: push branch-mu, lalu clone di `/opt/weatherflow` (dibuat `setup_system.sh` di H3) pindah ke branch itu.

```bash
git add scripts/backup.sh scripts/restore.sh
git commit -m "feat(backup): backup dan restore lewat rsync + SSH key"
git add config/weatherflow.cron
git commit -m "feat(cron): jadwal pipeline tiap jam dan backup tiap 6 jam"
git push -u origin feature/sa-backup-cron

cd /opt/weatherflow
sudo -u weatherflow git fetch origin
sudo -u weatherflow git switch feature/sa-backup-cron
sudo -u weatherflow chmod 700 scripts/backup.sh scripts/restore.sh
sudo -u weatherflow git log --oneline -1
```
**Diharapkan:** `Switched to a new branch 'feature/sa-backup-cron'`, lalu commit `feat(cron): …` di baris terakhir.

> **CATATAN:** `chmod 700` diperlukan karena file baru dari Git dibuat dengan mode `755`. `core.fileMode false` (H3) membuat Git tidak menganggap perubahan mode ini sebagai perubahan file. Di VM integrasi, `deploy.sh` (Favian) melakukan `chmod` ini otomatis.

---

## Langkah 3 — Backup dan restore sebagai `weatherflow`

**3.1 Siapkan data di `/opt`.** Backup butuh isi `data/clean/`:
```bash
cd /opt/weatherflow
for s in fetch_weather transform_weather fetch_access_log transform_access_log; do
    sudo -u weatherflow ./scripts/$s.sh >/dev/null 2>&1 && echo "OK    $s" || echo "GAGAL $s"
done
sudo ls /opt/weatherflow/data/clean/"$(date +%F)"
```
**Diharapkan:** 4 baris `OK`, lalu `access_summary.csv  weather_hourly.csv  weather_summary.csv`.

**3.2 Backup:**
```bash
sudo -H -u weatherflow ./scripts/backup.sh; echo "exit=$?"
sudo cat logs/backup.status
sudo find /home/wfbackup/weatherflow-backup -maxdepth 2 | sort
sudo ls -l /home/wfbackup/weatherflow-backup/clean/"$(date +%F)"/
```
**Diharapkan** (tanpa pertanyaan password):
```
… [INFO] … [backup] backup ke wfbackup@localhost:weatherflow-backup/ dimulai
… [INFO] … [backup] backup OK: 3 file baru/berubah dikirim ke wfbackup@localhost:weatherflow-backup
BACKUP_STATUS=OK files_transferred=3 target=wfbackup@localhost:weatherflow-backup
exit=0
BACKUP_STATUS=OK
BACKUP_AT=2026-12-11T…+07:00
BACKUP_TARGET=wfbackup@localhost:weatherflow-backup
/home/wfbackup/weatherflow-backup
/home/wfbackup/weatherflow-backup/archive
/home/wfbackup/weatherflow-backup/clean
/home/wfbackup/weatherflow-backup/clean/2026-12-11
-rw-r----- 1 wfbackup wfbackup … access_summary.csv
-rw-r----- 1 wfbackup wfbackup … weather_hourly.csv
-rw-r----- 1 wfbackup wfbackup … weather_summary.csv
```
Jumlah file dan tanggal bisa berbeda jika `data/clean/` punya lebih dari satu tanggal. Yang penting: tidak ada prompt password, `exit=0`, dan pemilik file di tujuan adalah `wfbackup`.

> 📸 **S10 — Screenshot wajib (R13, R26).** Isi layar: perintah dan output Langkah 3.2. Nama file: `S10_marvin_backup.png`.

**3.3 Jalankan backup sekali lagi:**
```bash
sudo -H -u weatherflow ./scripts/backup.sh 2>/dev/null
```
**Diharapkan:** `BACKUP_STATUS=OK files_transferred=0 …`. rsync hanya mengirim file yang baru atau berubah (**incremental**). Karena data belum berubah, tidak ada file yang dikirim.

**3.4 Restore ke folder uji dan bandingkan:**
```bash
sudo -H -u weatherflow ./scripts/restore.sh; echo "exit=$?"
R="$(sudo sh -c 'ls -d /opt/weatherflow/tmp/restore-*' | tail -1)"
sudo diff -r /opt/weatherflow/data/clean "$R/clean" && echo "diff -r clean: tidak ada perbedaan"
```
**Diharapkan:**
```
… [INFO] … [restore] restore dari wfbackup@localhost:weatherflow-backup/ ke /opt/weatherflow/tmp/restore-20261211T…
DIFF clean: IDENTIK
DIFF archive: IDENTIK
RESTORE_DIR=/opt/weatherflow/tmp/restore-20261211T…
exit=0
diff -r clean: tidak ada perbedaan
```

> 📸 **S11 — Screenshot wajib (R13).** Isi layar: perintah dan output Langkah 3.4. Nama file: `S11_marvin_restore.png`.

**3.5 Uji kondisi gagal:**

| Uji | Perintah | Hasil yang diharapkan |
|---|---|---|
| Kunci salah | `sudo -H -u weatherflow env BACKUP_SSH_KEY=/tidak/ada ./scripts/backup.sh; echo "exit=$?"` | `kunci SSH tidak bisa dibaca`, `exit=6`, `backup.status` = `FAIL` |
| Restore ke data asli | `sudo -H -u weatherflow ./scripts/restore.sh /opt/weatherflow/data; echo "exit=$?"` | `tujuan restore tidak boleh folder data asli`, `exit=2` |

Setelah uji, kembalikan status dan hapus folder uji:
```bash
sudo -H -u weatherflow ./scripts/backup.sh >/dev/null 2>&1; sudo grep STATUS logs/backup.status    # BACKUP_STATUS=OK
sudo -u weatherflow sh -c 'rm -rf /opt/weatherflow/tmp/restore-*'
```
Glob `restore-*` ditulis di dalam `sh -c '…'`, supaya diperluas oleh user `weatherflow`. Shell user-mu tidak bisa membaca `tmp/` (mode `750`), jadi glob di luar `sh -c` tidak akan menemukan apa pun.

> **CATATAN:** `sudo -H` mengisi `HOME=/home/weatherflow`. `backup.sh` mencari kunci di `$HOME/.ssh/wf_backup_ed25519`. Cron mengisi `HOME` yang sama secara otomatis.

**Penjelasan keputusan:**

| Keputusan | Alasan |
|---|---|
| Sumber **tanpa** `/` di akhir (`…/clean`, `…/archive`) | rsync membuat folder `clean/` dan `archive/` di tujuan. Dengan `/` di akhir, isi kedua folder tercampur di satu tempat |
| **Tanpa** `--delete` | Folder tanggal yang sudah diarsipkan atau terhapus di sumber tetap aman di backup. Backup bukan cermin; backup adalah salinan pengaman |
| `-o BatchMode=yes` | Jika kunci ditolak, SSH langsung gagal. Tanpa opsi ini, cron menunggu password selamanya |
| `-o ConnectTimeout=10` | Jika tujuan tidak bisa dihubungi, backup gagal dalam 10 detik, tidak macet |
| `backup.status` ditulis juga saat gagal | Dashboard menampilkan badge `FAIL`, jadi kegagalan backup terlihat tanpa membaca log |
| Restore ke `tmp/restore-<RUN_ID>` | Restore tidak pernah menimpa data live. Admin membandingkan dulu, lalu menyalin file yang dibutuhkan secara manual |

**Contoh jawaban Q&A — "Kunci SSH tanpa passphrase, apakah aman?"** Cron tidak bisa mengetik passphrase, jadi kunci harus tanpa passphrase. Risikonya dikurangi dengan tiga hal. Pertama, file kunci hanya bisa dibaca user `weatherflow` (mode `600`). Kedua, di `authorized_keys` milik `wfbackup` kunci diberi `from="127.0.0.1,::1"`, sehingga hanya berlaku dari mesin ini. Ketiga, opsi `restrict` mematikan terminal interaktif dan port forwarding.

---

## Langkah 4 — Pasang dan uji cron

**4.1 Pasang crontab dari file:**
```bash
sudo crontab -u weatherflow -l                     # sebelum: "no crontab for weatherflow"
sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
sudo crontab -u weatherflow -l
```
**Diharapkan:** baris kedua menampilkan seluruh isi `weatherflow.cron`, termasuk `0 * * * * /opt/weatherflow/scripts/run_pipeline.sh …` dan `30 */6 * * * /opt/weatherflow/scripts/backup.sh …`.

> 📸 **S12 — Screenshot wajib (R09).** Isi layar: output `sudo crontab -u weatherflow -l`. Nama file: `S12_marvin_crontab.png`.

**4.2 Bukti cron benar-benar menjalankan job.** Jadwal asli paling cepat berjalan di menit 0 atau 30. Untuk uji cepat, tambahkan sementara satu baris backup setiap 2 menit:
```bash
( sudo crontab -u weatherflow -l; echo '*/2 * * * * /opt/weatherflow/scripts/backup.sh >> /opt/weatherflow/logs/cron.log 2>&1' ) \
    | sudo crontab -u weatherflow -
date
```
Tunggu sampai menit genap berikutnya lewat (maksimal 2 menit), lalu:
```bash
sudo journalctl -u cron --since "-5 min" | grep weatherflow
sudo tail -3 /opt/weatherflow/logs/cron.log
sudo cat /opt/weatherflow/logs/backup.status
```
**Diharapkan:**
- Journal: `… CRON[…]: (weatherflow) CMD (/opt/weatherflow/scripts/backup.sh >> /opt/weatherflow/logs/cron.log 2>&1)`.
- `cron.log`: baris `backup OK: 0 file baru/berubah …` dan `BACKUP_STATUS=OK …`.
- `BACKUP_AT` sama dengan menit saat cron berjalan, bukan saat kamu menjalankan backup manual.

**4.3 Kembalikan crontab ke file asli** (hapus baris uji):
```bash
sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
sudo crontab -u weatherflow -l | grep -c '\*/2'          # 0
```

**Penjelasan isi `weatherflow.cron`:**

| Baris | Fungsi |
|---|---|
| `SHELL=/bin/bash` | Default cron adalah `/bin/sh`. Script kita sudah punya shebang bash, tetapi baris ini membuat perilakunya jelas |
| `PATH=…` | Cron hanya punya `PATH=/usr/bin:/bin`. `flock`, `top`, dan `ps` ada di sana, tetapi PATH lengkap mencegah error `command not found` jika ada perintah di `/usr/sbin` |
| `MAILTO=""` | Output tidak dikirim lewat email lokal. Semua output masuk `logs/cron.log` lewat `>> … 2>&1` |
| `0 * * * *` | Menit 0 setiap jam → `run_pipeline.sh` |
| `30 */6 * * *` | Menit 30 pada jam 0, 6, 12, 18 → `backup.sh`. Menit 30 dipilih agar tidak bersamaan dengan pipeline |
| `crontab -u weatherflow <file>` | Menggantikan **seluruh** crontab user itu. File di repo menjadi satu-satunya sumber jadwal |

**Contoh jawaban Q&A — "Bagaimana membuktikan cron berjalan sendiri?"** Ada tiga bukti. Pertama, `journalctl -u cron` mencatat setiap `CMD` yang dijalankan cron, lengkap dengan user dan waktunya. Kedua, `logs/cron.log` berisi output job. Ketiga, `BACKUP_AT` di `backup.status` dan `RUN_ID` di `pipeline.log` menunjukkan waktu yang tepat di menit jadwal, saat tidak ada yang menjalankan script secara manual.

---

## Langkah 5 — Kembalikan `/opt` dan buat PR

`run_pipeline.sh` (Kia) belum ada di branch-mu, jadi baris cron jam-an akan gagal di VM-mu. Jadwal asli dipasang Favian di VM integrasi. Bersihkan VM-mu:
```bash
sudo crontab -u weatherflow -r
cd /opt/weatherflow
sudo -u weatherflow git switch dev
sudo -u weatherflow git branch --show-current       # dev
```

Buat PR: base **`dev`**, judul `feat(backup): backup, restore, dan jadwal cron`, reviewer **Kia**. Tempel output Langkah 3.2, 3.4, dan 4.2 di deskripsi.

---

## Langkah 6 — Review PR rilis Favian (`dev` → `main`)

Hari ini Favian membuat PR dari `dev` ke `main`, satu di awal sesi (isi H2–H3) dan satu lagi setelah PR H4 di-merge. Isi PR ini sudah di-review satu per satu di `dev`. Yang kamu periksa adalah **kelengkapan** dan **cara merge**.

```bash
cd ~/weatherflow
git fetch origin
git diff --name-only origin/main origin/dev | grep -E '^(data|logs|tmp)/' || echo "tidak ada file runtime"
git diff --stat origin/main origin/dev | tail -1
```
**Diharapkan:** `tidak ada file runtime`, lalu ringkasan jumlah file yang berubah.

**Daftar periksa:**
- [ ] Base `main`, compare `dev`.
- [ ] Tab **Commits** memuat merge PR yang disebut di deskripsi PR.
- [ ] Tidak ada file `data/`, `logs/`, atau `tmp/`.

Jika semua tercentang: **Approve**. Lalu merge dengan pilihan **Create a merge commit**.

> **PERHATIAN:** Jangan pilih **Squash and merge** atau **Rebase and merge** untuk PR `dev` → `main`. Squash membuat riwayat `main` berbeda dari `dev`. Akibatnya tag versi tidak bisa dipasang di merge commit yang sudah di-review, dan PR rilis berikutnya bisa konflik.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| Diminta password saat backup | Kunci publik tidak ada di `authorized_keys` `wfbackup` | Jalankan ulang `sudo ./scripts/admin/setup_system.sh --branch dev` (idempoten) |
| `Host key verification failed` | `localhost` belum ada di `known_hosts` milik `weatherflow` | Jalankan ulang `setup_system.sh`; langkah 4 menambah host key |
| `rsync: command not found` di sisi tujuan | rsync tidak terpasang | `sudo apt install rsync` |
| `Permission denied` saat `sudo -u weatherflow ./scripts/backup.sh` | Mode file `755`/`644` belum diubah, atau kamu tidak di `/opt/weatherflow` | Ulangi `chmod 700` di Langkah 2; `cd /opt/weatherflow` |
| `fatal: … dubious ownership` | Perintah Git dijalankan sebagai user-mu, bukan `weatherflow` | Selalu `sudo -u weatherflow git …` di `/opt` |
| Journal tidak memuat `CMD` | Belum lewat menit genap, atau service cron mati | `date`; `systemctl status cron` |
| `DIFF clean: BERBEDA` | Ada run baru setelah backup terakhir | Jalankan `backup.sh`, lalu `restore.sh` lagi |

## Checklist akhir H4

- [ ] Uji mode pengembangan: `exit=6` dan `exit=2`.
- [ ] Backup sebagai `weatherflow`: tanpa password, `exit=0`; backup kedua `files_transferred=0`.
- [ ] Restore: `IDENTIK` dan `diff -r` tanpa perbedaan.
- [ ] Cron: `CMD` di journal, baris baru di `cron.log`; crontab dikembalikan lalu dihapus dari VM-mu.
- [ ] `/opt/weatherflow` kembali ke branch `dev`.
- [ ] 📸 S10, S11, S12 tersimpan di Drive.
- [ ] PR `feature/sa-backup-cron` dibuat, reviewer Kia.
- [ ] PR rilis Favian di-review dan di-merge dengan **Create a merge commit**.
- [ ] Laporan harian dikirim ke grup.

**Persiapan H5:** di VM integrasi kamu menguji permission, cron yang berjalan sendiri selama beberapa jam (📸 S18), dan `resource.log` (📸 S19).
