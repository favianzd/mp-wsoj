# Rencana Redesign UI Dashboard — WeatherFlow

Status: **selesai 12 Des 2026** — PR #26, rilis #28, di-deploy dan diuji di VM integrasi (`test_data.sh` 33/33 mode `api` dan `fallback`, badge `DEGRADED`/`fallback` tampil benar), tag `v1.0.0`.
Pemilik: Favian (DevOps Engineer) — pemilik `web/template.html` dan `web/style.css`.

## 1. Tujuan

Membuat tampilan dashboard lebih modern dan rapi sesuai referensi, **tanpa** mengubah perilaku pipeline,
data, atau kontrak integrasi. Hasil redesign menjadi versi demo dan ditandai tag `v1.0.0` (K27).

## 2. Batasan yang tidak boleh dilanggar

| # | Batasan | Sumber | Akibat jika dilanggar |
|---|---|---|---|
| B1 | Tanpa JavaScript. Interaksi hanya CSS (`:hover`, `details/summary`, `:target`) | K7 | Melanggar keputusan "HTML di-generate Bash" |
| B2 | Semua placeholder `{{NAMA}}` di ARCHITECTURE.md §6.10 tetap dipakai, tidak ada placeholder baru | §6.10, `render_dashboard.sh` | Render berhenti: "placeholder tidak dikenal" |
| B3 | 5 penanda `<!-- BLOCK:NAMA -->` tetap ada, masing-masing di satu baris sendiri | §6.10 | Render berhenti: "blok tidak dikenal" / blok hilang |
| B4 | Kelas yang dibuat render tetap di-style: `.bar`, `.bar-fill`, `.bar-label`, `.dataset-list`, `.dataset-date`, `td code`, atribut `data-status` (OK/DEGRADED/FAIL/BELUM), `data-source` (api/fallback) | §6.10, `style.css` | Grafik/badge tampil polos |
| B5 | `tests/test_data.sh` tetap lulus: tepat 24 `class="bar"`, nilai `>TEMP_MAX<` dan `>TOTAL_REQUESTS<` langsung diapit tag | `test_data.sh` §4 | Uji 33/33 gagal |
| B6 | Hanya **satu** file CSS (`web/style.css`). Tanpa font/gambar eksternal (Google Fonts, CDN) | `deploy.sh` hanya menyalin `style.css`; demo harus jalan offline (§13 CLAUDE.md) | Font/ikon hilang saat demo offline |
| B7 | Atribusi Open-Meteo CC BY 4.0 tetap terlihat | Lisensi API | Pelanggaran lisensi |
| B8 | `<meta http-equiv="refresh" content="300">` dan `lang="id"` tetap | Template sekarang | Dashboard tidak memperbarui diri |
| B9 | Selesai, ter-deploy, dan di-tag **12 Des** (13 Des code freeze) | RENCANA_KERJA H7 | Tag `v1.0.0` mundur |

Ikon boleh dipakai jika berupa **SVG inline** di `template.html` atau emoji/karakter Unicode (tidak butuh file tambahan).

## 3. Inventaris komponen yang di-redesign

1. Header: judul, subtitle lokasi, badge status pipeline, waktu pembaruan.
2. Kartu ringkasan cuaca (6 kartu).
3. Grafik batang suhu per jam (24 batang, CSS saja).
4. Tabel data per jam (24 baris).
5. Kartu akses web (2 kartu) + tabel kode status HTTP + tabel top 5 path.
6. Panel kesehatan pipeline + panel server (`dl.facts`).
7. Daftar unduhan dataset CSV.
8. Footer atribusi.

## 4. Langkah kerja

| Langkah | Isi | Hasil | Cek |
|---|---|---|---|
| 1. Terima referensi | Favian mengirim screenshot/URL referensi | Daftar elemen yang diambil dari referensi | Favian setuju |
| 2. Design token | Ekstrak warna, tipografi (system font stack), radius, spacing, bayangan dari referensi → variabel `:root` | Blok `:root` baru | Kontras teks ≥ 4.5:1 |
| 3. Mockup | Ubah `style.css` (dan `template.html` bila perlu), lihat hasil dengan `tests/preview_template.sh` | `tmp/preview/index.html` | Favian setuju tampilan |
| 4. Uji kontrak | `bash tests/preview_template.sh` exit 0; cek B1–B8 dengan grep | Semua lulus | Output dicatat |
| 5. Uji di VM | PR `feature/do-redesign-ui` → `dev` → rilis `dev` → `main` → `sudo -u weatherflow git pull origin main` (deploy otomatis) → `tests/test_data.sh` | Dashboard baru di `http://192.168.26.10`, uji 33/33 | Screenshot sebelum/sesudah |
| 6. Uji tampilan | Lebar desktop 1366 px, proyektor 1024 px, HP 375 px; status OK, DEGRADED (fallback), FAIL | Tidak ada scroll horizontal, badge benar | Screenshot |
| 7. Tag | `v1.0.0` di merge commit rilis redesign | Tag di GitHub | 📸 S23 |

## 5. Risiko dan mitigasi

| Risiko | Mitigasi |
|---|---|
| Referensi memakai efek yang butuh JS (tab, chart interaktif) | Ganti dengan versi CSS (`details`, `:hover`, grafik batang CSS) |
| Perubahan template merusak render di VM | Uji dengan `preview_template.sh` dulu; render di VM dan `test_data.sh` sebelum tag |
| Redesign belum selesai 12 Des malam | Rilis bertahap: token warna + tipografi dulu (CSS saja), struktur template belakangan. Jika waktu habis, tag `v1.0.0` pada tampilan sekarang |
| Tampilan berubah saat proyektor beresolusi rendah | Uji lebar 1024 px di langkah 6 |

## 6. Keputusan

| # | Hal | Keputusan |
|---|---|---|
| D1 | Lingkup | `style.css` **dan** struktur `template.html` (urutan section, pembungkus, ikon SVG inline). Kontrak §6.10 tetap (12 Des) |
| D2 | Tema | Satu tema terang, tanpa mode gelap (12 Des). Tampilan di proyektor bisa diprediksi |
| D3 | Referensi | Diterima 12 Des: dashboard "Nature today" (kartu putih membulat, satu kartu kaca biru, angka besar + gauge, grafik lollipop, kartu dataset berwarna, cahaya gradien biru di latar) |
| D4 | Batas waktu | Merge, deploy, uji VM, dan tag `v1.0.0` selesai **12 Des malam**. 13 Des adalah code freeze (tidak ada merge) |

Ikut dikerjakan di PR redesign: temuan audit A15 (`.bar-fill:hover` masih biru `#1d4ed8`, `--accent-soft` tidak terpakai).
