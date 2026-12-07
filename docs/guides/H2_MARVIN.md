# H2 — Marvin (System Administrator)

**Tanggal:** Selasa, 8 Desember 2026 · **Waktu:** ±2 jam · **Branch:** `feature/sa-common`
**Reviewer PR-mu:** Kia · **Kamu me-review:** PR Favian (`feature/do-dashboard-template`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md)

> **PERHATIAN:** Pekerjaanmu hari ini adalah **fondasi untuk semua script**. Script Kia memakai `common.sh`. Mulai sesimu **sebelum** Kia. Kirim pesan ke grup segera setelah PR dibuat.

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `config/weatherflow.conf` | Variabel bersama: path, API, backup (ARCHITECTURE.md §4) |
| `scripts/lib/common.sh` | Fungsi log, resource (`top` + `ps`), cek dependency, folder, file atomik |
| `tests/test_common.sh` | Uji otomatis `common.sh` (19 pemeriksaan) |

**Selesai jika:** `./tests/test_common.sh` menampilkan `Hasil: 19 lulus, 0 gagal`, PR ke `dev` sudah dibuat, dan Kia sudah diberi tahu.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan | 10 menit |
| 1. `weatherflow.conf` | 10 menit |
| 2. `common.sh` | 20 menit |
| 3. Uji otomatis | 15 menit |
| 4. Coba manual + pahami | 30 menit |
| 5. Commit, push, PR | 15 menit |
| 6. Review PR Favian (bisa malam hari) | 20 menit |

---

## Langkah 0 — Persiapan (sekali saja)

**0.1 Ambil versi `dev` terbaru dan buat branch.**
```bash
cd ~/weatherflow
git switch dev
git pull origin dev
git switch -c feature/sa-common
```

**0.2 Atur mode pengembangan.** Di VM pengembangan, script memakai folder repo, bukan `/opt/weatherflow`. Lewati langkah ini jika `echo $WF_HOME` sudah menampilkan `/home/<user>/weatherflow`.
```bash
cat >> ~/.bashrc <<'WF_EOF'
# WeatherFlow — mode pengembangan (ARCHITECTURE.md §4)
export WF_HOME="$HOME/weatherflow"
export WF_WEB_ROOT="$HOME/weatherflow/tmp/www"
WF_EOF
source ~/.bashrc
echo "$WF_HOME"
```
**Diharapkan:** `/home/<user>/weatherflow`.

> **CATATAN:** Folder `data/`, `logs/`, dan `tmp/` ada di `.gitignore`. Hasil uji di folder itu tidak ikut ter-commit.

**Cara menempel kode.** Setiap blok kode di bawah sudah berisi perintah `cat > file <<'WF_EOF' … WF_EOF`.
1. Klik tombol **Copy** di pojok kanan blok (di halaman GitHub).
2. Tempel di terminal VM, di folder `~/weatherflow`.
3. Tekan Enter jika prompt belum kembali.

---

## Langkah 1 — `config/weatherflow.conf`

**Tujuan:** menyimpan semua path dan parameter di satu file. Tidak ada script yang menulis path secara langsung.

```bash
cat > config/weatherflow.conf <<'WF_EOF'
# weatherflow.conf — variabel bersama semua script WeatherFlow.
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §4.
#
# File ini di-"source" oleh setiap script, BUKAN dijalankan.
# Aturan: tidak ada path yang ditulis langsung di dalam script. Semua path diambil dari sini.
# Bentuk ${VAR:-default} artinya: pakai nilai dari environment jika ada, jika tidak pakai default.
# Dengan begitu VM pengembangan bisa mengganti path tanpa mengubah file ini.

# ── Path ────────────────────────────────────────────────────────────────
WF_HOME="${WF_HOME:-/opt/weatherflow}"
WF_DATA_DIR="${WF_DATA_DIR:-$WF_HOME/data}"          # berisi raw/, clean/, archive/
WF_LOG_DIR="${WF_LOG_DIR:-$WF_HOME/logs}"
WF_SAMPLE_DIR="$WF_HOME/sample"
WF_WEB_ROOT="${WF_WEB_ROOT:-/var/www/html}"
WF_APACHE_LOG="${WF_APACHE_LOG:-/var/log/apache2/access.log}"

# ── API Open-Meteo (tanpa API key; atribusi CC BY 4.0 wajib di dashboard) ─
# API_HOST bisa di-override untuk uji/demo kegagalan jaringan, misalnya:
#   API_HOST=offline.invalid ./scripts/check_network.sh
API_HOST="${API_HOST:-api.open-meteo.com}"
API_BASE_URL="${API_BASE_URL:-https://$API_HOST/v1/forecast}"
API_LATITUDE="-7.25"
API_LONGITUDE="112.75"
API_TIMEZONE="Asia/Jakarta"
API_HOURLY_VARS="temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m"
LOCATION_NAME="Surabaya"
CURL_TIMEOUT_SEC=15

# ── Arsip data lama ─────────────────────────────────────────────────────
ARCHIVE_AFTER_DAYS=3

# ── Backup (rsync via SSH key) ──────────────────────────────────────────
BACKUP_SSH_USER="${BACKUP_SSH_USER:-wfbackup}"
BACKUP_SSH_HOST="${BACKUP_SSH_HOST:-localhost}"
BACKUP_SSH_KEY="${BACKUP_SSH_KEY:-$HOME/.ssh/wf_backup_ed25519}"
BACKUP_DEST_DIR="${BACKUP_DEST_DIR:-weatherflow-backup}"   # relatif terhadap home wfbackup
WF_EOF
```

**Verifikasi:**
```bash
bash -n config/weatherflow.conf && echo "sintaks OK"
bash -c 'source config/weatherflow.conf; echo "$WF_HOME | $WF_LOG_DIR | $API_BASE_URL"'
```
**Diharapkan:**
```
sintaks OK
/home/<user>/weatherflow | /home/<user>/weatherflow/logs | https://api.open-meteo.com/v1/forecast
```

**Penjelasan:**
- `"${WF_HOME:-/opt/weatherflow}"` artinya: pakai nilai dari environment jika ada, jika tidak pakai `/opt/weatherflow`. Di VM integrasi, user `weatherflow` tidak punya `WF_HOME`, jadi nilainya `/opt/weatherflow`.
- `API_HOST` juga bisa di-override. Ini dipakai untuk menguji dan mendemokan kondisi offline tanpa mencabut jaringan.

---

## Langkah 2 — `scripts/lib/common.sh`

**Tujuan:** satu tempat untuk fungsi yang dipakai semua script. Jika format log berubah, cukup ubah di sini.

```bash
mkdir -p scripts/lib
cat > scripts/lib/common.sh <<'WF_EOF'
# shellcheck shell=bash
# common.sh — fungsi bersama semua script WeatherFlow: log, resource, cek dependency, folder, file atomik.
# Pemilik: Marvin (System Administrator). Kontrak: docs/architecture/ARCHITECTURE.md §5.2, §6.1, §6.2.
#
# Cara pakai (di setiap script, SETELAH weatherflow.conf):
#   source "$SCRIPT_DIR/../config/weatherflow.conf"
#   source "$SCRIPT_DIR/lib/common.sh"
#
# File ini di-"source", bukan dijalankan. Karena itu tidak perlu chmod +x.

# Cegah dimuat dua kali dalam satu proses.
if [[ -n "${_WF_COMMON_LOADED:-}" ]]; then
    return 0
fi
_WF_COMMON_LOADED=1

# Pastikan weatherflow.conf sudah di-source lebih dulu.
if [[ -z "${WF_LOG_DIR:-}" || -z "${WF_DATA_DIR:-}" ]]; then
    echo "common.sh: weatherflow.conf belum di-source sebelum common.sh" >&2
    exit 2
fi

# ── Kode exit (ARCHITECTURE.md §5.1) ────────────────────────────────────
readonly E_OK=0 E_GENERAL=1 E_CONFIG=2 E_NETWORK=3 E_DATA=4 E_FILE=5 E_BACKUP=6

# ── Nilai default jika script dijalankan sendiri (tanpa run_pipeline.sh) ─
RUN_DATE="${RUN_DATE:-$(date +%F)}"
RUN_ID="${RUN_ID:-$(date +%Y%m%dT%H%M%S)}"
# Nama tahap untuk log = nama script tanpa .sh (contoh: fetch_weather).
WF_STAGE="$(basename "$0" .sh)"

# File baru: pemilik baca-tulis, grup baca, lainnya tidak (file 640, folder 750). Lihat §7.1.
umask 027

# ── Log (§6.1) ──────────────────────────────────────────────────────────
# Format: <waktu ISO 8601 + offset> [LEVEL] [run=<RUN_ID>] [<tahap>] <pesan>
# Ditulis ke stderr (terlihat di terminal) dan ke pipeline.log.
mkdir -p "$WF_LOG_DIR" 2>/dev/null || true
if [[ ! -w "$WF_LOG_DIR" ]]; then
    echo "common.sh: PERINGATAN: $WF_LOG_DIR tidak bisa ditulis, log hanya tampil di layar" >&2
fi

_wf_log() {
    local level="$1"
    shift
    local line
    line="$(date +%Y-%m-%dT%H:%M:%S%:z) [$level] [run=$RUN_ID] [$WF_STAGE] $*"
    printf '%s\n' "$line" >&2
    # Kegagalan menulis file log tidak boleh menghentikan script.
    { printf '%s\n' "$line" >> "$WF_LOG_DIR/pipeline.log"; } 2>/dev/null || true
}

log_info()  { _wf_log INFO "$@"; }
log_warn()  { _wf_log WARN "$@"; }
log_error() { _wf_log ERROR "$@"; }

# die <kode_exit> <pesan>: catat ERROR lalu keluar dengan kode tersebut.
die() {
    local code="$1"
    shift
    log_error "$*"
    exit "$code"
}

# ── Penanganan error tak terduga ────────────────────────────────────────
# Dengan set -e, perintah yang gagal menghentikan script tanpa pesan.
# Trap ERR ini mencatat perintah dan baris yang gagal ke log sebelum script berhenti.
set -o errtrace
_wf_on_err() {
    local rc="$1" line="$2" cmd="$3"
    log_error "perintah gagal (exit $rc) di baris $line: $cmd"
}
trap '_wf_on_err "$?" "$LINENO" "$BASH_COMMAND"' ERR

# ── File sementara + penulisan atomik ───────────────────────────────────
# Pola: tulis ke file sementara di folder yang sama, lalu mv. Pembaca tidak pernah
# melihat file setengah jadi. File sementara yang tertinggal dihapus saat script selesai.
_WF_TMP_FILES=()

_wf_cleanup() {
    if (( ${#_WF_TMP_FILES[@]} > 0 )); then
        rm -f -- "${_WF_TMP_FILES[@]}" 2>/dev/null || true
    fi
    return 0
}
trap _wf_cleanup EXIT

# wf_tmpfile <nama_variabel> <file_tujuan>
#   Membuat file sementara di folder yang sama dengan <file_tujuan>,
#   lalu menyimpan path-nya ke <nama_variabel>.
#   Contoh: wf_tmpfile tmp "$out_file"; curl ... -o "$tmp"
#   Variabel lokal diawali _wf_ agar tidak bentrok dengan <nama_variabel> milik pemanggil.
wf_tmpfile() {
    local _wf_var="$1" _wf_dest="$2" _wf_path
    _wf_path="$(mktemp "${_wf_dest}.XXXXXX.tmp" 2>/dev/null)" \
        || die "$E_FILE" "tidak bisa membuat file sementara untuk $_wf_dest"
    _WF_TMP_FILES+=("$_wf_path")
    printf -v "$_wf_var" '%s' "$_wf_path"
}

# wf_commit <file_sementara> <file_tujuan> [mode]
#   Atur permission (default 640) lalu pindahkan secara atomik.
#   Untuk file web gunakan mode 644 agar bisa dibaca Apache.
wf_commit() {
    local tmp="$1" dest="$2" mode="${3:-640}"
    chmod "$mode" "$tmp" || die "$E_FILE" "chmod $mode gagal: $tmp"
    mv -f -- "$tmp" "$dest" || die "$E_FILE" "gagal memindahkan $tmp ke $dest"
}

# ── Dependency dan folder (§5.2) ────────────────────────────────────────
# require_cmd <perintah>...: exit 2 jika ada perintah yang tidak terpasang.
require_cmd() {
    local cmd
    local missing=()
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
    done
    if (( ${#missing[@]} > 0 )); then
        die "$E_CONFIG" "perintah tidak ditemukan: ${missing[*]} (pasang dengan apt)"
    fi
}

# ensure_dir <folder>: buat folder jika belum ada; exit 5 jika gagal atau tidak bisa ditulis.
ensure_dir() {
    local dir="$1"
    mkdir -p -- "$dir" 2>/dev/null || die "$E_FILE" "tidak bisa membuat folder $dir (user: $(id -un))"
    [[ -w "$dir" ]] || die "$E_FILE" "folder $dir tidak bisa ditulis oleh user $(id -un)"
}

# ── Resource (§6.2) ─────────────────────────────────────────────────────
_WF_RESOURCE_HEADER="timestamp,run_id,phase,load_1m,cpu_idle_pct,mem_used_mib,mem_total_mib,proc_cpu_pct,proc_mem_pct,proc_rss_kb,proc_elapsed"

# _wf_top_summary: cetak "load_1m,cpu_idle_pct,mem_used_mib,mem_total_mib".
#   Memakai ITERASI KEDUA top (iterasi pertama %Cpu tidak stabil, temuan 7 Des).
#   Nilai dicari berdasarkan LABEL (id, total, used), bukan posisi kolom.
#   Pola "angka + label" dipakai karena top bisa menempelkan angka ke kolom
#   sebelumnya, contoh saat CPU 100% idle: "0.0 ni,100.0 id,".
_wf_top_summary() {
    top -b -n 2 -d 1 | awk '
        # value_before(label): ambil angka tepat sebelum label di baris ini.
        function value_before(label,    s) {
            if (match($0, "[0-9.]+ " label)) {
                s = substr($0, RSTART, RLENGTH)
                sub(" " label, "", s)
                return s
            }
            return ""
        }
        /^top -/ { iter++ }
        iter == 2 && /load average:/ {
            line = $0
            sub(/.*load average: */, "", line)
            split(line, parts, /, */)
            load = parts[1]
        }
        iter == 2 && /^%Cpu/     { idle  = value_before("id") }
        iter == 2 && /^MiB Mem/  { total = value_before("total"); used = value_before("used") }
        END { printf "%s,%s,%s,%s\n", load, idle, used, total }'
}

# _wf_proc_summary <pid>: cetak "cpu_pct,mem_pct,rss_kb,elapsed" untuk satu proses.
_wf_proc_summary() {
    ps -o %cpu=,%mem=,rss=,etime= -p "$1" | awk 'NF == 4 { printf "%s,%s,%s,%s\n", $1, $2, $3, $4 }'
}

# resource_snapshot <phase> [pid]
#   Tambahkan satu baris CSV ke resource.log. <phase> contoh: start, end.
#   pid default: WF_MAIN_PID (di-export run_pipeline.sh), atau proses ini sendiri.
#   Kegagalan hanya dicatat WARN, tidak menghentikan pipeline.
resource_snapshot() {
    local phase="$1"
    local pid="${2:-${WF_MAIN_PID:-$$}}"
    local file="$WF_LOG_DIR/resource.log"
    local sys proc

    sys="$(_wf_top_summary 2>/dev/null)" || sys=""
    [[ "$sys" =~ ^[0-9.]+,[0-9.]+,[0-9.]+,[0-9.]+$ ]] || {
        log_warn "resource: gagal membaca top, kolom sistem dikosongkan"
        sys=",,,"
    }
    proc="$(_wf_proc_summary "$pid" 2>/dev/null)" || proc=""
    [[ -n "$proc" ]] || {
        log_warn "resource: proses $pid tidak ditemukan oleh ps, kolom proses dikosongkan"
        proc=",,,"
    }

    {
        [[ -s "$file" ]] || printf '%s\n' "$_WF_RESOURCE_HEADER"
        printf '%s,%s,%s,%s,%s\n' "$(date +%Y-%m-%dT%H:%M:%S%:z)" "$RUN_ID" "$phase" "$sys" "$proc"
    } >> "$file" 2>/dev/null || log_warn "resource: tidak bisa menulis $file"
}
WF_EOF
```

**Verifikasi:**
```bash
bash -n scripts/lib/common.sh && echo "sintaks OK"
```

> **CATATAN:** `common.sh` **tidak** perlu `chmod +x`. File ini di-`source`, bukan dijalankan. Hook `pre-commit` tidak memberi peringatan untuk folder `scripts/lib/`.

---

## Langkah 3 — Uji otomatis `tests/test_common.sh`

**Tujuan:** membuktikan setiap fungsi bekerja, termasuk kondisi gagal. Uji ini memakai folder sementara, jadi tidak menyentuh `logs/` yang asli.

```bash
cat > tests/test_common.sh <<'WF_EOF'
#!/usr/bin/env bash
# test_common.sh — uji otomatis fungsi lib/common.sh. Jalankan dari root repo:
#   ./tests/test_common.sh
# Memakai folder sementara, jadi tidak menyentuh data/ dan logs/ yang asli.
# Pemilik: Marvin (System Administrator).
set -uo pipefail
export LC_ALL=C

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_HOME="$(mktemp -d)"
trap 'rm -rf "$TEST_HOME"' EXIT
export WF_HOME="$TEST_HOME" WF_LOG_DIR="$TEST_HOME/logs" WF_DATA_DIR="$TEST_HOME/data"

pass=0
fail=0
check() {   # check <deskripsi> <perintah...>
    local desc="$1"
    shift
    if "$@"; then
        echo "  [LULUS] $desc"
        pass=$((pass + 1))
    else
        echo "  [GAGAL] $desc"
        fail=$((fail + 1))
    fi
}

# Jalankan potongan kode di bash baru yang sudah memuat conf + common.sh.
# Bash baru dipakai karena die() memanggil exit.
run_lib() {
    bash -c 'set -euo pipefail
             source "$1/config/weatherflow.conf"
             source "$1/scripts/lib/common.sh"
             eval "$2"' test_common "$REPO_DIR" "$1"
}

echo "1. Log"
run_lib 'log_info "pesan uji"; log_warn "peringatan uji"' 2>/dev/null
check "pipeline.log dibuat" test -f "$WF_LOG_DIR/pipeline.log"
check "format baris log sesuai §6.1" \
    grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}[+-][0-9]{2}:[0-9]{2} \[INFO\] \[run=[0-9]{8}T[0-9]{6}\] \[test_common\] pesan uji$' "$WF_LOG_DIR/pipeline.log"
check "level WARN tercatat" grep -q '\[WARN\].*peringatan uji' "$WF_LOG_DIR/pipeline.log"
check "pipeline.log ber-permission 640" test "$(stat -c %a "$WF_LOG_DIR/pipeline.log")" = 640

echo "2. Kode exit"
run_lib 'require_cmd bash ls' 2>/dev/null
check "require_cmd: perintah ada → exit 0" test $? -eq 0
run_lib 'require_cmd perintah_yang_tidak_ada' 2>/dev/null
check "require_cmd: perintah tidak ada → exit 2" test $? -eq 2
run_lib 'die 4 "uji die"' 2>/dev/null
check "die 4 → exit 4" test $? -eq 4
run_lib 'false' 2>/dev/null
check "error tak terduga → exit bukan 0" test $? -ne 0
check "error tak terduga tercatat di log" grep -q 'perintah gagal (exit 1)' "$WF_LOG_DIR/pipeline.log"

echo "3. Folder"
run_lib 'ensure_dir "$WF_DATA_DIR/raw/2026-12-08"' 2>/dev/null
check "ensure_dir membuat folder" test -d "$WF_DATA_DIR/raw/2026-12-08"
check "folder baru ber-permission 750" test "$(stat -c %a "$WF_DATA_DIR/raw/2026-12-08")" = 750
run_lib 'ensure_dir /proc/tidak_bisa_dibuat' 2>/dev/null
check "ensure_dir: folder tidak bisa dibuat → exit 5" test $? -eq 5

echo "4. Penulisan atomik"
run_lib 'out="$WF_DATA_DIR/hasil.txt"; wf_tmpfile tmp "$out"; echo isi > "$tmp"; wf_commit "$tmp" "$out"' 2>/dev/null
check "file tujuan berisi data" grep -qx isi "$WF_DATA_DIR/hasil.txt"
check "file tujuan ber-permission 640" test "$(stat -c %a "$WF_DATA_DIR/hasil.txt")" = 640
run_lib 'out="$WF_DATA_DIR/gagal.txt"; wf_tmpfile tmp "$out"; echo setengah > "$tmp"; false' 2>/dev/null
check "script gagal → file tujuan tidak dibuat" test ! -e "$WF_DATA_DIR/gagal.txt"
check "script gagal → file .tmp dibersihkan" \
    test -z "$(find "$WF_DATA_DIR" -name '*.tmp' -print -quit)"

echo "5. Resource (top + ps), butuh ±2 detik"
run_lib 'resource_snapshot start; resource_snapshot end' 2>/dev/null
check "resource.log dibuat dengan header" \
    grep -qx 'timestamp,run_id,phase,load_1m,cpu_idle_pct,mem_used_mib,mem_total_mib,proc_cpu_pct,proc_mem_pct,proc_rss_kb,proc_elapsed' "$WF_LOG_DIR/resource.log"
check "header hanya satu kali" test "$(grep -c '^timestamp' "$WF_LOG_DIR/resource.log")" -eq 1
check "baris start dan end berisi 11 kolom tanpa kolom kosong" \
    awk -F, 'NR > 1 { n++; if (NF != 11) bad = 1; for (i = 1; i <= NF; i++) if ($i == "") bad = 1 }
             END { exit (n == 2 && !bad) ? 0 : 1 }' "$WF_LOG_DIR/resource.log"

echo
echo "Hasil: $pass lulus, $fail gagal"
if (( fail > 0 )); then
    echo "Isi log untuk diagnosis:"
    cat "$WF_LOG_DIR/pipeline.log" "$WF_LOG_DIR/resource.log" 2>/dev/null
    exit 1
fi
WF_EOF
chmod +x tests/test_common.sh
./tests/test_common.sh
```

**Diharapkan** (urutan dan teks persis):
```
1. Log
  [LULUS] pipeline.log dibuat
  [LULUS] format baris log sesuai §6.1
  [LULUS] level WARN tercatat
  [LULUS] pipeline.log ber-permission 640
2. Kode exit
  [LULUS] require_cmd: perintah ada → exit 0
  [LULUS] require_cmd: perintah tidak ada → exit 2
  [LULUS] die 4 → exit 4
  [LULUS] error tak terduga → exit bukan 0
  [LULUS] error tak terduga tercatat di log
3. Folder
  [LULUS] ensure_dir membuat folder
  [LULUS] folder baru ber-permission 750
  [LULUS] ensure_dir: folder tidak bisa dibuat → exit 5
4. Penulisan atomik
  [LULUS] file tujuan berisi data
  [LULUS] file tujuan ber-permission 640
  [LULUS] script gagal → file tujuan tidak dibuat
  [LULUS] script gagal → file .tmp dibersihkan
5. Resource (top + ps), butuh ±2 detik
  [LULUS] resource.log dibuat dengan header
  [LULUS] header hanya satu kali
  [LULUS] baris start dan end berisi 11 kolom tanpa kolom kosong

Hasil: 19 lulus, 0 gagal
```

> **PERHATIAN:** Jika ada `[GAGAL]`, jangan lanjut ke Langkah 5. Script mencetak isi log di bawah hasil. Salin output itu ke grup.

---

## Langkah 4 — Coba manual dan pahami (bahan presentasi)

**4.1 Tulis log dan catat resource.**
```bash
bash -c 'source config/weatherflow.conf; source scripts/lib/common.sh
         log_info "uji manual dari Marvin"
         resource_snapshot start'
tail -1 logs/pipeline.log
cat logs/resource.log
```
**Diharapkan** (angka berbeda):
```
2026-12-08T10:15:02+07:00 [INFO] [run=20261208T101502] [bash] uji manual dari Marvin
timestamp,run_id,phase,load_1m,cpu_idle_pct,mem_used_mib,mem_total_mib,proc_cpu_pct,proc_mem_pct,proc_rss_kb,proc_elapsed
2026-12-08T10:15:04+07:00,20261208T101502,start,0.08,98.5,415.2,1987.0,0.0,0.1,3640,00:02
```

**4.2 Bandingkan dengan `top` asli.** Jalankan `top -b -n 2 -d 1 | grep -E '^(top|%Cpu|MiB Mem)'`. Cocokkan angka iterasi kedua dengan kolom di `resource.log`.

**4.3 Pahami konsep berikut.** Dosen kemungkinan menanyakan hal ini.

| Konsep | Di mana | Penjelasan singkat |
|---|---|---|
| `umask 027` | awal `common.sh` | File baru otomatis `640`, folder `750`. Data dan log tidak bisa dibaca user lain (§7.1) |
| Kode exit 0–6 | `E_OK` … `E_BACKUP` | Orkestrator dan cron tahu jenis kegagalan dari angka exit, tanpa membaca teks |
| `die` | fungsi | Catat ERROR, lalu keluar dengan kode tertentu |
| `trap … ERR` | fungsi `_wf_on_err` | Dengan `set -e`, perintah gagal menghentikan script tanpa pesan. Trap ini mencatat baris dan perintah yang gagal |
| `trap … EXIT` | fungsi `_wf_cleanup` | File sementara selalu dihapus, baik script sukses maupun gagal |
| Penulisan atomik | `wf_tmpfile` + `wf_commit` | Data ditulis ke file `.tmp`, lalu `mv`. `mv` di filesystem yang sama bersifat atomik, jadi pembaca tidak pernah melihat file setengah jadi |
| `top -b -n 2 -d 1` | `_wf_top_summary` | `-b` mode batch (tanpa layar interaktif), `-n 2` dua iterasi, `-d 1` jeda 1 detik. Iterasi pertama `%Cpu` tidak stabil (temuanmu 7 Des) |
| Parse berdasarkan label | `value_before` di awk | Mencari pola "angka + label" (`92.8 id`). Tetap benar jika `top` menempelkan angka, misalnya `0.0 ni,100.0 id` |
| `ps -o %cpu=,%mem=,rss=,etime=` | `_wf_proc_summary` | Resource milik proses pipeline. Tanda `=` menghilangkan baris judul kolom |

**Contoh jawaban Q&A — "Kenapa log tidak cukup dengan `echo`?"** Setiap baris log memiliki waktu, level, ID run, dan nama tahap. Dengan begitu satu run pipeline bisa dilacak dari awal sampai akhir dengan `grep "run=<ID>"`. Format yang sama di semua script juga memudahkan dashboard membaca status.

---

## Langkah 5 — Commit, push, dan PR

```bash
git status                      # harus terlihat 3 file baru, tanpa data/ atau logs/
git add config/weatherflow.conf
git commit -m "feat(config): variabel bersama weatherflow.conf"
git add scripts/lib/common.sh tests/test_common.sh
git commit -m "feat(lib): common.sh untuk log, resource, dependency, dan file atomik"
git push -u origin feature/sa-common
```
**Diharapkan:** hook menampilkan `pre-commit: OK (0 peringatan).` di setiap commit.

**Buat PR di GitHub:**
1. Buka `https://github.com/favianzd/mp-wsoj`. Klik **Compare & pull request**.
2. Pastikan **base: `dev`** dan **compare: `feature/sa-common`**.
3. Judul: `feat(lib): weatherflow.conf dan common.sh`.
4. Deskripsi: tempel hasil `./tests/test_common.sh`.
5. **Reviewers:** pilih Kia. Klik **Create pull request**.

**Kirim pesan ke grup:** "PR common.sh sudah dibuat. Kia bisa mulai."

> **CATATAN:** Kia yang me-review lalu menekan **Merge**. Kamu tidak perlu menunggu.

---

## Langkah 6 — Review PR Favian (target sebelum 21.00)

Favian membuat PR `feature/do-dashboard-template`. Isinya `web/template.html`, `web/style.css`, dan `tests/preview_template.sh`.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/do-dashboard-template
./tests/preview_template.sh
```
**Diharapkan:** `preview: OK -> /home/<user>/weatherflow/tmp/preview/index.html`.

**Daftar periksa:**
- [ ] `preview_template.sh` selesai dengan `preview: OK`.
- [ ] `grep -c 'class="bar"' tmp/preview/index.html` menampilkan `24`.
- [ ] Footer memuat atribusi Open-Meteo dan CC BY 4.0 (`grep -c "CC BY 4.0" tmp/preview/index.html` → `1`).
- [ ] Template tidak memuat `<script>` (`grep -c "<script" web/template.html` → `0`).

Jika semua tercentang:
1. Buka PR di GitHub. Klik **Files changed** → **Review changes** → **Approve** → **Submit review**.
2. Klik **Merge pull request** → **Confirm merge**.
3. Kembali ke `dev`: `git switch dev && git pull origin dev`.

Jika ada yang gagal, pilih **Request changes** dan tulis temuanmu.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `common.sh: weatherflow.conf belum di-source` | Urutan `source` terbalik | Source `weatherflow.conf` dulu, lalu `common.sh` |
| `PERINGATAN: … logs tidak bisa ditulis` | `WF_HOME` belum di-set, jadi script menulis ke `/opt/weatherflow` | Ulangi Langkah 0.2, lalu buka terminal baru |
| Uji 5 `[GAGAL]`, kolom kosong | Format `top` berbeda (misalnya `KiB Mem`) | Jalankan `top -b -n 2 -d 1 \| head -5`, kirim output ke grup |
| `pre-commit: … mengandung CRLF` | File tersimpan dengan line ending Windows | `sed -i 's/\r$//' <file>` lalu `git add` ulang |
| `[PERINGATAN] belum executable` untuk `test_common.sh` | Lupa `chmod +x` | `chmod +x tests/test_common.sh && git add tests/test_common.sh` |

## Checklist akhir H2

- [ ] `Hasil: 19 lulus, 0 gagal`.
- [ ] PR `feature/sa-common` → `dev` dibuat, reviewer Kia.
- [ ] Pesan ke grup terkirim.
- [ ] PR Favian sudah di-review.
- [ ] Laporan harian dikirim ke grup (format di RENCANA_KERJA.md §4).

**Persiapan H3:** baca ARCHITECTURE.md §6.8 (arsip) dan §7 (permission, SSH). Besok kamu membuat `setup_system.sh` dan `archive_old_data.sh`.
