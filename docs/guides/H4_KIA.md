# H4 — Kia (Data Engineer)

**Tanggal:** Jumat, 11 Desember 2026 (sesi pertama; H5 menyusul di hari yang sama) · **Waktu:** ±2 jam · **Branch:** `feature/de-pipeline-dashboard`
**Reviewer PR-mu:** Favian · **Kamu me-review:** PR Marvin (`feature/sa-backup-cron`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `scripts/render_dashboard.sh` | Isi `web/template.html` dengan data terbaru → `index.html`; salin CSV ke `datasets/` untuk diunduh (R14, R15, R27, R28) |
| `scripts/run_pipeline.sh` | Orkestrator: jalankan semua tahap berurutan, pilih fallback jika API gagal, tulis `last_run.status`, kunci agar tidak berjalan ganda (R02, R10, R29) |

Dua script ini menyatukan semua script H2–H3. Setelah PR-mu di-merge, satu perintah `run_pipeline.sh` menjalankan seluruh pipeline, dan cron (buatan Marvin) memanggil perintah yang sama setiap jam.

**Selesai jika:** semua uji di Langkah 1–2 sesuai tabel, screenshot 📸 S13 tersimpan, PR dibuat, dan PR Marvin sudah di-review.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan | 5 menit |
| 1. `render_dashboard.sh` | 35 menit |
| 2. `run_pipeline.sh` | 40 menit |
| 3. Commit, push, PR | 10 menit |
| 4. Review PR Marvin | 20 menit |

---

## Langkah 0 — Persiapan

```bash
echo "$WF_HOME"                    # harus /home/<user>/weatherflow
cd ~/weatherflow
git switch dev
git pull origin dev
git switch -c feature/de-pipeline-dashboard
command -v flock rsync uptime      # harus 3 baris path
```
Jika `echo "$WF_HOME"` kosong, jalankan Langkah 0 di [H2_KIA.md](H2_KIA.md) lebih dulu. Jika `rsync` tidak ada: `sudo apt install rsync`.

**Cara menempel kode:** sama seperti H2–H3. Salin seluruh blok, lalu tempel di terminal, di folder `~/weatherflow`.

**Screenshot:** simpan di Google Drive tim, folder `Laporan WeatherFlow/Screenshot Laporan/`, dengan nama file yang tertulis di setiap tanda 📸.

---

## Langkah 1 — `scripts/render_dashboard.sh`

**Tujuan:** membuat halaman dashboard dari template Favian (H2) dan CSV buatanmu (H3). Script ini hanya menulis HTML statis, jadi Apache tidak menjalankan kode apa pun saat halaman dibuka.

**1.1 Buat script:**
```bash
cat > scripts/render_dashboard.sh <<'WF_EOF'
#!/usr/bin/env bash
# render_dashboard.sh — isi web/template.html dengan data terbaru, lalu terbitkan dashboard dan dataset.
# Input : web/template.html, data/clean/<RUN_DATE>/*.csv, logs/last_run.status, logs/backup.status
# Output: $WF_WEB_ROOT/index.html (644), $WF_WEB_ROOT/datasets/<tanggal>/*.csv (755/644),
#         $WF_WEB_ROOT/style.css (hanya disalin jika belum ada; pembaruan lewat deploy.sh)
# Exit  : 0 = sukses (data yang belum ada ditampilkan "-"), 2 = dependency, 5 = file/template
# Pemilik: Kia (Data Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §6.9, §6.10.
set -euo pipefail
export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../config/weatherflow.conf"
source "$SCRIPT_DIR/lib/common.sh"

require_cmd awk rsync find sort date df uptime

template="$SCRIPT_DIR/../web/template.html"
[[ -r "$template" ]] || die "$E_FILE" "template tidak ditemukan: $template"
clean_dir="$WF_DATA_DIR/clean/$RUN_DATE"
hourly_csv="$clean_dir/weather_hourly.csv"
summary_csv="$clean_dir/weather_summary.csv"
access_csv="$clean_dir/access_summary.csv"
run_status_file="$WF_LOG_DIR/last_run.status"
backup_status_file="$WF_LOG_DIR/backup.status"

# ── Fungsi bantu ────────────────────────────────────────────────────────
# html_escape <teks>: ubah & < > " menjadi entitas HTML (cegah XSS, §6.10).
# Pengganti ditulis dalam tanda kutip: di bash 5.2, & tanpa kutip berarti "teks yang cocok".
html_escape() {
    local s="$1"
    s="${s//&/"&amp;"}"
    s="${s//</"&lt;"}"
    s="${s//>/"&gt;"}"
    s="${s//\"/"&quot;"}"
    printf '%s' "$s"
}

# read_kv <file> <KEY>: baca nilai dari file KEY=value. File TIDAK di-source,
# supaya isi file tidak pernah dijalankan sebagai perintah.
read_kv() {
    [[ -r "$1" ]] || return 0
    awk -v key="$2" 'index($0, key "=") == 1 { print substr($0, length(key) + 2); exit }' "$1"
}

# csv_value <file> <kolom>: nilai kolom ke-N di baris data pertama (baris 2).
csv_value() {
    [[ -r "$1" ]] || return 0
    awk -F, -v col="$2" 'NR == 2 { print $col; exit }' "$1"
}

# metric_value <access_summary.csv> <metric>: nilai kolom 3 untuk metric tertentu.
metric_value() {
    [[ -r "$1" ]] || return 0
    awk -F, -v m="$2" '$1 == m { print $3; exit }' "$1"
}

# ── 1. Dataset untuk diunduh (§6.9) ─────────────────────────────────────
ensure_dir "$WF_WEB_ROOT"
ensure_dir "$WF_WEB_ROOT/datasets"
# --delete: tanggal yang sudah diarsipkan ikut hilang dari web.
# --chmod: salinan web bisa dibaca Apache; data/ asli tetap 750/640.
rsync -a --delete --chmod=D755,F644 "$WF_DATA_DIR/clean/" "$WF_WEB_ROOT/datasets/" \
    || die "$E_FILE" "rsync dataset ke $WF_WEB_ROOT/datasets gagal"

# ── 2. Nilai tunggal ({{NAMA}}) ─────────────────────────────────────────
finished_at="$(read_kv "$run_status_file" FINISHED_AT)"
last_updated="-"
[[ -z "$finished_at" ]] || last_updated="$(date -d "$finished_at" '+%Y-%m-%d %H:%M %Z' 2>/dev/null || echo "$finished_at")"
duration="$(read_kv "$run_status_file" DURATION_SEC)"
backup_at="$(read_kv "$backup_status_file" BACKUP_AT)"
[[ -z "$backup_at" ]] || backup_at="$(date -d "$backup_at" '+%Y-%m-%d %H:%M %Z' 2>/dev/null || echo "$backup_at")"

declare -A VALUES=(
    [LOCATION_NAME]="$LOCATION_NAME"
    [LAST_UPDATED]="$last_updated"
    [RUN_STATUS]="$(read_kv "$run_status_file" STATUS)"
    [DATA_SOURCE]="$(read_kv "$run_status_file" DATA_SOURCE)"
    [RUN_DURATION]="${duration:+$duration detik}"
    [FAILED_STEP]="$(read_kv "$run_status_file" FAILED_STEP)"
    [BACKUP_STATUS]="$(read_kv "$backup_status_file" BACKUP_STATUS)"
    [BACKUP_AT]="$backup_at"
    [TEMP_MIN]="$(csv_value "$summary_csv" 2)"
    [TEMP_MAX]="$(csv_value "$summary_csv" 3)"
    [TEMP_AVG]="$(csv_value "$summary_csv" 4)"
    [HUMIDITY_AVG]="$(csv_value "$summary_csv" 5)"
    [PRECIP_TOTAL]="$(csv_value "$summary_csv" 6)"
    [WIND_MAX]="$(csv_value "$summary_csv" 7)"
    [TOTAL_REQUESTS]="$(metric_value "$access_csv" total_requests)"
    [UNIQUE_IPS]="$(metric_value "$access_csv" unique_ips)"
    [SERVER_UPTIME]="$(uptime -p 2>/dev/null || true)"
    [SERVER_LOAD]="$(cut -d' ' -f1-3 /proc/loadavg 2>/dev/null || true)"
    [DISK_USAGE]="$(df -h "$WF_DATA_DIR" 2>/dev/null | awk 'NR == 2 { print $3 " dari " $2 " (" $5 ")" }' || true)"
)
# Status yang belum pernah ditulis ditampilkan BELUM (badge abu-abu).
[[ -n "${VALUES[RUN_STATUS]}" ]]    || VALUES[RUN_STATUS]="BELUM"
[[ -n "${VALUES[BACKUP_STATUS]}" ]] || VALUES[BACKUP_STATUS]="BELUM"

# ── 3. Blok (seluruh baris penanda diganti) ─────────────────────────────
empty_row() { printf '<tr><td colspan="%s" class="muted">Belum ada data</td></tr>' "$1"; }

if [[ -r "$hourly_csv" ]]; then
    # Tinggi batang: suhu minimum → 10%, maksimum → 100%. Jam tanpa data → 0%.
    temp_chart="$(awk -F, '
        NR > 1 {
            n++; hour[n] = substr($1, 12, 2); temp[n] = $2
            if ($2 != "") { v = $2 + 0; if (cnt == 0 || v < lo) lo = v; if (cnt == 0 || v > hi) hi = v; cnt++ }
        }
        END {
            for (i = 1; i <= n; i++) {
                if (temp[i] == "") { pct = 0; label = "tidak ada data" }
                else { pct = (hi > lo) ? int(10 + (temp[i] - lo) / (hi - lo) * 90) : 55; label = temp[i] " °C" }
                printf "<div class=\"bar\"><div class=\"bar-fill\" style=\"height:%d%%\" title=\"%s:00 · %s\"></div><span class=\"bar-label\">%s</span></div>\n", pct, hour[i], label, hour[i]
            }
        }' "$hourly_csv")"
    hourly_rows="$(awk -F, '
        function show(x) { return (x == "") ? "-" : x }
        NR > 1 { printf "<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>\n", substr($1, 12, 5), show($2), show($3), show($4), show($5) }' "$hourly_csv")"
else
    temp_chart='<p class="muted">Belum ada data cuaca untuk tanggal ini.</p>'
    hourly_rows="$(empty_row 5)"
fi

status_rows=""
top_rows=""
if [[ -r "$access_csv" ]]; then
    status_rows="$(awk -F, '$1 == "status" { printf "<tr><td>%s</td><td>%s</td></tr>\n", $2, $3 }' "$access_csv")"
    # Path berasal dari pengunjung → WAJIB di-escape. & diganti paling awal.
    top_rows="$(awk -F, '
        $1 == "top_path" {
            p = $2
            gsub(/%2C/, ",", p)
            gsub(/&/, "\\&amp;", p); gsub(/</, "\\&lt;", p); gsub(/>/, "\\&gt;", p); gsub(/"/, "\\&quot;", p)
            printf "<tr><td><code>%s</code></td><td>%s</td></tr>\n", p, $3
        }' "$access_csv")"
fi
[[ -n "$status_rows" ]] || status_rows="$(empty_row 2)"
[[ -n "$top_rows" ]]    || top_rows="$(empty_row 2)"

# Satu <li> per tanggal di web, terbaru di atas.
dataset_links=""
while IFS= read -r day; do
    item="<li><span class=\"dataset-date\">$day</span>"
    for file in weather_hourly.csv weather_summary.csv access_summary.csv; do
        if [[ -f "$WF_WEB_ROOT/datasets/$day/$file" ]]; then
            item+=" <a href=\"datasets/$day/$file\" download>$file</a>"
        fi
    done
    dataset_links+="$item</li>"$'\n'
done < <(find "$WF_WEB_ROOT/datasets" -mindepth 1 -maxdepth 1 -type d \
              -name '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' -printf '%f\n' | sort -r)
[[ -n "$dataset_links" ]] || dataset_links='<li class="muted">Belum ada dataset</li>'

declare -A BLOCKS=(
    [TEMP_CHART]="${temp_chart%$'\n'}"
    [HOURLY_TABLE]="${hourly_rows%$'\n'}"
    [STATUS_CODES]="${status_rows%$'\n'}"
    [TOP_PATHS]="${top_rows%$'\n'}"
    [DATASET_LINKS]="${dataset_links%$'\n'}"
)

# ── 4. Render ───────────────────────────────────────────────────────────
html="$(< "$template")"
for key in "${!VALUES[@]}"; do
    value="${VALUES[$key]}"
    html="${html//"{{$key}}"/"$(html_escape "${value:--}")"}"
done
# Cek SEBELUM blok disisipkan: isi blok (misalnya path dari pengunjung) boleh berisi teks apa pun.
leftover="$(grep -oE '\{\{[A-Z_]+\}\}' <<< "$html" | sort -u | tr '\n' ' ' || true)"
[[ -z "$leftover" ]] || die "$E_FILE" "template memakai placeholder yang tidak dikenal: $leftover"

index_file="$WF_WEB_ROOT/index.html"
wf_tmpfile index_tmp "$index_file"
unknown_block=""
while IFS= read -r line; do
    if [[ "$line" =~ \<!--\ BLOCK:([A-Z_]+)\ --\> ]]; then
        name="${BASH_REMATCH[1]}"
        if [[ -n "${BLOCKS[$name]+ada}" ]]; then
            printf '%s\n' "${BLOCKS[$name]}"
        else
            unknown_block="$name"
        fi
    else
        printf '%s\n' "$line"
    fi
done <<< "$html" > "$index_tmp"

[[ -z "$unknown_block" ]] || die "$E_FILE" "template memakai blok yang tidak dikenal: $unknown_block"
wf_commit "$index_tmp" "$index_file" 644

# style.css: deploy.sh yang memperbarui. Di sini hanya disalin jika belum ada (run pertama).
if [[ ! -f "$WF_WEB_ROOT/style.css" ]]; then
    wf_tmpfile css_tmp "$WF_WEB_ROOT/style.css"
    cp "$SCRIPT_DIR/../web/style.css" "$css_tmp"
    wf_commit "$css_tmp" "$WF_WEB_ROOT/style.css" 644
fi

log_info "dashboard ditulis: $index_file (status ${VALUES[RUN_STATUS]}, $(grep -c '<li>' <<< "$dataset_links" || true) tanggal dataset)"
printf '%s\n' "$index_file"
WF_EOF
chmod +x scripts/render_dashboard.sh
```

**1.2 Render data hari ini:**
```bash
./scripts/fetch_weather.sh >/dev/null && ./scripts/transform_weather.sh >/dev/null
./scripts/fetch_access_log.sh >/dev/null && ./scripts/transform_access_log.sh >/dev/null
./scripts/render_dashboard.sh; echo "exit=$?"
ls tmp/www tmp/www/datasets
grep -c 'class="bar"' tmp/www/index.html
grep -c '{{' tmp/www/index.html
grep -o 'data-status="[A-Z]*">Pipeline [A-Z]*' tmp/www/index.html
```
**Diharapkan:**
```
… [INFO] … [render_dashboard] dashboard ditulis: /home/<user>/weatherflow/tmp/www/index.html (status BELUM, N tanggal dataset)
/home/<user>/weatherflow/tmp/www/index.html
exit=0
tmp/www:
datasets  index.html  style.css

tmp/www/datasets:
2026-12-08  2026-12-09  2026-12-11   (sesuai folder di data/clean/)
24
0
data-status="BELUM">Pipeline BELUM
```
- `24`: satu batang grafik per jam.
- `0`: tidak ada placeholder yang tersisa.
- `BELUM`: `logs/last_run.status` belum ada, karena `run_pipeline.sh` baru dibuat di Langkah 2.

**1.3 Uji keamanan XSS dengan data contoh** (access log contoh H3 berisi path `<script>`):
```bash
RUN_DATE=2026-12-08 ./scripts/render_dashboard.sh >/dev/null
grep -o '<code>/search[^<]*</code>' tmp/www/index.html
```
**Diharapkan:** `<code>/search?q=&lt;script&gt;alert(1)&lt;/script&gt;</code>`. Tanda `<` dan `>` diubah menjadi `&lt;` dan `&gt;`, sehingga browser menampilkannya sebagai teks dan tidak menjalankannya.
Jika `data/clean/2026-12-08/` belum punya CSV cuaca, grafik menampilkan "Belum ada data cuaca". Itu normal: tanggal itu hanya dipakai untuk uji access log.

**1.4 Uji kondisi gagal:**

| Uji | Perintah | Hasil yang diharapkan |
|---|---|---|
| Tanggal tanpa data | `RUN_DATE=2026-11-20 ./scripts/render_dashboard.sh >/dev/null; echo "exit=$?"` lalu `grep -c 'Belum ada data' tmp/www/index.html` | `exit=0`, lalu `4` (tabel per jam, kode status, path teratas, dan grafik) |
| Template punya placeholder asing | `cp web/template.html /tmp/t.bak; echo '{{ASING}}' >> web/template.html; ./scripts/render_dashboard.sh; echo "exit=$?"; cp /tmp/t.bak web/template.html` | `template memakai placeholder yang tidak dikenal: {{ASING}}`, `exit=5`, `index.html` lama tidak berubah |

Setelah uji, jalankan lagi `./scripts/render_dashboard.sh >/dev/null` agar halaman kembali berisi data hari ini.

**1.5 Lihat tampilannya di browser** (opsional, jika VM-mu punya adapter Host-Only):
```bash
sudo rm -rf /var/www/html/preview && sudo cp -r tmp/www /var/www/html/preview && sudo chmod -R a+rX /var/www/html/preview
ip -4 addr show | grep 192.168
```
Buka `http://<IP Host-Only VM-mu>/preview/` dari Windows. Setelah selesai, hapus: `sudo rm -rf /var/www/html/preview`.

**Penjelasan:**

| Bagian | Fungsi |
|---|---|
| `read_kv` | Membaca `KEY=value` dengan `awk`. File status **tidak** di-`source`, supaya isi file tidak pernah dijalankan sebagai perintah |
| `html_escape` | Mengubah `& < > "` menjadi entitas HTML. `&` diganti paling awal agar `&lt;` tidak berubah lagi menjadi `&amp;lt;` |
| Pengganti dalam tanda kutip | Di bash 5.2, karakter `&` tanpa kutip di bagian pengganti `${var//pola/ganti}` berarti "teks yang cocok". Kutip membuat `&` dibaca apa adanya |
| Placeholder dicek sebelum blok disisipkan | Isi blok berasal dari data (misalnya path dari pengunjung). Path seperti `/{{X}}` tidak boleh membuat render gagal |
| `rsync -a --delete --chmod=D755,F644` | Salin `data/clean/` ke `datasets/`. `--chmod` membuat salinan bisa dibaca Apache; `data/` asli tetap `750/640`. `--delete` menghapus tanggal yang sudah diarsipkan dari web |
| `wf_tmpfile` + `wf_commit … 644` | Penulisan atomik: pengunjung tidak pernah melihat halaman setengah jadi |
| `style.css` hanya disalin jika belum ada | Pembaruan stylesheet adalah tugas `deploy.sh` (Favian, H3) |
| Grafik suhu | Suhu terendah = 10% tinggi, tertinggi = 100%. Jam tanpa data = 0% |

---

## Langkah 2 — `scripts/run_pipeline.sh`

**Tujuan:** menjalankan semua tahap dalam satu run dengan satu `RUN_DATE` dan satu `RUN_ID` (R10). Cek jaringan selalu dijalankan **sebelum** pengambilan data (R02).

**2.1 Buat script:**
```bash
cat > scripts/run_pipeline.sh <<'WF_EOF'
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
WF_EOF
chmod +x scripts/run_pipeline.sh
```

**Alur satu run:**
```
lock logs/pipeline.lock (flock) ── gagal? → WARN, exit 1 (run lain sedang berjalan)
resource_snapshot start
check_network ─┬─ OK → fetch_weather ─┬─ OK → JSON hari ini, DATA_SOURCE=api
               └─ gagal ──────────────┴─ gagal → sample/weather_fallback.json, STATUS=DEGRADED
transform_weather → fetch_access_log → transform_access_log   (gagal → STATUS=FAIL, tahap berikutnya dilewati)
archive_old_data                                               (gagal → WARN saja)
tulis logs/last_run.status
render_dashboard                                               (selalu dijalankan, juga saat FAIL)
resource_snapshot end → ringkasan satu baris → exit 0 (OK/DEGRADED) atau 1 (FAIL)
```

**2.2 Jalankan pipeline lengkap:**
```bash
./scripts/run_pipeline.sh; echo "exit=$?"
cat logs/last_run.status
```
**Diharapkan** (angka dan jumlah berbeda):
```
… [INFO] … [run_pipeline] === mulai run, RUN_DATE=2026-12-11 ===
… [INFO] … [check_network] gateway: 10.0.2.2 membalas ping
… [INFO] … [check_network] dns: api.open-meteo.com -> …
… [INFO] … [check_network] tcp443: port 443 di api.open-meteo.com terbuka
… [INFO] … [check_network] https: HTTP 200 dalam … s
… [INFO] … [fetch_weather] HTTP 200, … bytes -> …/data/raw/2026-12-11/weather_….json
… [INFO] … [transform_weather] sumber=api input=weather_….json -> weather_hourly.csv (24 jam), weather_summary.csv
… [INFO] … [fetch_access_log] N baris dari /var/log/apache2/access.log -> …
… [INFO] … [transform_access_log] N request, M IP unik dari access.log -> access_summary.csv
… [INFO] … [archive_old_data] selesai: N tanggal diarsipkan (batas: sebelum 2026-12-08, N=3 hari)
… [INFO] … [render_dashboard] dashboard ditulis: …/tmp/www/index.html (status OK, N tanggal dataset)
… [INFO] … [run_pipeline] === selesai: STATUS=OK DATA_SOURCE=api (… s) ===
STATUS=OK DATA_SOURCE=api FAILED_STEP=- DURATION=…s
exit=0
RUN_ID=20261211T…
STATUS=OK
DATA_SOURCE=api
STARTED_AT=2026-12-11T…+07:00
FINISHED_AT=2026-12-11T…+07:00
DURATION_SEC=…
FAILED_STEP=
```
Semua baris log memakai `run=` yang sama. Itu bukti satu run (R10).

> **CATATAN:** Folder uji lama (misalnya `2026-12-01` dan `2026-12-05` dari H3) lebih tua dari 3 hari, jadi ikut diarsipkan ke `data/archive/`. Ini perilaku yang benar (R25).

> 📸 **S13 — Screenshot wajib (R02, R10).** Isi layar: perintah dan output Langkah 2.2 (urutan check_network → fetch → transform → render, ringkasan `STATUS=OK`, dan isi `last_run.status`). Nama file: `S13_kia_run_pipeline.png`.

**2.3 Uji fallback, gagal, dan lock:**

| Uji | Perintah | Hasil yang diharapkan |
|---|---|---|
| API tidak bisa dihubungi | `API_HOST=offline.invalid ./scripts/run_pipeline.sh; echo "exit=$?"` | `[WARN] … tahap check_network gagal (exit 3)`, `memakai data fallback`, ringkasan `STATUS=DEGRADED DATA_SOURCE=fallback`, `exit=0` |
| Tahap data gagal | `WF_APACHE_LOG=/tidak/ada.log ./scripts/run_pipeline.sh; echo "exit=$?"` lalu `grep -o 'Tahap gagal</dt><dd>[^<]*' tmp/www/index.html` | `STATUS=FAIL … FAILED_STEP=fetch_access_log`, `exit=1`, dashboard tetap di-render dan menampilkan `fetch_access_log` |
| Dua run bersamaan | `flock logs/pipeline.lock sleep 20 &` lalu `./scripts/run_pipeline.sh; echo "exit=$?"; wait` | `[WARN] … pipeline lain masih berjalan …, run ini dibatalkan`, `exit=1`. `last_run.status` tidak berubah |
| Menunggu lock | `flock logs/pipeline.lock sleep 10 &` lalu `WF_LOCK_WAIT=30 ./scripts/run_pipeline.sh \| tail -1; wait` | Run menunggu ±10 detik, lalu berjalan normal: `STATUS=OK …` |

**2.4 Kembalikan ke kondisi normal** (uji fallback menimpa CSV hari ini dengan data contoh):
```bash
./scripts/run_pipeline.sh | tail -1
tail -2 logs/resource.log
```
**Diharapkan:** `STATUS=OK DATA_SOURCE=api …`, lalu 2 baris `resource.log` dengan kolom `start` dan `end` dari run yang sama. Ini data monitoring sumber daya (R11).

**Penjelasan keputusan:**

| Keputusan | Alasan |
|---|---|
| `exec 9> … ; flock -w "${WF_LOCK_WAIT:-0}" 9` | Kunci dipegang lewat file descriptor 9 selama script berjalan dan lepas otomatis saat proses selesai, termasuk jika crash. Cron memakai `0` (langsung batal); `deploy.sh` memakai `120` (menunggu) |
| `export RUN_DATE RUN_ID` | Semua script anak memakai tanggal dan ID yang sama, walaupun run melewati tengah malam (K13) |
| `export WF_MAIN_PID=$$` | `resource_snapshot` mengukur proses orkestrator, bukan proses anak yang sudah selesai |
| Fallback hanya untuk cuaca | Access log ada di mesin sendiri dan tidak bergantung pada internet. Jika access log gagal, itu masalah nyata → FAIL |
| `DEGRADED` exit 0 | Pipeline berhasil menghasilkan dashboard. Statusnya jujur: data bukan dari API (R29) |
| Status ditulis **sebelum** render | Dashboard selalu menampilkan hasil run yang sedang berjalan, bukan run sebelumnya |
| Render tetap jalan saat FAIL | Panel kesehatan harus menunjukkan tahap yang gagal. Jika render tidak jalan, dashboard diam-diam menampilkan status lama |
| Arsip gagal = WARN | Arsip adalah perawatan penyimpanan. Data hari ini tetap valid walaupun arsip gagal |

**Contoh jawaban Q&A — "Apa yang terjadi jika API mati saat demo?"** `check_network.sh` mendeteksi bahwa HTTPS ke API gagal. `run_pipeline.sh` lalu memakai `sample/weather_fallback.json`, menandai `DATA_SOURCE=fallback` dan `STATUS=DEGRADED`, dan dashboard menampilkan badge kuning. Pipeline tidak berhenti, dan pengunjung tahu bahwa data bukan data langsung dari API.

---

## Langkah 3 — Commit, push, dan PR

```bash
git status            # 2 file baru; data/, logs/, tmp/ TIDAK boleh muncul
git add scripts/render_dashboard.sh
git commit -m "feat(dashboard): render_dashboard isi template dan terbitkan dataset"
git add scripts/run_pipeline.sh
git commit -m "feat(pipeline): run_pipeline orkestrator dengan fallback, lock, dan status"
git push -u origin feature/de-pipeline-dashboard
```
Buat PR: base **`dev`**, judul `feat(pipeline): run_pipeline dan render_dashboard`, reviewer **Favian**. Tempel output Langkah 2.2 dan hasil tabel 2.3 di deskripsi.

---

## Langkah 4 — Review PR Marvin (segera setelah PR dibuat)

PR `feature/sa-backup-cron` berisi `scripts/backup.sh`, `scripts/restore.sh`, dan `config/weatherflow.cron`. VM-mu tidak punya user `wfbackup`, jadi yang kamu uji di sini adalah **sintaks, jalur gagal, dan sambungan ke dashboard buatanmu**. Marvin menguji backup asli di VM-nya.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/sa-backup-cron
bash -n scripts/backup.sh && bash -n scripts/restore.sh && echo "sintaks OK"
grep -v '^#' config/weatherflow.cron | grep -v '^$'

# Jalur gagal: kunci SSH tidak ada → exit 6 dan backup.status = FAIL
BACKUP_SSH_KEY=/tidak/ada ./scripts/backup.sh; echo "exit=$?"
cat logs/backup.status

# Restore menolak menimpa data asli
./scripts/restore.sh "$WF_HOME/data"; echo "exit=$?"

# Sambungan ke dashboard: badge backup harus FAIL (pakai script dari branch-mu)
git show feature/de-pipeline-dashboard:scripts/render_dashboard.sh > /tmp/render.sh
cp /tmp/render.sh scripts/render_dashboard.sh && chmod +x scripts/render_dashboard.sh
./scripts/render_dashboard.sh >/dev/null
grep -o 'data-status="[A-Z]*">[A-Z]*</span>' tmp/www/index.html | tail -1
rm scripts/render_dashboard.sh logs/backup.status
```
**Diharapkan:**
- `sintaks OK`.
- 5 baris aktif cron: `SHELL=/bin/bash`, `PATH=…`, `MAILTO=""`, baris `0 * * * * …run_pipeline.sh…`, baris `30 */6 * * * …backup.sh…`.
- `kunci SSH tidak bisa dibaca: /tidak/ada …`, `exit=6`; `backup.status` berisi `BACKUP_STATUS=FAIL`.
- `tujuan restore tidak boleh folder data asli …`, `exit=2`.
- Badge terakhir (backup): `data-status="FAIL">FAIL</span>`. Badge sebelumnya adalah status run.

**Daftar periksa:**
- [ ] Hasil di atas sesuai.
- [ ] `git ls-files -s scripts/backup.sh scripts/restore.sh` → `100755`.
- [ ] Deskripsi PR memuat output backup **sukses** dan `restore` `IDENTIK` dari VM Marvin.

Jika semua tercentang: **Approve** → **Merge pull request**. Lalu `git switch dev && git pull origin dev`.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `perintah tidak ditemukan: rsync` | Paket belum terpasang | `sudo apt install rsync` |
| `template tidak ditemukan` | Script dijalankan dari salinan di luar repo | Jalankan dari `~/weatherflow/scripts/` |
| Grafik kosong padahal CSV ada | `RUN_DATE` berbeda dengan folder `data/clean/` | `ls data/clean/`, lalu jalankan dengan `RUN_DATE` yang benar |
| Selalu `pipeline lain masih berjalan` | Ada proses `flock … sleep` dari uji yang masih jalan | `jobs`, lalu `wait` atau `kill %1` |
| `STATUS=FAIL FAILED_STEP=fetch_weather` | API gagal **dan** `sample/weather_fallback.json` tidak ada | `ls sample/`; file itu dibuat di H2 |
| Badge `BELUM` setelah run | `index.html` dari render lama | Jalankan ulang `./scripts/run_pipeline.sh` |

## Checklist akhir H4

- [ ] `render_dashboard.sh`: 24 batang, 0 placeholder, XSS ter-escape, uji gagal sesuai tabel.
- [ ] `run_pipeline.sh`: `STATUS=OK`, fallback `DEGRADED`, FAIL di `fetch_access_log`, lock menolak run kedua.
- [ ] 📸 S13 tersimpan di Drive.
- [ ] PR `feature/de-pipeline-dashboard` dibuat, reviewer Favian.
- [ ] PR Marvin di-review.
- [ ] Laporan harian dikirim ke grup.

**Persiapan H5:** uji data di VM integrasi (isi CSV vs perhitungan manual, mode fallback). Screenshot 📸 S20 (struktur folder data) dan 📸 S21 (dashboard FAIL/DEGRADED) diambil di H5.
