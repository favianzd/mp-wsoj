#!/usr/bin/env bash
# deploy.sh — terapkan versi terbaru repo di VM integrasi: permission, aset web, lalu jalankan ulang pipeline.
# Dipanggil oleh hooks/post-merge setelah `git pull` di branch main. Bisa juga dijalankan manual:
#   sudo -u weatherflow /opt/weatherflow/scripts/deploy.sh
# Input : repo di $WF_HOME (milik user deploy, default weatherflow; override uji: WF_DEPLOY_USER)
# Output: $WF_WEB_ROOT/style.css, satu run pipeline baru, satu baris di $WF_LOG_DIR/deploy.log
# Exit  : 0 = sukses, 1 = pipeline gagal, 2 = user/lokasi salah, 5 = file/permission
# Pemilik: Favian (DevOps Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §8.3.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd git find cp date

deploy_user="${WF_DEPLOY_USER:-weatherflow}"
repo_dir="$(cd "$SCRIPT_DIR/.." && pwd)"
started="$(date +%s)"

# ── 1. Pastikan konteks benar ───────────────────────────────────────────
[[ "$(id -un)" == "$deploy_user" ]] \
    || die "$E_CONFIG" "deploy harus dijalankan sebagai $deploy_user (sekarang: $(id -un)). Contoh: sudo -u $deploy_user $0"
[[ "$repo_dir" == "$(cd "$WF_HOME" 2>/dev/null && pwd)" ]] \
    || die "$E_CONFIG" "deploy harus dari repo di $WF_HOME, bukan $repo_dir"

commit="$(git -C "$repo_dir" rev-parse --short HEAD)"
branch="$(git -C "$repo_dir" rev-parse --abbrev-ref HEAD)"
log_info "mulai deploy $branch@$commit"

# ── 2. Permission script (§7.1) ─────────────────────────────────────────
# Git hanya menyimpan bit executable. Setelah pull, mode dikembalikan:
# script executable → 700, script yang di-source (lib/) → 600.
find "$repo_dir/scripts" "$repo_dir/hooks" -type f -perm -u+x -exec chmod 700 {} + \
    || die "$E_FILE" "chmod 700 gagal"
find "$repo_dir/scripts" -type f ! -perm -u+x -exec chmod 600 {} + \
    || die "$E_FILE" "chmod 600 gagal"
log_info "permission script diterapkan (700/600)"

# ── 3. Aset web ─────────────────────────────────────────────────────────
# index.html dibuat render_dashboard.sh; deploy hanya menyalin stylesheet.
ensure_dir "$WF_WEB_ROOT"
wf_tmpfile css_tmp "$WF_WEB_ROOT/style.css"
cp "$repo_dir/web/style.css" "$css_tmp"
wf_commit "$css_tmp" "$WF_WEB_ROOT/style.css" 644
log_info "style.css disalin ke $WF_WEB_ROOT"

# ── 4. Jalankan ulang pipeline (K6) ─────────────────────────────────────
# WF_LOCK_WAIT=120: jika cron sedang menjalankan pipeline, tunggu maksimal 120 detik.
pipeline_result="skip"
deploy_rc="$E_OK"
if [[ -x "$repo_dir/scripts/run_pipeline.sh" ]]; then
    pipeline_rc=0
    WF_LOCK_WAIT=120 "$repo_dir/scripts/run_pipeline.sh" || pipeline_rc=$?
    pipeline_result="exit$pipeline_rc"
    if (( pipeline_rc != 0 )); then
        log_error "pipeline gagal saat deploy (exit $pipeline_rc)"
        deploy_rc="$E_GENERAL"
    fi
else
    log_warn "run_pipeline.sh belum ada, tahap pipeline dilewati"
fi

# ── 5. Catat hasil ──────────────────────────────────────────────────────
status="OK"
(( deploy_rc == 0 )) || status="FAIL"
duration=$(( $(date +%s) - started ))
printf '%s commit=%s branch=%s status=%s pipeline=%s duration=%ss\n' \
    "$(date +%Y-%m-%dT%H:%M:%S%:z)" "$commit" "$branch" "$status" "$pipeline_result" "$duration" \
    >> "$WF_LOG_DIR/deploy.log"
log_info "deploy $status ($commit, ${duration}s) -> logs/deploy.log"
exit "$deploy_rc"
