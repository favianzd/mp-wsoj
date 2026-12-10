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
