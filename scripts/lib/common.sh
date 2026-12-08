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
