# Rencana Kerja H2–H8 — WeatherFlow

Disetujui: 7 Desember 2026 · Pemilik dokumen: Favian (DevOps Engineer)
Dasar: [`IMPLEMENTATION_ROADMAP.md`](../../IMPLEMENTATION_ROADMAP.md) (fase 3–9), kontrak [`ARCHITECTURE.md`](../architecture/ARCHITECTURE.md).

## 1. Latar belakang dan batasan

- Proyek dikerjakan di minggu UAS. Setiap anggota punya **±2 jam per hari**.
- Waktu coding: H2–H5 (8–11 Des) = **±8 jam per orang**.
- Target: sistem berjalan **end-to-end pada 11 Des** (H5). H6 dipakai untuk laporan dan gladi.
- Fase 2 (setup VM) sudah selesai di ketiga VM.

**Cara kerja (pendekatan A):**
1. Setiap anggota mendapat **panduan harian** berisi kode lengkap yang sudah diuji, penjelasan, output yang diharapkan, verifikasi, dan bahan Q&A.
2. Anggota memasang kode di VM sendiri, menjalankan uji, memahami isinya, lalu commit dan membuat PR dari branch sendiri.
3. Kontribusi setiap anggota tercatat di riwayat Git (commit dan PR atas nama sendiri).
4. Panduan hari berikutnya ditulis **setelah** hasil hari ini masuk, supaya kesalahan tidak terbawa.

---

## 2. Aturan kerja

| Aturan | Isi |
|---|---|
| Sesi | ±2 jam per orang per hari. Satu PR per orang per hari |
| Branch | `feature/<role>-<topik>` dari `dev` terbaru (lihat panduan harian) |
| Pasangan review | PR **Marvin** → di-review **Kia**. PR **Kia** → di-review **Favian**. PR **Favian** → di-review **Marvin** |
| Merge | **Reviewer** yang meng-approve langsung menekan **Merge**. Pembuat PR tidak perlu menunggu |
| Batas review | Semua PR hari itu di-review **sebelum 21.00** |
| Urutan sesi H2 | Marvin mulai paling awal (Kia membutuhkan `common.sh`) |
| Jika macet > 20 menit | Kirim pesan ke grup berisi: perintah, output lengkap, langkah panduan |
| Laporan harian | Kirim ke grup setelah sesi selesai (format §4) |
| Perubahan kontrak | Tidak mengubah format file/CSV/placeholder tanpa kesepakatan. Lihat ARCHITECTURE.md |

**Perubahan kepemilikan (K23, 7 Des):** `archive_old_data.sh` pindah dari Kia ke **Marvin**. Arsip adalah perawatan penyimpanan dan dekat dengan backup. Kia tetap memegang 7 script.

---

## 3. Jadwal

| Hari | Marvin (SA) | Kia (DE) | Favian (DO) | Tanda selesai hari ini |
|---|---|---|---|---|
| **H2** Sel 8 Des | `config/weatherflow.conf`, `lib/common.sh`, `tests/test_common.sh` → PR (**mulai paling awal**). Review PR Favian | Review + merge PR Marvin. `check_network.sh`, `fetch_weather.sh`, `sample/weather_fallback.json` → PR | `web/template.html`, `web/style.css`, `tests/preview_template.sh` → PR. Review + merge PR Kia | 3 PR di `dev`; `test_common.sh` 19/19; fetch menghasilkan JSON 24 jam; preview tampil di VM integrasi |
| **H3** Rab 9 Des | `scripts/admin/setup_system.sh` (user, grup, permission, SSH backup), `archive_old_data.sh` | `fetch_access_log.sh`, `transform_weather.sh`, `transform_access_log.sh` (+ `sample/access_sample.log`) | `hooks/post-merge`, `scripts/deploy.sh` | 3 CSV terbentuk sesuai §6.5–§6.7; setup_system lolos uji permission; post-merge terpicu di `main` |
| **H4** Jum 11 Des (sesi 1) | `backup.sh`, `restore.sh`, `config/weatherflow.cron` | `render_dashboard.sh`, `run_pipeline.sh` | 2 PR rilis `dev` → `main`; `setup_system.sh` di VM integrasi; auto-deploy asli lewat `git pull`; pasang cron; tag `v0.2.0`–`v0.5.0` | Dashboard asli tampil di `http://192.168.26.10`; backup + restore `diff -r` cocok |
| **H5** Jum 11 Des (sesi 2, setelah H4) | VM-nya jadi replika VM integrasi: cron jalan sendiri, `resource.log`, audit permission, latihan pemulihan backup | `tests/test_data.sh` (hitung ulang semua angka), struktur folder, dashboard DEGRADED/FAIL | PR CSS → rilis → tampilan berubah (S16), uji E2E 17 langkah + reboot di VM integrasi | **Target E2E tercapai.** H5 juga buffer untuk komponen yang terlambat |
| **H6** Sab 12 Des | Bagian laporan SA + screenshot | Bagian laporan DE + screenshot | Gabung laporan, slide, [skenario presentasi & demo 5 menit](../guides/PRESENTASI_DEMO.md), gladi | Draf laporan dan slide lengkap; gladi demo sekali |
| **H7** Min 13 Des | Latihan Q&A bagian sendiri | Latihan Q&A bagian sendiri | **Kumpul laporan** (R21); **code freeze** — tidak ada merge | Laporan terkumpul |
| **H8** Sen 14 Des | Presentasi 08.00 (10 menit presentasi, 5 menit demo, 5 menit Q&A) | | | |

**Perubahan jadwal (10 Des):** tanggal 10 Des penuh ujian, jadi tim sepakat mengerjakan **H4 dan H5 berurutan pada Jumat 11 Des**. Target E2E tetap 11 Des. Akibatnya:
- Review PR H4 dilakukan **segera** setelah PR dibuat, bukan menunggu 21.00, karena H5 dimulai setelah semua PR H4 di-merge dan auto-deploy di VM integrasi selesai.
- Panduan H5 ditulis setelah laporan H4 masuk di hari yang sama.
- Jika H5 tidak selesai pada 11 Des, sisanya dikerjakan pagi 12 Des sebelum penyusunan laporan (H6).

**Tag versi** (dibuat Favian, ARCHITECTURE.md §8.1): dibuat di H4 setelah PR `dev` → `main` di-merge. Setiap tag dipasang pada merge commit milestone-nya, yang sudah menjadi bagian riwayat `main`: `v0.2.0` (PR ingest H2), `v0.3.0` (PR transform + arsip H3), `v0.4.0` dan `v0.5.0` (PR H4). `v1.0.0` dipasang **setelah audit akhir dan redesign (12 Des)**, bukan langsung setelah E2E, supaya menandai versi yang dipakai saat demo (disetujui 11 Des, K27).

### Status harian

| Hari | Marvin | Kia | Favian |
|---|---|---|---|
| H2 | ✅ PR #4: `test_common` 19/19 | ✅ PR #6: ingest + fallback (24 jam, 8 Des) | ✅ PR #5: preview OK; review PR #6 diuji ulang di VM integrasi (fetch exit 0, tanggal 2031 exit 4, tanpa `.tmp`) |
| H3 | ✅ PR #10: `setup_system.sh` + arsip; 📸 S06–S08 | ✅ PR #11: access log + 3 CSV; 📸 S03–S05 | ✅ PR #9: `post-merge` + `deploy.sh`; 📸 S09 |
| H4 | ✅ PR #14: backup, restore, cron; 📸 S10–S12 | ✅ PR #15: `run_pipeline.sh` + `render_dashboard.sh`; 📸 S13 | ✅ Rilis #13 dan #16; `setup_system.sh` di VM integrasi; auto-deploy asli; cron; tag `v0.2.0`–`v0.5.0`; 📸 S14, S15, S17 |
| H5 | ✅ cron jalan sendiri (run 22:00 dan 23:00), `resource.log`, audit mode dan pemilik (10/10 sesuai), latihan pemulihan dari backup; review PR #17, #18, #20; merge #17 dan rilis #20; 📸 S18, S19 | ✅ PR #19: `tests/test_data.sh` (33 lulus); 📸 S20, S21 | ✅ PR #18 (warna aksen), rilis #20, auto-deploy kedua, uji E2E 18/18 lulus; 📸 S16, S22 |
| H6 | ⬜ Bagian laporan SA + screenshot | ⬜ Bagian laporan DE + screenshot; 📸 S21 diambil ulang dengan tampilan baru (Favian sudah punya gambar `DEGRADED`) | ✅ Audit akhir #23 (17 temuan, 0 kritis); nama final K2 #24; `TROUBLESHOOTING.md` #25; redesign UI #26; panduan presentasi #27; rilis #28 → deploy VM `status=OK`; uji ulang `test_data` 33/33 (api dan fallback), `test_common` 19/19, backup + restore IDENTIK, render tanpa `data/clean` exit 0; tag `v1.0.0`; 📸 S23 |

---

## 4. Laporan harian (kirim ke grup)

```
[H2] <Nama>
Selesai : <file/langkah yang selesai>
Uji     : <hasil uji utama, contoh "test_common 19/19", "fetch exit 0">
PR      : <link PR> (status: menunggu review / merged)
Kendala : <kosong jika tidak ada; jika ada, sertakan perintah + output>
```

Favian mengirim rangkuman ketiga laporan ke Claude Code. Rangkuman itu dipakai untuk memperbarui status §3 dan membuat panduan hari berikutnya.

---

## 5. Ketergantungan antar komponen

```
H2  weatherflow.conf + common.sh (Marvin) ──► semua script berikutnya
H2  template.html (Favian) ─────────────────► H4 render_dashboard.sh (Kia)
H2  fetch_weather.sh (Kia) ─────────────────► H3 transform_weather.sh (Kia)
H3  setup_system.sh (Marvin) ───────────────► H4 /opt/weatherflow di VM integrasi (Favian)
H3  deploy.sh + post-merge (Favian) ────────► H4 PR dev → main memicu deploy
H3  transform_*.sh (Kia) ───────────────────► H4 render_dashboard.sh, backup.sh
H4  run_pipeline.sh (Kia) ──────────────────► H4 weatherflow.cron (Marvin), H5 uji E2E
```

---

## 6. Risiko dan antisipasi

| Risiko | Dampak | Antisipasi |
|---|---|---|
| Satu anggota tidak bisa sesi karena ujian | Komponen hari itu mundur | H5 adalah buffer. Kabari grup sehari sebelumnya |
| `common.sh` terlambat di H2 | Kia tidak bisa menguji script | Marvin mulai paling awal. Jika Marvin terlambat, Kia membaca panduan dan menunggu; Kia **tidak** membuat versi `common.sh` sendiri |
| PR tertahan menunggu review | Hari berikutnya mulai dari `dev` yang belum lengkap | Batas review 21.00. Reviewer langsung merge |
| API Open-Meteo mati saat demo | Dashboard kosong | `sample/weather_fallback.json` (H2) + logika fallback di `run_pipeline.sh` (H4). Demo offline bisa dipicu dengan `API_HOST=offline.invalid` |
| Konflik merge | Waktu habis untuk konflik | Satu file hanya diubah pemiliknya (ARCHITECTURE.md §3) |
| Anggota menempel kode tanpa memahami | Tidak bisa menjawab Q&A | Setiap panduan punya bagian penjelasan dan contoh jawaban Q&A. Bacakan bagian itu saat H7 |

---

## 7. Panduan harian

| Hari | Marvin | Kia | Favian |
|---|---|---|---|
| H2 | [H2_MARVIN.md](../guides/H2_MARVIN.md) | [H2_KIA.md](../guides/H2_KIA.md) | [H2_FAVIAN.md](../guides/H2_FAVIAN.md) |
| H3 | [H3_MARVIN.md](../guides/H3_MARVIN.md) | [H3_KIA.md](../guides/H3_KIA.md) | [H3_FAVIAN.md](../guides/H3_FAVIAN.md) |
| H4 | [H4_MARVIN.md](../guides/H4_MARVIN.md) | [H4_KIA.md](../guides/H4_KIA.md) | [H4_FAVIAN.md](../guides/H4_FAVIAN.md) |
| H5 | [H5_MARVIN.md](../guides/H5_MARVIN.md) | [H5_KIA.md](../guides/H5_KIA.md) | [H5_FAVIAN.md](../guides/H5_FAVIAN.md) |

**Catatan H2 (8 Des):** isi `dev` setelah PR #3–#6 sama persis dengan file yang diuji. Panduan H2_FAVIAN tidak memuat langkah mode pengembangan (`WF_HOME`), sehingga `fetch_weather.sh` di VM Favian gagal dengan exit 5. Panduan sudah diperbaiki dan uji ulang lolos (8 Des 22.12). Panduan berikutnya selalu memuat pengecekan `WF_HOME`.

**Catatan H3 (10 Des):** isi `dev` setelah PR #8–#11 sama persis dengan file yang diuji, dan mode file benar (`100755`, `lib/common.sh` `100644`). Tidak ada kendala dari ketiga anggota. Mulai H4, script baru diuji ujung ke ujung: `run_pipeline.sh` (OK, fallback `DEGRADED`, FAIL di `fetch_access_log`, lock), lalu `backup.sh` dan `restore.sh` (sukses, kunci salah, tujuan ditolak).

**Catatan H4 (11 Des):** `main` = `dev` setelah rilis #16; semua 21 file kode sama persis dengan file yang diuji. Dua temuan saat pelaksanaan, sudah diperbaiki di panduan: (1) folder `preview` hasil `cp -r` bermode `750` sehingga Apache menjawab 403 → perintah salin kini diakhiri `chmod -R a+rX`; (2) `git log --graph -30` terlalu panjang untuk 📸 S17 → `-16`. Langkah C1 (PR rilis kedua) sempat terlewat, sehingga `git pull` di `/opt` menjawab `Already up to date.`; ini perilaku yang benar karena hook hanya berjalan saat ada merge.

---

## 8. Screenshot wajib untuk laporan

Dosen mewajibkan "Dokumentasi hasil (langkah kerja dan koding)" (R20), tanpa jumlah screenshot tertentu. Daftar ini berisi **23 screenshot** (sekitar 25 gambar). Setiap screenshot membuktikan minimal satu ketentuan dosen. Di panduan harian, setiap screenshot ditandai **📸 Sxx**.

**Aturan:**
1. Satu gambar memuat **perintah dan output-nya**. Perbesar font terminal dan potong bagian yang tidak perlu.
2. Ambil **saat mengerjakan**, bukan di H6. Output seperti log cron jam tertentu sulit dibuat ulang.
3. Nama file: `Sxx_<nama>_<isi>.png`, misalnya `S03_kia_fetch_access_log.png`. Simpan di Google Drive tim, folder `Laporan WeatherFlow/Screenshot Laporan/` (satu folder, tanpa subfolder). Screenshot **tidak** disimpan di repo.
4. Jangan tampilkan isi kunci privat SSH, token, atau email.
5. Kode tidak di-screenshot. Di laporan, tampilkan potongan kode penting sebagai teks, dan rujuk kode lengkap ke repo GitHub.

| ID | Hari | Pemilik | Isi layar | Ketentuan |
|---|---|---|---|---|
| S01 | H2 | Kia | `check_network.sh` ONLINE (exit 0) dan OFFLINE dengan `API_HOST=offline.invalid` (exit 3) | R01 |
| S02 | H2 | Kia | `fetch_weather.sh` exit 0 + path JSON di `data/raw/<tanggal>/` | R03 |
| S03 | H3 | Kia | `fetch_access_log.sh` exit 0 + 3 baris log bertanggal hari ini | R04 |
| S04 | H3 | Kia | `weather_hourly.csv` (header + 3 baris), jumlah kolom `25 5`, `weather_summary.csv`, dan perhitungan manual awk | R05, R06, R07 |
| S05 | H3 | Kia | `access_summary.csv` + hasil manual `sort \| uniq -c` | R05, R07 |
| S06 | H3 | Marvin | `setup_system.sh` bagian verifikasi (SSH tanpa password, `id weatherflow`, `ls -ld`) | R12, R26 |
| S07 | H3 | Marvin | 4× `Permission denied` sebagai user biasa + `sudo -u weatherflow` berhasil | R12 |
| S08 | H3 | Marvin | Log arsip, folder lama hilang, isi `tar -tzf` | R25 |
| S09 | H3 | Favian | `pre-commit` menolak file `data/` (dipaksa `git add -f`) dan script ber-syntax error | R30 |
| S10 | H4 | Marvin | `backup.sh` lewat rsync tanpa prompt password + isi `backup.status` | R13, R26 |
| S11 | H4 | Marvin | `restore.sh` ke folder uji + `diff -r` tanpa perbedaan | R13 |
| S12 | H4 | Marvin | `sudo crontab -u weatherflow -l` | R09 |
| S13 | H4 | Kia | Output `run_pipeline.sh` (urutan network → fetch → transform → render) + `last_run.status` | R02, R10 |
| S14 | H4 | Favian | Dashboard satu halaman penuh dari browser Windows (`http://192.168.26.10`) | R14, R15, R27 |
| S15 | H4 | Favian | `git pull origin main` sebagai `weatherflow` → `post-merge` → `deploy.log` + run baru di `pipeline.log` | R17, R18 |
| S16 | H5 | Favian | Tampilan sebelum dan sesudah perubahan CSS lewat `main` (2 gambar). Dipindah dari H4 | R18 |
| S17 | H4 | Favian | `git log --graph --oneline` + daftar PR di GitHub | R16 |
| S18 | H5 | Marvin | `pipeline.log` berisi run dari cron di jam berurutan, tanpa dijalankan manual | R09, R10 |
| S19 | H5 | Marvin | `resource.log` (kolom dari `top` dan `ps`) | R11 |
| S20 | H5 | Kia | Struktur folder `data/raw`, `data/clean`, `data/archive` per tanggal | R08, R25 |
| S21 | H5 | Kia | Dashboard saat run gagal/fallback: panel kesehatan `DEGRADED` dan `FAIL` + tahap yang gagal (2 gambar) | R29 |
| S22 | H5 | Favian | Klik tautan unduh CSV di dashboard → file terbuka dan isinya benar (boleh 2 gambar) | R28 |
| S23 | 12 Des | Favian | `git tag -n` + halaman Tags di GitHub, setelah `v1.0.0` dipasang | R31 |

S01 dan S02 boleh memakai screenshot review H2 di VM integrasi (terminal Favian, 8 Des), karena isinya sama.
