#!/usr/bin/env bash
# run_pipeline.sh — orkestrator: jalankan semua tahap pipeline berurutan dalam satu run.
# Urutan: check_network → fetch_weather (fallback jika gagal) → transform_weather
#         → fetch_access_log → transform_access_log → archive_old_data → status → render_dashboard
# Input : WF_LOCK_WAIT (detik menunggu lock; default 0 = langsung batal jika ada run lain)
# Output: semua file data, logs/last_run.status, dashboard; ringkasan satu baris di stdout
# Exit  : 0 = OK atau DEGRADED (fallback), 1 = FAIL atau run lain sedang berjalan
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §6.3, §10, K13, K25.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd flock date

# Satu RUN_DATE dan RUN_ID untuk semua tahap (K13). Diwariskan ke script anak lewat export,
# jadi run yang melewati tengah malam tetap memakai satu folder tanggal.
export RUN_DATE RUN_ID
# PID orkestrator: resource_snapshot di semua tahap mengukur proses ini.
export WF_MAIN_PID=$$

# ── Lock: cegah dua pipeline berjalan bersamaan (cron + deploy) ─────────
ensure_dir "$WF_LOG_DIR"
exec 9> "$WF_LOG_DIR/pipeline.lock"
if ! flock -w "${WF_LOCK_WAIT:-0}" 9; then
    log_warn "pipeline lain masih berjalan (lock: $WF_LOG_DIR/pipeline.lock), run ini dibatalkan"
    exit "$E_GENERAL"
fi

started_epoch="$(date +%s)"
started_at="$(date +%Y-%m-%dT%H:%M:%S%:z)"
status="OK"
data_source="api"
failed_step=""
log_info "=== mulai run, RUN_DATE=$RUN_DATE ==="
resource_snapshot start

# step <nama> <perintah...>: jalankan satu tahap, simpan stdout-nya di STEP_OUT.
# Kegagalan dicatat WARN; keputusan lanjut/berhenti dibuat pemanggil.
STEP_OUT=""
step() {
    local name="$1"
    shift
    local rc=0
    STEP_OUT="$("$@")" || rc=$?
    if (( rc != 0 )); then
        log_warn "tahap $name gagal (exit $rc)"
    fi
    return "$rc"
}

# fail_at <nama>: tandai run FAIL di tahap pertama yang gagal.
fail_at() {
    status="FAIL"
    [[ -n "$failed_step" ]] || failed_step="$1"
}

# write_status: tulis logs/last_run.status (§6.3) secara atomik.
write_status() {
    local finished_epoch finished_at tmp
    finished_epoch="$(date +%s)"
    finished_at="$(date +%Y-%m-%dT%H:%M:%S%:z)"
    wf_tmpfile tmp "$WF_LOG_DIR/last_run.status"
    printf 'RUN_ID=%s\nSTATUS=%s\nDATA_SOURCE=%s\nSTARTED_AT=%s\nFINISHED_AT=%s\nDURATION_SEC=%s\nFAILED_STEP=%s\n' \
        "$RUN_ID" "$status" "$data_source" "$started_at" "$finished_at" \
        "$(( finished_epoch - started_epoch ))" "$failed_step" > "$tmp"
    wf_commit "$tmp" "$WF_LOG_DIR/last_run.status"
}

# ── 1–2. Jaringan dan data cuaca (R02: cek jaringan SEBELUM menarik data) ─
weather_json=""
if step check_network "$SCRIPT_DIR/check_network.sh" && step fetch_weather "$SCRIPT_DIR/fetch_weather.sh"; then
    weather_json="$STEP_OUT"
elif [[ -r "$WF_SAMPLE_DIR/weather_fallback.json" ]]; then
    weather_json="$WF_SAMPLE_DIR/weather_fallback.json"
    data_source="fallback"
    status="DEGRADED"
    log_warn "API tidak bisa dipakai, memakai data fallback: $weather_json"
else
    fail_at fetch_weather
fi

# ── 3. Transformasi cuaca ───────────────────────────────────────────────
if [[ "$status" != "FAIL" ]]; then
    export DATA_SOURCE="$data_source"
    step transform_weather "$SCRIPT_DIR/transform_weather.sh" "$weather_json" || fail_at transform_weather
fi

# ── 4–5. Access log Apache ──────────────────────────────────────────────
if [[ "$status" != "FAIL" ]]; then
    step fetch_access_log "$SCRIPT_DIR/fetch_access_log.sh" || fail_at fetch_access_log
fi
if [[ "$status" != "FAIL" ]]; then
    step transform_access_log "$SCRIPT_DIR/transform_access_log.sh" || fail_at transform_access_log
fi

# ── 6. Arsip data lama (bukan tahap inti: gagal → WARN saja, §6.8) ──────
step archive_old_data "$SCRIPT_DIR/archive_old_data.sh" || log_warn "arsip gagal, run tidak ditandai FAIL"

# ── 7–8. Status lalu dashboard ──────────────────────────────────────────
# Status ditulis SEBELUM render, supaya dashboard menampilkan hasil run ini.
# Dashboard tetap di-render saat FAIL, supaya panel kesehatan menunjukkan tahap yang gagal (R29).
write_status
if ! step render_dashboard "$SCRIPT_DIR/render_dashboard.sh"; then
    fail_at render_dashboard
    write_status
fi

resource_snapshot end
duration=$(( $(date +%s) - started_epoch ))
log_info "=== selesai: STATUS=$status DATA_SOURCE=$data_source${failed_step:+ FAILED_STEP=$failed_step} (${duration} s) ==="
echo "STATUS=$status DATA_SOURCE=$data_source FAILED_STEP=${failed_step:--} DURATION=${duration}s"

[[ "$status" != "FAIL" ]] || exit "$E_GENERAL"
exit "$E_OK"
