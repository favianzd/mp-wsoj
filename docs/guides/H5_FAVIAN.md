# H5 — Favian (DevOps Engineer)

**Tanggal:** 11–12 Desember 2026 (sesi kedua, setelah H4) · **Waktu:** ±2,5 jam (dibagi 4 bagian) · **Branch:** `feature/do-css-aksen`
**Reviewer PR-mu:** Marvin · **Kamu me-review:** PR Kia (`feature/de-test-data`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| Hasil | Bukti |
|---|---|
| Perubahan tampilan lewat `main` → dashboard berubah otomatis | 📸 S16 (2 gambar, R18) |
| Uji end-to-end 17 langkah (roadmap fase 8) di VM integrasi | Tabel Bagian C, diisi hasilnya |
| Unduh CSV dari dashboard | 📸 S22 (R28) |
| VM integrasi tetap berjalan setelah reboot | Bagian C, uji 18 |

**Target E2E tercapai** jika semua baris tabel Bagian C bernilai ✅.

| Bagian | Kapan | Perkiraan waktu |
|---|---|---|
| A. Screenshot "sebelum" + PR CSS | **Paling awal**, sebelum ada perubahan tampilan | 20 menit |
| B. Review PR Kia | Setelah Kia membuat PR | 20 menit |
| C. Rilis H5 + 📸 S16 "sesudah" + uji E2E | Setelah PR CSS **dan** PR Kia di-merge ke `dev` | 80 menit |
| D. 📸 S22 + laporan | Akhir sesi | 20 menit |

**Screenshot:** simpan di Google Drive tim, folder `Laporan WeatherFlow/Screenshot Laporan/`, dengan nama file yang tertulis di setiap tanda 📸.

---

## Bagian A — Screenshot "sebelum" dan PR CSS

**A1. Ambil screenshot "sebelum" sekarang.** Buka `http://192.168.26.10` di Windows, tekan `Ctrl+F5`. Pastikan grafik suhu dan header terlihat.

> 📸 **S16 (gambar 1) — "sebelum".** Isi: dashboard dengan batang grafik **biru**. Nama file: `S16_favian_css_sebelum.png`.

**A2. Ubah warna aksen di branch baru:**
```bash
cd ~/weatherflow
git switch dev && git pull origin dev
git switch -c feature/do-css-aksen
sed -i -e 's/--accent: #2563eb;/--accent: #0f766e;/' \
       -e 's/#60a5fa, var(--accent)/#2dd4bf, var(--accent)/' web/style.css
git diff --stat
./tests/preview_template.sh
```
**Diharapkan:** `web/style.css | 4 ++--` dan `preview: OK -> …/tmp/preview/index.html`.

| Baris | Sebelum | Sesudah | Terlihat di |
|---|---|---|---|
| `--accent` | `#2563eb` (biru) | `#0f766e` (teal) | Batang grafik bagian bawah, tautan |
| Awal gradien `.bar-fill` | `#60a5fa` | `#2dd4bf` | Batang grafik bagian atas |

**A3. Commit, push, PR:**
```bash
git commit -am "style(web): warna aksen teal untuk grafik dan tautan"
git push -u origin feature/do-css-aksen
```
Buat PR: base **`dev`**, judul `style(web): warna aksen teal`, reviewer **Marvin**. Deskripsi: "Perubahan kecil untuk bukti auto-deploy R18 (📸 S16). Template tidak berubah."

> **CATATAN:** Perubahan ini sengaja kecil. Redesign lengkap (jika ada) dikerjakan saat audit akhir 12 Des, lewat alur PR → rilis yang sama.

---

## Bagian B — Review PR Kia (`feature/de-test-data`)

PR ini berisi satu file baru: `tests/test_data.sh`. Uji di mode pengembangan.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/de-test-data
./scripts/run_pipeline.sh 2>/dev/null | tail -1
./tests/test_data.sh; echo "exit=$?"

# Uji perusakan: satu angka salah harus terdeteksi
S="data/clean/$(date +%F)/weather_summary.csv"
cp "$S" /tmp/summary.bak
awk -F, -v OFS=, 'NR == 2 { $3 = $3 + 1 } 1' /tmp/summary.bak > "$S"
./tests/test_data.sh | grep -E 'GAGAL|Hasil'
cp /tmp/summary.bak "$S"

git ls-files -s tests/test_data.sh
```
**Diharapkan:** `STATUS=OK …`; `Hasil: 33 lulus, 0 gagal`, `exit=0`; lalu 3 baris `[GAGAL]` (`temp_max_c`, `datasets … identik`, `suhu maksimum di dashboard`) dan `Hasil: 30 lulus, 3 gagal`; terakhir `100755 … tests/test_data.sh`.

**Daftar periksa:**
- [ ] Hasil di atas sesuai.
- [ ] Deskripsi PR memuat output uji Kia (33 lulus dan uji perusakan).
- [ ] Hanya 1 file berubah.

Jika semua tercentang: **Approve** → **Merge pull request**. Lalu `git switch dev && git pull origin dev`.

---

## Bagian C — Rilis H5, 📸 S16 "sesudah", dan uji end-to-end

Mulai setelah PR CSS dan PR Kia sudah di-merge ke `dev`.

### C1. Rilis ketiga dan auto-deploy

Buat PR `dev` → `main` dengan judul `release: H5 (uji data, warna aksen, panduan H5)` dan reviewer **Marvin** (merge dengan **Create a merge commit**). Setelah di-merge:
```bash
cd /opt/weatherflow
sudo -u weatherflow git pull origin main
sudo tail -1 logs/deploy.log
```
**Diharapkan:** `Fast-forward` dengan `tests/test_data.sh` dan `web/style.css`, lalu `post-merge: branch 'main' diperbarui, menjalankan scripts/deploy.sh`, `style.css disalin ke /var/www/html`, run pipeline, dan `deploy OK`. Baris `deploy.log`: `… branch=main status=OK pipeline=exit0 …`.

Buka `http://192.168.26.10` di Windows, tekan `Ctrl+F5`.

> 📸 **S16 (gambar 2) — "sesudah".** Isi: dashboard yang sama dengan batang grafik **teal**, dan waktu `Diperbarui` = waktu deploy. Nama file: `S16_favian_css_sesudah.png`. Di laporan, letakkan berdampingan dengan gambar 1 dan baris `deploy.log`.

### C2. Uji end-to-end (roadmap fase 8)

Jalankan di VM integrasi, di `/opt/weatherflow`. Isi kolom **Hasil** dengan ✅ atau ❌ (sertakan output jika ❌). Jangan jalankan uji di menit 58–02, karena ada run cron.

```bash
cd /opt/weatherflow
D="$(date +%F)"
```

| # | Uji (fase 8) | Perintah | Diharapkan | Ketentuan | Hasil |
|---|---|---|---|---|---|
| 1 | Konektivitas jaringan | `sudo -u weatherflow ./scripts/check_network.sh 2>/dev/null \| tail -1` | `HASIL: ONLINE` | R01 | |
| 2–6 | API, access log, cleaning, CSV, statistik | `sudo -u weatherflow ./scripts/run_pipeline.sh 2>/dev/null \| tail -1` lalu `sudo -u weatherflow ./tests/test_data.sh \| tail -1` | `STATUS=OK …`; `Hasil: 33 lulus, 0 gagal` | R02–R07, R27 | |
| 7 | Penyimpanan per tanggal | `sudo find data -maxdepth 2 \| sort` | `raw/`, `clean/` berisi folder `YYYY-MM-DD`; `archive/` ada | R08, R25 | |
| 8 | Otomatisasi terjadwal | `sudo journalctl -u cron --since today --no-pager \| grep -c 'CMD (/opt/weatherflow/scripts/run_pipeline.sh'` | Angka ≥ 1 | R09 | |
| 9 | Log eksekusi (sukses **dan** gagal) | `sudo -u weatherflow env WF_APACHE_LOG=/tidak/ada.log ./scripts/run_pipeline.sh 2>/dev/null \| tail -1`, lalu `sudo grep -E '=== selesai' logs/pipeline.log \| tail -3` | `STATUS=FAIL … FAILED_STEP=fetch_access_log`; log memuat run `OK` dan `FAIL` | R10, R29 | |
| 10 | Monitoring sumber daya | `sudo tail -2 logs/resource.log` | Baris `start` dan `end` dengan kolom terisi | R11 | |
| 11 | Permission | `./scripts/run_pipeline.sh; ls data` (sebagai `favian`) | 2× `Permission denied` | R12 | |
| 12 | Backup dan restore | `sudo -H -u weatherflow ./scripts/backup.sh 2>/dev/null` lalu `sudo -H -u weatherflow ./scripts/restore.sh 2>/dev/null` | `BACKUP_STATUS=OK …`; `DIFF clean: IDENTIK`, `DIFF archive: IDENTIK` | R13, R26 | |
| 13 | Portal Apache | `curl -s -o /dev/null -w '%{http_code}\n' http://192.168.26.10/` dan `…/datasets/` | `200`, lalu `403` (daftar folder dimatikan, `Options -Indexes`) | R14 | |
| 14 | Data dashboard | Bagian 4 output `test_data.sh` (uji 2–6) | Semua `[LULUS]` | R15, R27, R28 | |
| 15 | Operasi Git | `git log --graph --oneline -8 origin/main` (di `~/weatherflow`) | Merge rilis H5 di atas | R16 | |
| 16 | Git hook | Output C1 | `post-merge: branch 'main' diperbarui …` | R17 | |
| 17 | Deploy otomatis | `sudo tail -2 logs/deploy.log` + 📸 S16 | Deploy H4 dan H5, keduanya `branch=main status=OK`; tampilan berubah | R18 | |
| 18 | Tahan reboot (tambahan) | `sudo reboot`, login lagi, lalu `systemctl is-active apache2 cron ssh` dan `curl -s -o /dev/null -w '%{http_code}\n' http://localhost/` | `active` ×3, `200` | Demo bisa diulang | |

**Setelah uji 9 dan 12, kembalikan kondisi normal:**
```bash
sudo -u weatherflow ./scripts/run_pipeline.sh 2>/dev/null | tail -1        # STATUS=OK …
sudo -u weatherflow sh -c 'rm -rf /opt/weatherflow/tmp/restore-*'
```

> **CATATAN:** Uji 9 sengaja membuat dashboard menampilkan `FAIL` selama beberapa menit. Ini bukti R29 di sistem produksi. Run normal berikutnya (manual di atas, atau cron di menit 0) mengembalikannya ke `OK`.

**Contoh jawaban Q&A — "Bagaimana kalian menguji sistem secara keseluruhan?"** Kami menjalankan 17 langkah uji end-to-end dari roadmap di VM integrasi, sebagai user `weatherflow`, pada sistem yang di-deploy dari `main`. Kebenaran data diuji otomatis oleh `tests/test_data.sh` (33 pemeriksaan), fungsi dasar oleh `tests/test_common.sh` (19 pemeriksaan). Kondisi gagal juga diuji: API mati (DEGRADED), access log hilang (FAIL), data hilang (restore), dan reboot.

---

## Bagian D — 📸 S22 dan laporan

**D1. Unduh CSV dari dashboard.** Di browser Windows, buka `http://192.168.26.10`, gulir ke **Unduh dataset (CSV)**, klik `weather_hourly.csv` tanggal hari ini. Buka file hasil unduhan dengan Notepad.

> 📸 **S22 — Screenshot wajib (R28).** Isi: bagian "Unduh dataset" di dashboard dan isi file CSV yang terunduh (header + beberapa baris), boleh 2 gambar. Nama file: `S22_favian_unduh_csv.png`.

**D2. Kirim ke Claude Code:**
1. Tabel Bagian C dengan kolom **Hasil** terisi.
2. Laporan harian ketiga anggota.
3. Daftar screenshot yang sudah ada (target: S01–S22, kecuali yang dijadwalkan nanti).

Claude Code lalu memperbarui `REQUIREMENT_CHECKLIST.md` (status ✅ berdasarkan bukti) dan menyiapkan file handoff untuk audit akhir.

> **CATATAN:** Tag `v1.0.0` dan 📸 S23 (`git tag -n` + halaman Tags) **belum** dibuat hari ini. Tag itu dipasang setelah audit akhir dan redesign (12 Des), supaya `v1.0.0` menandai versi yang dipakai saat demo.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| `git pull` → `Already up to date.` | PR rilis H5 belum di-merge | Cek PR di GitHub; tunggu Marvin |
| Tampilan tidak berubah setelah deploy | Cache browser | `Ctrl+F5`; cek `curl -s http://192.168.26.10/style.css \| grep accent:` |
| `test_data.sh`: `Permission denied` | Dijalankan sebagai `favian` | `sudo -u weatherflow ./tests/test_data.sh` |
| `pipeline lain masih berjalan` | Bertabrakan dengan run cron | Tunggu 1 menit, ulangi |
| Uji 13 `/datasets/` → `200` | Virtual host K22 tidak aktif | `sudo apache2ctl -S`; lihat FASE2 Langkah 6c |
| Uji 18: `cron` atau `apache2` tidak `active` | Service tidak di-enable saat boot | `sudo systemctl enable --now <service>` |

## Checklist akhir H5

- [ ] 📸 S16 (sebelum dan sesudah) tersimpan.
- [ ] PR Kia di-review dan di-merge.
- [ ] Rilis H5 di-merge dengan merge commit; `git pull` memicu deploy.
- [ ] Tabel uji E2E terisi; semua ✅ atau kendalanya dicatat.
- [ ] Kondisi normal dikembalikan (`STATUS=OK`, folder restore dihapus).
- [ ] 📸 S22 tersimpan.
- [ ] Tabel hasil, laporan anggota, dan daftar screenshot dikirim ke Claude Code.
