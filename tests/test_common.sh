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
