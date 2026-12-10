# H3 — Marvin (System Administrator)

**Tanggal:** Rabu, 9 Desember 2026 · **Waktu:** ±2 jam · **Branch:** `feature/sa-setup-archive`
**Reviewer PR-mu:** Kia · **Kamu me-review:** PR Favian (`feature/do-deploy-hook`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `scripts/archive_old_data.sh` | Arsipkan folder tanggal lama (raw + clean) ke `data/archive/<tanggal>.tar.gz` (R25, K23) |
| `scripts/admin/setup_system.sh` | Siapkan VM: user `weatherflow` dan `wfbackup`, repo `/opt/weatherflow`, permission, SSH key backup (R12, R26) |

**Selesai jika:** uji arsip sesuai tabel, `setup_system.sh` selesai tanpa `[GAGAL]` di VM-mu, uji `Permission denied` berhasil, 3 screenshot wajib (📸 S06–S08) tersimpan, dan PR dibuat.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan | 5 menit |
| 1. `archive_old_data.sh` | 25 menit |
| 2. `setup_system.sh` | 35 menit |
| 3. Uji permission dan SSH | 25 menit |
| 4. Commit, push, PR | 10 menit |
| 5. Review PR Favian | 20 menit |

---

## Langkah 0 — Persiapan

```bash
echo "$WF_HOME"                    # harus /home/<user>/weatherflow
cd ~/weatherflow
git switch dev
git pull origin dev
git switch -c feature/sa-setup-archive
```
Jika `echo "$WF_HOME"` kosong, jalankan Langkah 0.2 di [H2_MARVIN.md](H2_MARVIN.md) lebih dulu.

**Cara menempel kode:** sama seperti H2. Salin seluruh blok, tempel di terminal, di folder `~/weatherflow`.

---

## Langkah 1 — `scripts/archive_old_data.sh`

**Tujuan:** data lama dikompres menjadi satu file per tanggal (R25). Folder asal dihapus **hanya setelah** arsip terbukti bisa dibaca.

**1.1 Buat script:**
```bash
cat > scripts/archive_old_data.sh <<'WF_EOF'
#!/usr/bin/env bash
# archive_old_data.sh — arsipkan folder tanggal lama (raw + clean) menjadi data/archive/<DATE>.tar.gz.
# Pemakaian: archive_old_data.sh [--days N]     (default: ARCHIVE_AFTER_DAYS di config = 3)
# Aturan   : tanggal LEBIH LAMA dari (RUN_DATE − N hari) diarsipkan. Umur dihitung dari NAMA folder,
#            bukan dari waktu modifikasi file. Folder asal dihapus HANYA jika arsip terbukti valid.
# Output   : $WF_DATA_DIR/archive/<DATE>.tar.gz; stdout "diarsipkan: <jumlah>"
# Exit     : 0 = sukses (termasuk jika tidak ada yang perlu diarsipkan), 2 = argumen salah, 5 = arsip gagal
# Pemilik  : Marvin (System Administrator, K23). Kontrak: docs/architecture/ARCHITECTURE.md §6.8.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd tar date find sort grep du

# ── Argumen ─────────────────────────────────────────────────────────────
days="$ARCHIVE_AFTER_DAYS"
while (( $# > 0 )); do
    case "$1" in
        --days)
            [[ "${2:-}" =~ ^[0-9]+$ ]] || die "$E_CONFIG" "--days butuh angka >= 0"
            days="$2"
            shift 2
            ;;
        *)  die "$E_CONFIG" "argumen tidak dikenal: $1 (pemakaian: archive_old_data.sh [--days N])" ;;
    esac
done

# Tanggal batas. Contoh: RUN_DATE 2026-12-08, N=3 → batas 2026-12-05.
# Folder 2026-12-04 ke bawah diarsipkan; 2026-12-05 ke atas tetap.
cutoff="$(date -d "$RUN_DATE - $days days" +%F)"
archive_dir="$WF_DATA_DIR/archive"
ensure_dir "$archive_dir"

# ── Kumpulkan tanggal unik dari raw/ dan clean/ ─────────────────────────
mapfile -t dates < <(
    find "$WF_DATA_DIR/raw" "$WF_DATA_DIR/clean" -mindepth 1 -maxdepth 1 -type d \
         -name '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' -printf '%f\n' 2>/dev/null | sort -u
)

archived=0
for day in "${dates[@]}"; do
    # Format YYYY-MM-DD bisa dibandingkan sebagai teks: urutan teks = urutan tanggal.
    [[ "$day" < "$cutoff" ]] || continue

    members=()
    [[ -d "$WF_DATA_DIR/raw/$day" ]]   && members+=("raw/$day")
    [[ -d "$WF_DATA_DIR/clean/$day" ]] && members+=("clean/$day")

    dest="$archive_dir/$day.tar.gz"
    # Jika arsip tanggal ini sudah ada (folder dibuat ulang), jangan timpa: beri akhiran jam.
    [[ ! -e "$dest" ]] || dest="$archive_dir/${day}_${RUN_ID#*T}.tar.gz"

    # 1. Buat arsip di file sementara. -C: path di dalam arsip relatif terhadap data/.
    wf_tmpfile tmp "$dest"
    tar -czf "$tmp" -C "$WF_DATA_DIR" "${members[@]}" || die "$E_FILE" "tar gagal untuk $day"

    # 2. Verifikasi: arsip bisa dibaca dan memuat setiap folder.
    listing="$(tar -tzf "$tmp")" || die "$E_FILE" "arsip $day tidak bisa dibaca, folder asal TIDAK dihapus"
    for member in "${members[@]}"; do
        grep -qx -- "$member/" <<< "$listing" || die "$E_FILE" "$member tidak ada di arsip, folder asal TIDAK dihapus"
    done

    # 3. Simpan arsip, baru hapus folder asal.
    wf_commit "$tmp" "$dest"
    for member in "${members[@]}"; do
        rm -rf -- "${WF_DATA_DIR:?}/$member"
    done
    log_info "$day diarsipkan (${members[*]}) -> $(basename "$dest"), $(du -h "$dest" | cut -f1)"
    archived=$((archived + 1))
done

log_info "selesai: $archived tanggal diarsipkan (batas: sebelum $cutoff, N=$days hari)"
echo "diarsipkan: $archived"
WF_EOF
chmod +x scripts/archive_old_data.sh
```

**1.2 Buat folder tanggal palsu untuk uji:**
```bash
for d in 2026-12-01 2026-12-04 2026-12-05; do
    mkdir -p "data/raw/$d" "data/clean/$d"
    echo '{}' > "data/raw/$d/weather_100000.json"
    echo 'a,b' > "data/clean/$d/weather_hourly.csv"
done
ls data/raw data/clean
```

**1.3 Arsipkan dengan aturan default (lebih dari 3 hari):**
```bash
RUN_DATE=2026-12-08 ./scripts/archive_old_data.sh; echo "exit=$?"
ls data/raw data/clean data/archive
tar -tzf data/archive/2026-12-04.tar.gz
```
**Diharapkan:**
```
… [INFO] … 2026-12-01 diarsipkan (raw/2026-12-01 clean/2026-12-01) -> 2026-12-01.tar.gz, 4.0K
… [INFO] … 2026-12-04 diarsipkan (raw/2026-12-04 clean/2026-12-04) -> 2026-12-04.tar.gz, 4.0K
… [INFO] … selesai: 2 tanggal diarsipkan (batas: sebelum 2026-12-05, N=3 hari)
diarsipkan: 2
exit=0
```
- `data/raw` dan `data/clean` masih berisi `2026-12-05` (dan tanggal asli hari ini, jika ada).
- `data/archive` berisi `2026-12-01.tar.gz` dan `2026-12-04.tar.gz`.
- `tar -tzf` menampilkan `raw/2026-12-04/`, `raw/2026-12-04/weather_100000.json`, `clean/2026-12-04/`, dan `clean/2026-12-04/weather_hourly.csv`.

> 📸 **S08 — Screenshot wajib (R25).** Isi layar: output Langkah 1.3 (log arsip, `ls` yang menunjukkan folder lama sudah hilang, dan isi `tar -tzf`). Nama file: `S08_marvin_archive.png`.

**1.4 Uji lain:**

| Uji | Perintah | Hasil yang diharapkan |
|---|---|---|
| Jalankan ulang | `RUN_DATE=2026-12-08 ./scripts/archive_old_data.sh` | `diarsipkan: 0` (tidak ada yang tersisa untuk diarsipkan) |
| Mode demo | `RUN_DATE=2026-12-08 ./scripts/archive_old_data.sh --days 0` | `2026-12-05` ikut diarsipkan |
| Argumen salah | `./scripts/archive_old_data.sh --days x; echo "exit=$?"` | `--days butuh angka >= 0`, `exit=2` |

**1.5 Bersihkan data uji:** `rm -rf data/archive data/raw/2026-12-0[1-5] data/clean/2026-12-0[1-5]`

**Penjelasan:**
- **Umur dihitung dari nama folder**, bukan waktu modifikasi file. Waktu modifikasi berubah jika file disalin atau di-restore; nama folder tetap.
- **`[[ "$day" < "$cutoff" ]]`**: format `YYYY-MM-DD` bisa dibandingkan sebagai teks. Urutan abjad sama dengan urutan tanggal.
- **`tar -czf … -C "$WF_DATA_DIR"`**: `-c` buat arsip, `-z` kompres gzip, `-f` nama file. `-C` membuat path di dalam arsip relatif (`raw/2026-12-04/…`), bukan path absolut.
- **Urutan aman:** buat arsip di file `.tmp` → baca ulang dengan `tar -tzf` → pindahkan → baru hapus folder asal. Jika satu langkah gagal, folder asal tetap ada.

---

## Langkah 2 — `scripts/admin/setup_system.sh`

**Tujuan:** satu perintah menyiapkan semua kebutuhan sistem (§7): user khusus pipeline, permission ketat, dan SSH key untuk backup.

> **PERHATIAN:** Script ini **mengubah sistem**: membuat user `weatherflow` dan `wfbackup`, membuat `/opt/weatherflow`, dan mengganti pemilik `/var/www/html`. Jalankan hanya di VM-mu dan di VM integrasi. Cara membatalkan ada di akhir langkah ini.

**2.1 Buat script:**
```bash
mkdir -p scripts/admin
cat > scripts/admin/setup_system.sh <<'WF_EOF'
#!/usr/bin/env bash
# setup_system.sh — siapkan VM untuk menjalankan WeatherFlow: user, grup, folder, permission, SSH backup.
# Pemakaian (dengan sudo, dari root repo):
#   sudo ./scripts/admin/setup_system.sh               → clone branch main ke /opt/weatherflow (VM integrasi)
#   sudo ./scripts/admin/setup_system.sh --branch dev  → untuk uji di VM pengembangan
# Aman dijalankan ulang (idempoten): langkah yang sudah beres hanya dicek, tidak dibuat ulang.
# Exit: 0 = sukses, 2 = bukan root / argumen salah / paket kurang, 5 = file/permission, 6 = SSH backup gagal
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §3 (K3), §7.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Nilai default config (K3, §4, §7). Variabel override dari environment sengaja dihapus,
# agar setup selalu memakai lokasi produksi walaupun dijalankan dari sesi pengembangan.
unset WF_HOME WF_DATA_DIR WF_LOG_DIR WF_WEB_ROOT WF_APACHE_LOG BACKUP_SSH_USER BACKUP_DEST_DIR
source "$SCRIPT_DIR/../../config/weatherflow.conf"

APP_USER="weatherflow"
BACKUP_USER="$BACKUP_SSH_USER"
REPO_URL="https://github.com/favianzd/mp-wsoj.git"
BRANCH="main"
APP_HOME="/home/$APP_USER"
KEY_FILE="$APP_HOME/.ssh/wf_backup_ed25519"

step() { printf '\n== %s\n' "$*"; }
ok()   { printf '  [OK]    %s\n' "$*"; }
info() { printf '  [INFO]  %s\n' "$*"; }
fail() { local code="$1"; shift; printf '  [GAGAL] %s\n' "$*" >&2; exit "$code"; }
as_app() { sudo -H -u "$APP_USER" "$@"; }    # jalankan perintah sebagai user weatherflow

while (( $# > 0 )); do
    case "$1" in
        --branch) BRANCH="${2:?--branch butuh nama branch}"; shift 2 ;;
        *) fail 2 "argumen tidak dikenal: $1 (pemakaian: sudo $0 [--branch main|dev])" ;;
    esac
done

# ── 0. Prasyarat ────────────────────────────────────────────────────────
step "0. Prasyarat"
(( EUID == 0 )) || fail 2 "jalankan dengan sudo: sudo $0"
# Pindah ke / agar perintah 'sudo -u weatherflow' tidak gagal membaca folder home user lain.
cd /

missing=()
for cmd in git curl jq rsync ssh ssh-keygen ssh-keyscan nc flock top ps tar crontab apache2ctl; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
(( ${#missing[@]} == 0 )) || fail 2 "perintah belum ada: ${missing[*]} (lihat FASE2_SETUP_VM.md Langkah 4)"
systemctl is-active --quiet ssh || fail 6 "service ssh tidak aktif (sudo systemctl enable --now ssh)"
ok "paket lengkap, service ssh aktif"

# ── 1. User pipeline dan user backup ────────────────────────────────────
step "1. User"
if id "$APP_USER" >/dev/null 2>&1; then
    ok "user $APP_USER sudah ada"
else
    # --system: user layanan (UID < 1000). nologin: tidak bisa login interaktif.
    useradd --system --create-home --home-dir "$APP_HOME" --shell /usr/sbin/nologin "$APP_USER"
    ok "user $APP_USER dibuat (shell nologin)"
fi
# Grup adm boleh membaca /var/log/apache2/access.log (root:adm 640).
usermod -aG adm "$APP_USER"
ok "$APP_USER anggota grup adm"

if id "$BACKUP_USER" >/dev/null 2>&1; then
    ok "user $BACKUP_USER sudah ada"
else
    # Shell bash dibutuhkan karena rsync via SSH menjalankan perintah di shell user tujuan.
    useradd --create-home --shell /bin/bash "$BACKUP_USER"
    ok "user $BACKUP_USER dibuat"
fi
# '*' = tidak ada password yang cocok. Login hanya lewat SSH key.
usermod -p '*' "$BACKUP_USER"
chmod 700 "/home/$BACKUP_USER"
ok "$BACKUP_USER tanpa password, home 700"

# ── 2. Repo di /opt/weatherflow ─────────────────────────────────────────
step "2. Repo $WF_HOME (branch $BRANCH)"
if [[ -d "$WF_HOME/.git" ]]; then
    ok "repo sudah ada, branch aktif: $(as_app git -C "$WF_HOME" rev-parse --abbrev-ref HEAD)"
else
    if [[ -e "$WF_HOME" && -n "$(ls -A "$WF_HOME")" ]]; then
        fail 5 "$WF_HOME sudah ada dan tidak kosong, tetapi bukan repo Git. Periksa isinya dulu."
    fi
    install -d -o "$APP_USER" -g "$APP_USER" -m 755 "$WF_HOME"
    as_app git clone --quiet --branch "$BRANCH" "$REPO_URL" "$WF_HOME"
    ok "clone $REPO_URL ($BRANCH) selesai"
fi
# Hook repo (post-merge → deploy) dan abaikan perubahan mode file (700 tidak dianggap perubahan).
as_app git -C "$WF_HOME" config core.hooksPath hooks
as_app git -C "$WF_HOME" config core.fileMode false
ok "core.hooksPath=hooks, core.fileMode=false"

# ── 3. Folder runtime dan permission (§7.1) ─────────────────────────────
step "3. Folder dan permission"
for dir in data data/raw data/clean data/archive logs; do
    install -d -o "$APP_USER" -g "$APP_USER" -m 750 "$WF_HOME/$dir"
done
chown -R "$APP_USER:$APP_USER" "$WF_HOME"
# Script yang executable → 700 (hanya weatherflow yang boleh menjalankan).
# File script yang di-source (lib/common.sh) → 600 (hanya weatherflow yang boleh membaca).
find "$WF_HOME/scripts" "$WF_HOME/hooks" -type f -perm -u+x -exec chmod 700 {} +
find "$WF_HOME/scripts" -type f ! -perm -u+x -exec chmod 600 {} +
find "$WF_HOME/data" "$WF_HOME/logs" -type d -exec chmod 750 {} +
find "$WF_HOME/data" "$WF_HOME/logs" -type f -exec chmod 640 {} +
ok "script 700, lib 600, data/logs 750/640, pemilik $APP_USER"

# Web root: weatherflow menulis, Apache (www-data) hanya membaca.
chown -R "$APP_USER:www-data" "$WF_WEB_ROOT"
find "$WF_WEB_ROOT" -type d -exec chmod 755 {} +
find "$WF_WEB_ROOT" -type f -exec chmod 644 {} +
ok "$WF_WEB_ROOT milik $APP_USER:www-data, 755/644"

# ── 4. SSH key untuk backup (§7.2) ──────────────────────────────────────
step "4. SSH key backup"
install -d -o "$APP_USER" -g "$APP_USER" -m 700 "$APP_HOME/.ssh"
if [[ -f "$KEY_FILE" ]]; then
    ok "kunci sudah ada: $KEY_FILE"
else
    # Tanpa passphrase (-N ""), karena cron tidak bisa mengetik passphrase.
    as_app ssh-keygen -q -t ed25519 -N "" -C "weatherflow-backup" -f "$KEY_FILE"
    ok "kunci ed25519 dibuat: $KEY_FILE"
fi

backup_ssh="/home/$BACKUP_USER/.ssh"
auth_keys="$backup_ssh/authorized_keys"
install -d -o "$BACKUP_USER" -g "$BACKUP_USER" -m 700 "$backup_ssh"
touch "$auth_keys"
chown "$BACKUP_USER:$BACKUP_USER" "$auth_keys"
chmod 600 "$auth_keys"
key_body="$(awk '{ print $2 }' "$KEY_FILE.pub")"
if grep -qF -- "$key_body" "$auth_keys"; then
    ok "kunci publik sudah terdaftar di $auth_keys"
else
    # from=: kunci hanya berlaku dari mesin ini. restrict: tanpa terminal dan forwarding.
    printf 'from="127.0.0.1,::1",restrict %s\n' "$(cat "$KEY_FILE.pub")" >> "$auth_keys"
    ok "kunci publik didaftarkan dengan from=\"127.0.0.1,::1\",restrict"
fi
install -d -o "$BACKUP_USER" -g "$BACKUP_USER" -m 700 "/home/$BACKUP_USER/$BACKUP_DEST_DIR"
ok "folder tujuan backup: /home/$BACKUP_USER/$BACKUP_DEST_DIR"

# Simpan host key localhost agar SSH dari cron tidak bertanya "Are you sure...?".
known_hosts="$APP_HOME/.ssh/known_hosts"
if as_app ssh-keygen -F "$BACKUP_SSH_HOST" -f "$known_hosts" >/dev/null 2>&1; then
    ok "host key $BACKUP_SSH_HOST sudah dikenal"
else
    ssh-keyscan -t ed25519 "$BACKUP_SSH_HOST" 2>/dev/null >> "$known_hosts"
    chown "$APP_USER:$APP_USER" "$known_hosts"
    chmod 644 "$known_hosts"
    ok "host key $BACKUP_SSH_HOST ditambahkan ke known_hosts"
fi

# ── 5. Verifikasi akhir ─────────────────────────────────────────────────
step "5. Verifikasi"
as_app ssh -i "$KEY_FILE" -o BatchMode=yes -o ConnectTimeout=5 "$BACKUP_USER@$BACKUP_SSH_HOST" true \
    || fail 6 "SSH $APP_USER → $BACKUP_USER@$BACKUP_SSH_HOST gagal tanpa password. Cek: sudo tail /var/log/auth.log"
ok "SSH $APP_USER → $BACKUP_USER@$BACKUP_SSH_HOST tanpa password"

if [[ -e "$WF_APACHE_LOG" ]]; then
    as_app test -r "$WF_APACHE_LOG" || fail 5 "$APP_USER tidak bisa membaca $WF_APACHE_LOG"
    ok "$APP_USER bisa membaca $WF_APACHE_LOG"
else
    info "$WF_APACHE_LOG belum ada (Apache belum menerima request)"
fi

as_app test -w "$WF_HOME/data" || fail 5 "$APP_USER tidak bisa menulis $WF_HOME/data"
as_app test -w "$WF_WEB_ROOT" || fail 5 "$APP_USER tidak bisa menulis $WF_WEB_ROOT"
ok "$APP_USER bisa menulis data/ dan web root"

printf '\nSetup selesai.\n'
id "$APP_USER"
ls -ld "$WF_HOME" "$WF_HOME/data" "$WF_HOME/logs" "$WF_WEB_ROOT"
WF_EOF
chmod +x scripts/admin/setup_system.sh
```

**2.2 Jalankan.** Gunakan `--branch dev`, karena `main` belum berisi script pipeline.
```bash
sudo ./scripts/admin/setup_system.sh --branch dev
```
**Diharapkan:** setiap baris `[OK]`, lalu:
```
== 5. Verifikasi
  [OK]    SSH weatherflow → wfbackup@localhost tanpa password
  [OK]    weatherflow bisa membaca /var/log/apache2/access.log
  [OK]    weatherflow bisa menulis data/ dan web root

Setup selesai.
uid=9xx(weatherflow) gid=9xx(weatherflow) groups=9xx(weatherflow),4(adm)
drwxr-xr-x  … weatherflow weatherflow … /opt/weatherflow
drwxr-x---  … weatherflow weatherflow … /opt/weatherflow/data
drwxr-x---  … weatherflow weatherflow … /opt/weatherflow/logs
drwxr-xr-x  … weatherflow www-data    … /var/www/html
```

> 📸 **S06 — Screenshot wajib (R12, R26).** Isi layar: bagian `== 5. Verifikasi` sampai baris `ls -ld` terakhir. Nama file: `S06_marvin_setup_system.png`.

**2.3 Jalankan sekali lagi** untuk membuktikan script idempoten:
```bash
sudo ./scripts/admin/setup_system.sh --branch dev | grep -E "sudah ada|sudah terdaftar|sudah dikenal"
```
**Diharapkan:** baris seperti `user weatherflow sudah ada`, `kunci sudah ada`, dan `kunci publik sudah terdaftar`. Tidak ada yang dibuat dua kali.

**Membatalkan (hanya jika perlu mengulang dari nol):**
```bash
sudo userdel -r weatherflow; sudo userdel -r wfbackup; sudo rm -rf /opt/weatherflow
sudo chown -R root:root /var/www/html
```

**Penjelasan per bagian:**

| Bagian | Perintah | Alasan |
|---|---|---|
| User layanan | `useradd --system --shell /usr/sbin/nologin weatherflow` | User khusus pipeline (R12) tanpa login interaktif. Jika akunnya disalahgunakan, tidak ada shell yang bisa dipakai |
| Grup `adm` | `usermod -aG adm weatherflow` | Membaca `access.log` (`root:adm 640`) tanpa `sudo` |
| User backup | `useradd --shell /bin/bash wfbackup`, `usermod -p '*'` | Tujuan backup (K20). `*` = tidak ada password yang cocok, jadi login hanya lewat SSH key. Shell dibutuhkan agar `rsync` lewat SSH bisa berjalan |
| `core.fileMode false` | `git config` | Mode `700` tidak dianggap perubahan oleh Git, sehingga `git pull` tidak terhalang |
| Script 700, lib 600 | `find -perm -u+x` | Hanya pemilik (`weatherflow`) yang boleh menjalankan dan membaca script |
| Web root `weatherflow:www-data 755/644` | `chown`, `chmod` | Pipeline menulis, Apache (`www-data`) hanya membaca |
| Kunci tanpa passphrase | `ssh-keygen -N ""` | Cron tidak bisa mengetik passphrase. Risikonya dibatasi dengan opsi di `authorized_keys` |
| `from="127.0.0.1,::1",restrict` | `authorized_keys` | Kunci hanya berlaku dari mesin ini, tanpa terminal dan tanpa port forwarding |
| `known_hosts` | `ssh-keyscan` | Cron tidak macet di pertanyaan "Are you sure you want to continue connecting?" |
| `BatchMode=yes` | uji akhir | Jika kunci gagal, SSH langsung error, tidak menunggu password |

---

## Langkah 3 — Uji permission dan SSH (bukti R12 dan R26)

Jalankan sebagai user-mu sendiri (bukan `weatherflow`):
```bash
/opt/weatherflow/scripts/check_network.sh
cat /opt/weatherflow/scripts/lib/common.sh
touch /opt/weatherflow/data/coba.txt
ls /opt/weatherflow/logs
```
**Diharapkan:** keempat perintah menghasilkan `Permission denied`.

Lalu jalankan sebagai `weatherflow`:
```bash
sudo -u weatherflow /opt/weatherflow/scripts/check_network.sh 2>/dev/null | tail -1
sudo -u weatherflow /opt/weatherflow/scripts/fetch_weather.sh 2>/dev/null
sudo ls -l "/opt/weatherflow/data/raw/$(date +%F)/"
```
**Diharapkan:** `HASIL: ONLINE`, path JSON di `/opt/weatherflow/data/raw/<hari ini>/`, dan file milik `weatherflow weatherflow` dengan mode `-rw-r-----`.

> 📸 **S07 — Screenshot wajib (R12).** Isi layar: keempat `Permission denied` dan tiga perintah `sudo -u weatherflow` yang berhasil. Nama file: `S07_marvin_permission.png`.

Uji SSH tanpa password:
```bash
sudo -u weatherflow ssh -i /home/weatherflow/.ssh/wf_backup_ed25519 -o BatchMode=yes wfbackup@localhost 'echo "login sebagai $(whoami) tanpa password"'
```
**Diharapkan:** `login sebagai wfbackup tanpa password`.

**Contoh jawaban Q&A — "Kenapa tidak cukup `chmod 755`?"** Dengan `755`, semua user di server bisa menjalankan dan membaca script. Dosen mewajibkan hanya user pipeline yang boleh mengeksekusi. Dengan `700` dan pemilik `weatherflow`, user lain mendapat `Permission denied`. Anggota tim tetap bisa menjalankan pipeline lewat `sudo -u weatherflow`, dan pemakaian `sudo` tercatat di `/var/log/auth.log`.

---

## Langkah 4 — Commit, push, dan PR

```bash
git status            # 2 file baru; data/ TIDAK boleh muncul
git add scripts/archive_old_data.sh
git commit -m "feat(archive): arsipkan folder tanggal lama ke tar.gz dengan verifikasi"
git add scripts/admin/setup_system.sh
git commit -m "feat(admin): setup_system untuk user, permission, dan SSH backup"
git push -u origin feature/sa-setup-archive
```
Buat PR: base **`dev`**, judul `feat(admin): setup_system dan archive_old_data`, reviewer **Kia**. Tempel output Langkah 1.3, bagian `== 5. Verifikasi` dari Langkah 2.2, dan hasil Langkah 3 di deskripsi PR. Kia memakai output itu untuk review, karena Kia tidak menjalankan `setup_system.sh` di VM-nya.

---

## Langkah 5 — Review PR Favian (target sebelum 21.00)

PR `feature/do-deploy-hook` berisi `hooks/post-merge` dan `scripts/deploy.sh`.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/do-deploy-hook
bash -n hooks/post-merge && bash -n scripts/deploy.sh && echo "sintaks OK"

# Uji hook dengan merge lokal (tidak di-push)
git switch -c uji-a
git commit --allow-empty -m "uji hook"
git switch -c uji-hook feature/do-deploy-hook
git merge --no-ff -m "uji 1" uji-a
git reset --hard feature/do-deploy-hook
WF_DEPLOY_BRANCH=uji-hook WF_DEPLOY_USER="$USER" git merge --no-ff -m "uji 2" uji-a
tail -1 logs/deploy.log

# Bersihkan
git switch feature/do-deploy-hook
git branch -D uji-a uji-hook
```
**Diharapkan:**
- Merge pertama: `post-merge: branch 'uji-hook' bukan 'main', deploy dilewati`.
- Merge kedua: `post-merge: … menjalankan scripts/deploy.sh`, log `deploy OK`, dan baris terakhir `deploy.log` berisi `status=OK pipeline=skip`.

**Daftar periksa:**
- [ ] Kedua file lolos `bash -n`.
- [ ] Hasil uji merge sesuai di atas.
- [ ] `git ls-files -s hooks/post-merge scripts/deploy.sh` menampilkan mode `100755`.

Jika semua tercentang: **Approve** → **Merge pull request**. Lalu `git switch dev && git pull origin dev`.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `[GAGAL] perintah belum ada: …` | Paket belum terpasang | `sudo apt install -y <paket>`; daftar di FASE2_SETUP_VM.md Langkah 4 |
| `[GAGAL] service ssh tidak aktif` | `openssh-server` mati | `sudo systemctl enable --now ssh` |
| `[GAGAL] SSH … gagal tanpa password` | Permission `.ssh` atau `authorized_keys` salah, atau `sshd` menolak | `sudo tail -20 /var/log/auth.log`; pastikan `/home/wfbackup/.ssh` = 700, `authorized_keys` = 600 |
| `[GAGAL] /opt/weatherflow sudah ada dan tidak kosong…` | Ada sisa folder dari percobaan manual | Periksa isinya. Jika memang sisa uji, hapus dengan `sudo rm -rf /opt/weatherflow` |
| `fatal: unable to access 'https://github.com/…'` | VM tidak bisa ke internet | `./scripts/check_network.sh` |
| `tar … Cannot open` saat arsip | Folder `data/archive` tidak bisa ditulis | Cek `ls -ld data data/archive` |

## Checklist akhir H3

- [ ] Uji arsip sesuai Langkah 1.3 dan 1.4.
- [ ] `setup_system.sh` tanpa `[GAGAL]`; jalankan ulang → "sudah ada".
- [ ] 4× `Permission denied` sebagai user biasa; `sudo -u weatherflow` berhasil; SSH tanpa password berhasil.
- [ ] 📸 S06, S07, S08 tersimpan.
- [ ] PR `feature/sa-setup-archive` dibuat, reviewer Kia.
- [ ] PR Favian di-review.
- [ ] Laporan harian dikirim ke grup.

**Persiapan H4:** baca ARCHITECTURE.md §7.2 (backup) dan contoh `rsync` di sana. Besok kamu membuat `backup.sh`, `restore.sh`, dan `config/weatherflow.cron`.
