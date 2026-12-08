# H2 — Favian (DevOps Engineer)

**Tanggal:** Selasa, 8 Desember 2026 · **Waktu:** ±2 jam · **Branch:** `feature/do-dashboard-template`
**Reviewer PR-mu:** Marvin · **Kamu me-review:** PR Kia (`feature/de-ingest-weather`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md)

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `web/template.html` | Kerangka dashboard dengan placeholder `{{NAMA}}` dan penanda blok (ARCHITECTURE.md §6.10) |
| `web/style.css` | Tampilan dashboard: kartu, grafik batang CSS, tabel, badge status |
| `tests/preview_template.sh` | Mengisi template dengan data contoh untuk cek tampilan. Juga contoh format HTML yang harus dibuat `render_dashboard.sh` |

**Selesai jika:** preview tampil benar di `http://192.168.26.10/preview/`, PR ke `dev` sudah dibuat, PR Kia sudah di-review, dan ketiga PR H2 sudah di-merge sebelum 21.00.

| Langkah | Perkiraan waktu |
|---|---|
| 0. PR rencana + mode pengembangan | 10 menit |
| 1. Template, CSS, preview | 30 menit |
| 2. Cek tampilan di VM integrasi | 15 menit |
| 3. Commit, push, PR | 10 menit |
| 4. Review + merge PR Kia | 30 menit |
| 5. Pemantauan akhir hari | 15 menit |

---

## Langkah 0 — PR rencana kerja

Dokumen ini dan panduan Kia/Marvin ada di PR `feature/do-rencana-h2`. Minta Marvin atau Kia meng-approve PR itu **sebelum sesi H2 dimulai**. Selama PR belum di-merge, mereka bisa membuka panduan langsung dari branch:
`https://github.com/favianzd/mp-wsoj/blob/feature/do-rencana-h2/docs/guides/H2_KIA.md` (ganti nama file untuk Marvin).

**Mode pengembangan (sekali saja, wajib sebelum Langkah 4).** Script pipeline menulis ke `$WF_HOME`. Tanpa variabel ini, script memakai `/opt/weatherflow`, yang baru dibuat pada H4. Akibatnya `fetch_weather.sh` gagal dengan exit 5.
```bash
cat >> ~/.bashrc <<'WF_EOF'
# WeatherFlow — mode pengembangan (ARCHITECTURE.md §4)
export WF_HOME="$HOME/weatherflow"
export WF_WEB_ROOT="$HOME/weatherflow/tmp/www"
WF_EOF
source ~/.bashrc
echo "$WF_HOME"
```
**Diharapkan:** `/home/favian/weatherflow`.

> **CATATAN:** Variabel ini hanya berlaku untuk user `favian`. Pipeline asli di VM integrasi berjalan sebagai user `weatherflow` (mulai H4) dan tetap memakai `/opt/weatherflow`.

---

## Langkah 1 — Template, CSS, dan preview

> **CATATAN:** Ketiga file ini sudah diuji di laptop (preview di browser, 24 batang grafik, tidak ada placeholder tersisa). Kamu bisa menempelnya di VM, atau minta Claude Code membuatnya langsung di branch dari Windows.

**1.1 Buat branch di VM integrasi:**
```bash
cd ~/weatherflow
git switch dev
git pull origin dev
git switch -c feature/do-dashboard-template
```

**1.2 Template:**
```bash
cat > web/template.html <<'WF_EOF'
<!DOCTYPE html>
<!--
  template.html - kerangka dashboard WeatherFlow.
  Pemilik: Favian (DevOps Engineer). Diisi oleh scripts/render_dashboard.sh (Kia).
  Kontrak placeholder dan blok: docs/architecture/ARCHITECTURE.md bagian 6.10.
  Tanpa JavaScript (K7).
  PERHATIAN: jangan menulis contoh placeholder atau penanda blok di komentar ini,
  karena render akan menggantinya juga.
-->
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <!-- Muat ulang halaman tiap 5 menit, tanpa JavaScript. Pipeline jalan tiap jam. -->
    <meta http-equiv="refresh" content="300">
    <title>WeatherFlow — {{LOCATION_NAME}}</title>
    <link rel="stylesheet" href="style.css">
</head>
<body>

<header class="site-header">
    <div class="wrap header-inner">
        <div>
            <h1>WeatherFlow</h1>
            <p class="subtitle">Data cuaca per jam {{LOCATION_NAME}} &amp; statistik server</p>
        </div>
        <div class="header-meta">
            <span class="badge" data-status="{{RUN_STATUS}}">Pipeline {{RUN_STATUS}}</span>
            <span class="muted">Diperbarui {{LAST_UPDATED}}</span>
        </div>
    </div>
</header>

<main class="wrap">

    <section class="section">
        <h2>Ringkasan cuaca hari ini</h2>
        <div class="cards">
            <div class="card"><span class="card-label">Suhu minimum</span><span class="card-value">{{TEMP_MIN}}<small> &deg;C</small></span></div>
            <div class="card"><span class="card-label">Suhu maksimum</span><span class="card-value">{{TEMP_MAX}}<small> &deg;C</small></span></div>
            <div class="card"><span class="card-label">Suhu rata-rata</span><span class="card-value">{{TEMP_AVG}}<small> &deg;C</small></span></div>
            <div class="card"><span class="card-label">Kelembapan rata-rata</span><span class="card-value">{{HUMIDITY_AVG}}<small> %</small></span></div>
            <div class="card"><span class="card-label">Total presipitasi</span><span class="card-value">{{PRECIP_TOTAL}}<small> mm</small></span></div>
            <div class="card"><span class="card-label">Angin maksimum</span><span class="card-value">{{WIND_MAX}}<small> km/jam</small></span></div>
        </div>
    </section>

    <section class="section">
        <h2>Suhu per jam (&deg;C)</h2>
        <div class="panel">
            <div class="chart" role="img" aria-label="Grafik batang suhu per jam">
<!-- BLOCK:TEMP_CHART -->
            </div>
        </div>
    </section>

    <section class="section">
        <h2>Data per jam</h2>
        <div class="panel table-wrap">
            <table>
                <thead>
                    <tr><th>Jam</th><th>Suhu (&deg;C)</th><th>Kelembapan (%)</th><th>Presipitasi (mm)</th><th>Angin (km/jam)</th></tr>
                </thead>
                <tbody>
<!-- BLOCK:HOURLY_TABLE -->
                </tbody>
            </table>
        </div>
    </section>

    <section class="section">
        <h2>Akses web server hari ini</h2>
        <div class="cards cards-2">
            <div class="card"><span class="card-label">Total request</span><span class="card-value">{{TOTAL_REQUESTS}}</span></div>
            <div class="card"><span class="card-label">IP unik</span><span class="card-value">{{UNIQUE_IPS}}</span></div>
        </div>
        <div class="grid-2">
            <div class="panel">
                <h3>Kode status HTTP</h3>
                <table>
                    <thead><tr><th>Kode</th><th>Jumlah</th></tr></thead>
                    <tbody>
<!-- BLOCK:STATUS_CODES -->
                    </tbody>
                </table>
            </div>
            <div class="panel">
                <h3>Path terbanyak (top 5)</h3>
                <table>
                    <thead><tr><th>Path</th><th>Jumlah</th></tr></thead>
                    <tbody>
<!-- BLOCK:TOP_PATHS -->
                    </tbody>
                </table>
            </div>
        </div>
    </section>

    <section class="section grid-2">
        <div class="panel">
            <h3>Kesehatan pipeline</h3>
            <dl class="facts">
                <dt>Status run terakhir</dt><dd><span class="badge" data-status="{{RUN_STATUS}}">{{RUN_STATUS}}</span></dd>
                <dt>Waktu run</dt><dd>{{LAST_UPDATED}}</dd>
                <dt>Durasi</dt><dd>{{RUN_DURATION}}</dd>
                <dt>Sumber data</dt><dd><span class="source" data-source="{{DATA_SOURCE}}">{{DATA_SOURCE}}</span></dd>
                <dt>Tahap gagal</dt><dd>{{FAILED_STEP}}</dd>
                <dt>Backup terakhir</dt><dd><span class="badge" data-status="{{BACKUP_STATUS}}">{{BACKUP_STATUS}}</span> {{BACKUP_AT}}</dd>
            </dl>
        </div>
        <div class="panel">
            <h3>Server</h3>
            <dl class="facts">
                <dt>Uptime</dt><dd>{{SERVER_UPTIME}}</dd>
                <dt>Load average</dt><dd>{{SERVER_LOAD}}</dd>
                <dt>Penggunaan disk</dt><dd>{{DISK_USAGE}}</dd>
            </dl>
        </div>
    </section>

    <section class="section">
        <h2>Unduh dataset (CSV)</h2>
        <div class="panel">
            <ul class="dataset-list">
<!-- BLOCK:DATASET_LINKS -->
            </ul>
        </div>
    </section>

</main>

<footer class="site-footer">
    <div class="wrap">
        <p>Data cuaca: <a href="https://open-meteo.com/">Open-Meteo.com</a>, lisensi
           <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>.</p>
        <p class="muted">Halaman ini dibuat otomatis oleh pipeline Bash · Mini Project Workshop Sistem Operasi dan Jaringan</p>
    </div>
</footer>

</body>
</html>
WF_EOF
```

**1.3 Stylesheet:**
```bash
cat > web/style.css <<'WF_EOF'
/* style.css — tampilan dashboard WeatherFlow.
   Pemilik: Favian (DevOps Engineer). Disalin ke web root oleh scripts/deploy.sh.
   Kelas yang dipakai render_dashboard.sh: .bar, .bar-fill, .bar-label, .dataset-list,
   atribut data-status (OK | DEGRADED | FAIL) dan data-source (api | fallback). */

:root {
    --bg: #f5f7fa;
    --surface: #ffffff;
    --text: #1f2933;
    --muted: #616e7c;
    --border: #e4e7eb;
    --accent: #2563eb;
    --accent-soft: #dbeafe;
    --ok: #15803d;      --ok-bg: #dcfce7;
    --warn: #b45309;    --warn-bg: #fef3c7;
    --fail: #b91c1c;    --fail-bg: #fee2e2;
    --radius: 10px;
}

* { box-sizing: border-box; }

body {
    margin: 0;
    background: var(--bg);
    color: var(--text);
    font-family: system-ui, -apple-system, "Segoe UI", Roboto, "Noto Sans", sans-serif;
    font-size: 15px;
    line-height: 1.5;
}

.wrap { max-width: 1100px; margin: 0 auto; padding: 0 20px; }
.muted { color: var(--muted); }
a { color: var(--accent); }

/* ── Header ─────────────────────────────────────────────────── */
.site-header { background: var(--surface); border-bottom: 1px solid var(--border); }
.header-inner {
    display: flex; flex-wrap: wrap; gap: 12px;
    align-items: center; justify-content: space-between;
    padding: 18px 20px;
}
h1 { margin: 0; font-size: 24px; letter-spacing: -0.02em; }
.subtitle { margin: 2px 0 0; color: var(--muted); }
.header-meta { display: flex; flex-direction: column; align-items: flex-end; gap: 4px; font-size: 13px; }

/* ── Section dan panel ──────────────────────────────────────── */
.section { margin: 28px 0; }
h2 { font-size: 17px; margin: 0 0 12px; }
h3 { font-size: 15px; margin: 0 0 10px; }
.panel {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 16px;
}
.grid-2 { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 16px; }
.section.grid-2 { align-items: start; }

/* ── Kartu angka ────────────────────────────────────────────── */
.cards { display: grid; grid-template-columns: repeat(auto-fit, minmax(160px, 1fr)); gap: 12px; }
.cards-2 { margin-bottom: 16px; }
.card {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 14px 16px;
    display: flex; flex-direction: column; gap: 4px;
}
.card-label { font-size: 13px; color: var(--muted); }
.card-value { font-size: 26px; font-weight: 600; letter-spacing: -0.02em; }
.card-value small { font-size: 14px; font-weight: 400; color: var(--muted); }

/* ── Grafik batang suhu (CSS saja) ──────────────────────────── */
/* render_dashboard.sh membuat 24 elemen:
   <div class="bar"><div class="bar-fill" style="height:NN%" title="27.8 °C"></div><span class="bar-label">00</span></div> */
.chart {
    display: flex; align-items: stretch; gap: 4px;
    height: 220px;
    padding-bottom: 22px;          /* ruang untuk label jam */
}
.bar { position: relative; flex: 1; display: flex; align-items: flex-end; }
.bar-fill {
    width: 100%;
    min-height: 2px;
    background: linear-gradient(180deg, #60a5fa, var(--accent));
    border-radius: 4px 4px 0 0;
}
.bar-fill:hover { background: #1d4ed8; }
.bar-label {
    position: absolute; top: 100%; left: 0; right: 0;
    margin-top: 4px;
    font-size: 11px; color: var(--muted); text-align: center;
}

/* ── Tabel ──────────────────────────────────────────────────── */
.table-wrap { overflow-x: auto; }
table { width: 100%; border-collapse: collapse; font-size: 14px; }
th, td { padding: 7px 10px; text-align: left; border-bottom: 1px solid var(--border); }
th { font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; color: var(--muted); font-weight: 600; }
tbody tr:last-child td { border-bottom: none; }
td code { font-size: 13px; background: var(--bg); padding: 1px 5px; border-radius: 4px; word-break: break-all; }

/* ── Daftar fakta (kesehatan pipeline, server) ──────────────── */
.facts { display: grid; grid-template-columns: max-content 1fr; gap: 8px 16px; margin: 0; }
.facts dt { color: var(--muted); }
.facts dd { margin: 0; font-weight: 500; }

/* ── Badge status (warna dari atribut data-status) ──────────── */
.badge {
    display: inline-block;
    padding: 2px 10px;
    border-radius: 999px;
    font-size: 12px; font-weight: 600;
    background: var(--border); color: var(--text);
}
.badge[data-status="OK"]       { background: var(--ok-bg);   color: var(--ok); }
.badge[data-status="DEGRADED"] { background: var(--warn-bg); color: var(--warn); }
.badge[data-status="FAIL"]     { background: var(--fail-bg); color: var(--fail); }
.source[data-source="fallback"] { color: var(--warn); font-weight: 600; }

/* ── Daftar unduhan dataset ─────────────────────────────────── */
.dataset-list { list-style: none; margin: 0; padding: 0; }
.dataset-list li {
    display: flex; flex-wrap: wrap; gap: 6px 14px; align-items: baseline;
    padding: 8px 0; border-bottom: 1px solid var(--border);
}
.dataset-list li:last-child { border-bottom: none; }
.dataset-date { font-weight: 600; min-width: 100px; }

/* ── Footer ─────────────────────────────────────────────────── */
.site-footer { border-top: 1px solid var(--border); margin-top: 40px; padding: 18px 0; font-size: 13px; }
.site-footer p { margin: 4px 0; }

@media (max-width: 600px) {
    .header-meta { align-items: flex-start; }
    .bar-label { font-size: 9px; }
    .card-value { font-size: 22px; }
}
WF_EOF
```

**1.4 Script preview:**
```bash
cat > tests/preview_template.sh <<'WF_EOF'
#!/usr/bin/env bash
# preview_template.sh — isi web/template.html dengan DATA CONTOH untuk mengecek tampilan,
# tanpa menunggu pipeline. Juga menjadi contoh format potongan HTML yang harus dibuat
# render_dashboard.sh (ARCHITECTURE.md §6.10).
# Pemakaian (dari root repo):
#   ./tests/preview_template.sh              → hasil di tmp/preview/index.html
#   ./tests/preview_template.sh <folder>     → hasil di <folder>/index.html
# Exit: 0 = semua placeholder dan blok terisi, 1 = ada yang tersisa / blok tidak dikenal.
# Pemilik: Favian (DevOps Engineer).
set -euo pipefail
export LC_ALL=C

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE="$REPO_DIR/web/template.html"
OUT_DIR="${1:-$REPO_DIR/tmp/preview}"
mkdir -p "$OUT_DIR"

# ── Nilai tunggal ({{NAMA}}) ────────────────────────────────────────────
declare -A VALUES=(
    [LOCATION_NAME]="Surabaya"
    [LAST_UPDATED]="2026-12-08 10:00 WIB"
    [RUN_STATUS]="OK"
    [DATA_SOURCE]="api"
    [RUN_DURATION]="4 detik"
    [FAILED_STEP]="-"
    [BACKUP_STATUS]="OK"
    [BACKUP_AT]="2026-12-08 06:30 WIB"
    [TEMP_MIN]="25.1"
    [TEMP_MAX]="31.9"
    [TEMP_AVG]="28.0"
    [HUMIDITY_AVG]="80.4"
    [PRECIP_TOTAL]="6.2"
    [WIND_MAX]="12.6"
    [TOTAL_REQUESTS]="180"
    [UNIQUE_IPS]="3"
    [SERVER_UPTIME]="up 2 hours, 5 minutes"
    [SERVER_LOAD]="0.12 0.10 0.05"
    [DISK_USAGE]="3.1G dari 19G (17%)"
)

# ── Blok (seluruh baris penanda diganti) ────────────────────────────────
temps=(26.4 26.0 25.6 25.3 25.1 25.2 26.0 27.3 28.6 29.8 30.7 31.4 31.9 31.6 30.9 30.0 29.1 28.3 27.7 27.3 27.0 26.8 26.6 26.5)
humid=(88 89 90 91 92 91 88 83 78 73 69 66 64 65 68 72 76 79 82 84 85 86 87 88)
precip=(0.00 0.00 0.00 0.10 0.00 0.00 0.00 0.00 0.00 0.00 0.00 0.00 0.40 1.20 2.70 1.50 0.30 0.00 0.00 0.00 0.00 0.00 0.00 0.00)
wind=(3.2 2.9 2.5 2.4 2.1 2.6 3.8 5.9 7.7 9.4 10.8 11.9 12.6 12.1 11.0 9.6 8.0 6.4 5.2 4.6 4.1 3.8 3.5 3.3)

# Tinggi batang: suhu minimum → 10%, suhu maksimum → 100% (skala yang sama dipakai render).
chart=""
rows=""
for h in $(seq 0 23); do
    hh="$(printf '%02d' "$h")"
    pct="$(awk -v t="${temps[$h]}" -v lo=25.1 -v hi=31.9 'BEGIN { printf "%d", 10 + (t - lo) / (hi - lo) * 90 }')"
    chart+="<div class=\"bar\"><div class=\"bar-fill\" style=\"height:${pct}%\" title=\"${hh}:00 · ${temps[$h]} °C\"></div><span class=\"bar-label\">${hh}</span></div>"$'\n'
    rows+="<tr><td>${hh}:00</td><td>${temps[$h]}</td><td>${humid[$h]}</td><td>${precip[$h]}</td><td>${wind[$h]}</td></tr>"$'\n'
done

declare -A BLOCKS=(
    [TEMP_CHART]="${chart%$'\n'}"
    [HOURLY_TABLE]="${rows%$'\n'}"
    [STATUS_CODES]='<tr><td>200</td><td>154</td></tr>
<tr><td>304</td><td>12</td></tr>
<tr><td>404</td><td>14</td></tr>'
    # Path dari access log WAJIB di-escape HTML. Baris ke-4 contoh percobaan XSS yang sudah aman.
    [TOP_PATHS]='<tr><td><code>/</code></td><td>120</td></tr>
<tr><td><code>/style.css</code></td><td>40</td></tr>
<tr><td><code>/datasets/2026-12-08/weather_hourly.csv</code></td><td>9</td></tr>
<tr><td><code>/search?q=&lt;script&gt;alert(1)&lt;/script&gt;</code></td><td>3</td></tr>
<tr><td><code>/favicon.ico</code></td><td>2</td></tr>'
    # Satu <li> per tanggal, tanggal terbaru di atas.
    [DATASET_LINKS]='<li><span class="dataset-date">2026-12-08</span> <a href="datasets/2026-12-08/weather_hourly.csv" download>weather_hourly.csv</a> <a href="datasets/2026-12-08/weather_summary.csv" download>weather_summary.csv</a> <a href="datasets/2026-12-08/access_summary.csv" download>access_summary.csv</a></li>
<li><span class="dataset-date">2026-12-07</span> <a href="datasets/2026-12-07/weather_hourly.csv" download>weather_hourly.csv</a> <a href="datasets/2026-12-07/weather_summary.csv" download>weather_summary.csv</a> <a href="datasets/2026-12-07/access_summary.csv" download>access_summary.csv</a></li>'
)

# ── Render ──────────────────────────────────────────────────────────────
html="$(< "$TEMPLATE")"

# Ganti placeholder. Pengganti dikutip ("...") agar karakter & tidak diartikan khusus oleh bash 5.2.
for key in "${!VALUES[@]}"; do
    html="${html//"{{$key}}"/"${VALUES[$key]}"}"
done

# Ganti baris penanda blok.
out_tmp="$(mktemp "$OUT_DIR/index.html.XXXXXX")"
trap 'rm -f "$out_tmp"' EXIT
unknown=0
while IFS= read -r line; do
    if [[ "$line" =~ \<!--\ BLOCK:([A-Z_]+)\ --\> ]]; then
        name="${BASH_REMATCH[1]}"
        if [[ -n "${BLOCKS[$name]+ada}" ]]; then
            printf '%s\n' "${BLOCKS[$name]}"
        else
            echo "preview: blok tidak dikenal: $name" >&2
            unknown=1
        fi
    else
        printf '%s\n' "$line"
    fi
done <<< "$html" > "$out_tmp"

chmod 644 "$out_tmp"
mv -f "$out_tmp" "$OUT_DIR/index.html"
cp "$REPO_DIR/web/style.css" "$OUT_DIR/style.css"

# ── Cek: tidak boleh ada placeholder/penanda yang tersisa ───────────────
leftover="$(grep -nE '\{\{[A-Z_]+\}\}|BLOCK:' "$OUT_DIR/index.html" || true)"
if [[ -n "$leftover" || "$unknown" -ne 0 ]]; then
    echo "preview: GAGAL, masih ada yang belum terisi:" >&2
    [[ -n "$leftover" ]] && echo "$leftover" >&2
    exit 1
fi
echo "preview: OK -> $OUT_DIR/index.html"
WF_EOF
chmod +x tests/preview_template.sh
./tests/preview_template.sh
```
**Diharapkan:** `preview: OK -> /home/favian/weatherflow/tmp/preview/index.html`.

**Penjelasan desain:**

| Keputusan | Alasan |
|---|---|
| Tanpa JavaScript | Sesuai K7: halaman statis yang di-generate Bash. Grafik batang dibuat dengan CSS (`height:NN%`) |
| Warna badge dari atribut `data-status="{{RUN_STATUS}}"` | Render cukup mengganti teks. Tidak perlu logika tambahan untuk memilih kelas CSS. CSS memilih warna dengan selektor `[data-status="OK"]` |
| Penanda blok sendirian di barisnya, tanpa indentasi | Render mengganti **seluruh baris**. Aturan ini membuat pencocokan baris sederhana dan pasti |
| `<meta http-equiv="refresh" content="300">` | Halaman memuat ulang tiap 5 menit tanpa JavaScript |
| Atribusi Open-Meteo + CC BY 4.0 di footer | Syarat lisensi data Open-Meteo |
| Path di contoh `TOP_PATHS` sudah di-escape (`&lt;script&gt;`) | Contoh nyata pencegahan XSS. Nilai dari access log bisa dikirim siapa saja, jadi wajib di-escape (§6.10) |

---

## Langkah 2 — Cek tampilan di VM integrasi

**2.1 Salin preview ke web root:**
```bash
sudo mkdir -p /var/www/html/preview
sudo cp tmp/preview/index.html tmp/preview/style.css /var/www/html/preview/
```

**2.2 Buka dari Windows:** `http://192.168.26.10/preview/`

**Periksa:**
- [ ] 6 kartu ringkasan cuaca tampil dengan satuan.
- [ ] Grafik 24 batang, tertinggi di jam 12, label jam `00`–`23` di bawah batang.
- [ ] Tabel per jam berisi 24 baris.
- [ ] Baris path `/search?q=<script>alert(1)</script>` tampil sebagai **teks**, tidak ada pop-up.
- [ ] Badge `OK` berwarna hijau di header dan panel kesehatan.
- [ ] Footer memuat atribusi Open-Meteo dan CC BY 4.0.
- [ ] Tampilan tetap rapi jika jendela browser dipersempit (mode HP).

**2.3 Hapus preview dari web root** setelah selesai:
```bash
sudo rm -r /var/www/html/preview
```
> **PERHATIAN:** Jangan biarkan folder `preview/` di web root. Mulai H4, `/var/www/html` dikelola pipeline.

---

## Langkah 3 — Commit, push, dan PR

```bash
git status            # 3 file baru; tmp/ TIDAK boleh muncul
git add web/template.html web/style.css
git commit -m "feat(web): template dashboard dan stylesheet"
git add tests/preview_template.sh
git commit -m "test(web): preview template dengan data contoh"
git push -u origin feature/do-dashboard-template
```
Buat PR: base **`dev`**, judul `feat(web): template dashboard, stylesheet, dan preview`, reviewer **Marvin**. Lampirkan screenshot preview di deskripsi.

---

## Langkah 4 — Review dan merge PR Kia

Lakukan di **VM integrasi**. Dengan begitu kamu juga membuktikan script Kia jalan di mesin demo.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/de-ingest-weather
./scripts/check_network.sh 2>/dev/null; echo "exit=$?"
API_HOST=offline.invalid ./scripts/check_network.sh 2>/dev/null; echo "exit=$?"
./scripts/fetch_weather.sh; echo "exit=$?"
RUN_DATE=2031-01-01 ./scripts/fetch_weather.sh; echo "exit=$?"
jq -e '.hourly.time | length == 24' sample/weather_fallback.json
find data -name '*.tmp'
```

**Daftar periksa:**
- [ ] `check_network.sh` → `HASIL: ONLINE`, `exit=0`; dengan host salah → `exit=3`.
- [ ] `fetch_weather.sh` → `exit=0` dan mencetak path file; tanggal 2031 → `exit=4`.
- [ ] `sample/weather_fallback.json` → `true`.
- [ ] `find` tidak menampilkan apa pun (tidak ada file `.tmp` tertinggal).
- [ ] Kedua script memakai `source …/weatherflow.conf` dan `source …/lib/common.sh`, tanpa path yang ditulis langsung.
- [ ] `git ls-files -s scripts/*.sh` menampilkan mode `100755`.

Jika semua tercentang: **Approve** → **Merge pull request**. Lalu `git switch dev && git pull origin dev`.

---

## Langkah 5 — Pemantauan akhir hari (sebelum 21.00)

1. Pastikan 3 PR H2 sudah di-merge ke `dev`:
   ```bash
   gh pr list --repo favianzd/mp-wsoj --state merged --limit 5
   ```
2. Pastikan `dev` lengkap:
   ```bash
   git switch dev && git pull origin dev
   ls config/weatherflow.conf scripts/lib/common.sh scripts/check_network.sh scripts/fetch_weather.sh web/template.html web/style.css
   ```
3. Kumpulkan laporan harian dari grup. Kirim hasilnya ke Claude Code untuk:
   - memperbarui status di `docs/plan/RENCANA_KERJA.md` §3;
   - membuat panduan H3 berdasarkan hasil H2.

> **CATATAN:** Panduan H3 ditulis setelah hasil H2 masuk. Jika ada masalah di H2, panduan H3 bisa langsung menyesuaikan.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `common.sh: PERINGATAN: /opt/weatherflow/logs tidak bisa ditulis` dan `tidak bisa membuat folder /opt/weatherflow/...` (exit 5) | `WF_HOME` belum di-set | Jalankan blok **Mode pengembangan** di Langkah 0, lalu ulangi perintah |
| `find: 'data': No such file or directory` | Belum ada run yang berhasil menulis `data/` | Sama seperti baris di atas |
| `preview: GAGAL, masih ada yang belum terisi` | Ada placeholder baru di template tanpa nilai contoh | Tambahkan nilai ke `VALUES` di `preview_template.sh`, atau perbaiki salah ketik nama placeholder |
| `preview: blok tidak dikenal: NAMA` | Penanda blok salah ketik | Samakan dengan daftar blok di ARCHITECTURE.md §6.10 |
| Halaman tampil tanpa gaya | `style.css` tidak ikut tersalin | Ulangi Langkah 2.1 |
| `403 Forbidden` di `/preview/` | Permission file | `sudo chmod 644 /var/www/html/preview/*` |
| Tidak bisa merge PR: "Review required" | Belum ada approval | Minta reviewer menekan **Approve** dulu |

## Checklist akhir H2

- [ ] PR rencana kerja di-merge.
- [ ] Preview diperiksa di `http://192.168.26.10/preview/`, lalu dihapus.
- [ ] PR `feature/do-dashboard-template` dibuat, reviewer Marvin.
- [ ] PR Kia di-review dan di-merge.
- [ ] Ketiga PR H2 ada di `dev`.
- [ ] Laporan harian terkumpul; panduan H3 diminta.
