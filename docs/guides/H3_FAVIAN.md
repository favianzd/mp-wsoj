# H3 — Favian (DevOps Engineer)

**Tanggal:** Rabu, 9 Desember 2026 · **Waktu:** ±2 jam · **Branch:** `feature/do-deploy-hook`
**Reviewer PR-mu:** Marvin · **Kamu me-review:** PR Kia (`feature/de-transform`)
Rencana lengkap: [`docs/plan/RENCANA_KERJA.md`](../plan/RENCANA_KERJA.md) · Daftar screenshot: §8 di dokumen yang sama

## Hasil akhir hari ini

| File | Isi |
|---|---|
| `scripts/deploy.sh` | Terapkan versi terbaru: permission script, salin `style.css`, jalankan ulang pipeline, catat ke `logs/deploy.log` (§8.3) |
| `hooks/post-merge` | Dijalankan Git setelah `git pull`. Memanggil `deploy.sh` hanya di branch `main` dan hanya sebagai user `weatherflow` (R17, R18) |

**Selesai jika:** uji hook dengan merge lokal berhasil, screenshot 📸 S09 tersimpan, PR dibuat, PR Kia di-review di VM integrasi, dan semua PR H3 sudah di-merge sebelum 21.00.

| Langkah | Perkiraan waktu |
|---|---|
| 0. Persiapan | 5 menit |
| 1. `deploy.sh` + `post-merge` | 15 menit |
| 2. Uji hook dengan merge lokal | 20 menit |
| 3. Screenshot hook `pre-commit` menolak commit | 10 menit |
| 4. Commit, push, PR | 10 menit |
| 5. Review PR Kia | 30 menit |
| 6. Pemantauan akhir hari | 15 menit |

---

## Langkah 0 — Persiapan

```bash
echo "$WF_HOME"                    # harus /home/favian/weatherflow
cd ~/weatherflow
git switch dev
git pull origin dev
git switch -c feature/do-deploy-hook
```
Beri user `favian` akses baca log Apache (dibutuhkan saat review PR Kia):
```bash
sudo usermod -aG adm favian
```
Keluar dari SSH, lalu masuk lagi. Cek: `id -nG | grep -w adm`.

---

## Langkah 1 — `scripts/deploy.sh` dan `hooks/post-merge`

```bash
cat > scripts/deploy.sh <<'WF_EOF'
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
WF_EOF
cat > hooks/post-merge <<'WF_EOF'
#!/usr/bin/env bash
# post-merge — dijalankan Git otomatis setelah merge berhasil, termasuk setelah `git pull`.
# Pemilik: Favian (DevOps Engineer). Kontrak: docs/architecture/ARCHITECTURE.md §8.2.
#
# Deploy hanya terjadi jika DUA syarat terpenuhi:
#   1. branch aktif = main            (override uji: WF_DEPLOY_BRANCH)
#   2. user = weatherflow (VM integrasi; override uji: WF_DEPLOY_USER)
# Di VM pengembangan anggota, hook ini hanya mencetak satu baris lalu selesai.
# Exit code hook ini tidak membatalkan merge (merge sudah terjadi sebelum hook jalan).
set -uo pipefail

deploy_branch="${WF_DEPLOY_BRANCH:-main}"
deploy_user="${WF_DEPLOY_USER:-weatherflow}"
branch="$(git rev-parse --abbrev-ref HEAD)"

if [[ "$branch" != "$deploy_branch" ]]; then
    echo "post-merge: branch '$branch' bukan '$deploy_branch', deploy dilewati"
    exit 0
fi
if [[ "$(id -un)" != "$deploy_user" ]]; then
    echo "post-merge: user '$(id -un)' bukan '$deploy_user', deploy dilewati"
    exit 0
fi

repo_dir="$(git rev-parse --show-toplevel)"
echo "post-merge: branch '$branch' diperbarui, menjalankan scripts/deploy.sh"
"$repo_dir/scripts/deploy.sh"
rc=$?
echo "post-merge: deploy selesai (exit $rc), lihat logs/deploy.log"
exit "$rc"
WF_EOF
chmod +x scripts/deploy.sh hooks/post-merge
```

**Alur deploy:**
```
git pull origin main  (sebagai weatherflow, di /opt/weatherflow)
   └─► Git menjalankan hooks/post-merge
         ├─ branch bukan main?         → cetak "dilewati", selesai
         ├─ user bukan weatherflow?    → cetak "dilewati", selesai
         └─► scripts/deploy.sh
               1. cek user dan lokasi repo
               2. chmod 700 (script) / 600 (lib)
               3. salin web/style.css → /var/www/html/style.css (atomik, 644)
               4. run_pipeline.sh (WF_LOCK_WAIT=120)  ← dibuat Kia di H4
               5. tulis satu baris ke logs/deploy.log
```

**Penjelasan keputusan:**

| Keputusan | Alasan |
|---|---|
| Syarat branch **dan** user ada di hook | Anggota lain juga memakai `core.hooksPath hooks`. Tanpa syarat ini, `git pull` di VM mereka akan mencoba deploy |
| `WF_DEPLOY_BRANCH` / `WF_DEPLOY_USER` | Hanya untuk uji. Di VM integrasi nilainya default (`main`, `weatherflow`) |
| Exit 2 jika user atau lokasi salah | Deploy manual oleh user yang salah berhenti dengan pesan jelas, bukan setengah jalan |
| `deploy.sh` tidak membuat `index.html` | Halaman dibuat `render_dashboard.sh` di dalam pipeline. Deploy cukup menjalankan ulang pipeline (K6) |
| `WF_LOCK_WAIT=120` | Jika cron sedang menjalankan pipeline, deploy menunggu maksimal 120 detik, tidak menjalankan dua pipeline sekaligus. Kontrak ini dipakai `run_pipeline.sh` (H4) |
| `deploy.log` satu baris per deploy | Bukti R17/R18: kapan, commit apa, hasilnya |

---

## Langkah 2 — Uji hook dengan merge lokal

Di VM pengembangan, kita meniru kondisi VM integrasi dengan dua variabel override. Branch uji hanya lokal dan tidak di-push.

```bash
# Siapkan dua branch uji
git add scripts/deploy.sh hooks/post-merge
git commit -m "feat(deploy): post-merge hook dan deploy.sh"
git switch -c uji-a
git commit --allow-empty -m "uji hook"
git switch -c uji-hook feature/do-deploy-hook

# Uji 1: kondisi normal di VM anggota → deploy dilewati
git merge --no-ff -m "uji 1" uji-a
git reset --hard feature/do-deploy-hook

# Uji 2: tiru VM integrasi → deploy berjalan
WF_DEPLOY_BRANCH=uji-hook WF_DEPLOY_USER="$USER" git merge --no-ff -m "uji 2" uji-a
tail -1 logs/deploy.log
ls -l tmp/www/style.css
```
**Diharapkan:**
```
post-merge: branch 'uji-hook' bukan 'main', deploy dilewati
...
post-merge: branch 'uji-hook' diperbarui, menjalankan scripts/deploy.sh
… [INFO] … [deploy] mulai deploy uji-hook@<commit>
… [INFO] … [deploy] permission script diterapkan (700/600)
… [INFO] … [deploy] style.css disalin ke /home/favian/weatherflow/tmp/www
… [WARN] … [deploy] run_pipeline.sh belum ada, tahap pipeline dilewati
… [INFO] … [deploy] deploy OK (<commit>, 0s) -> logs/deploy.log
post-merge: deploy selesai (exit 0), lihat logs/deploy.log
2026-12-09T… commit=<commit> branch=uji-hook status=OK pipeline=skip duration=0s
-rw-r--r-- 1 favian favian … tmp/www/style.css
```

**Uji 3: deploy manual oleh user yang salah:**
```bash
./scripts/deploy.sh; echo "exit=$?"
```
**Diharapkan:** `deploy harus dijalankan sebagai weatherflow (sekarang: favian)`, `exit=2`.

**Bersihkan:**
```bash
git switch feature/do-deploy-hook
git branch -D uji-a uji-hook
```

> **CATATAN:** Screenshot hook yang asli (R17, R18) diambil di H4, saat `git pull origin main` sebagai `weatherflow` di `/opt/weatherflow` (📸 S15). Uji hari ini hanya membuktikan logikanya.

---

## Langkah 3 — Bukti hook `pre-commit` menolak commit (R30)

Dosen mewajibkan `.gitignore` agar data mentah tidak ikut ter-commit. Hook `pre-commit` juga menolak jika seseorang memaksa (`git add -f`).

```bash
echo 'if [ ; then' > scripts/uji_rusak.sh
mkdir -p data/raw/2026-12-09 && echo '{}' > data/raw/2026-12-09/paksa.json
git check-ignore -v data/raw/2026-12-09/paksa.json
git add scripts/uji_rusak.sh
git add -f data/raw/2026-12-09/paksa.json
git commit -m "uji: commit yang harus ditolak"; echo "exit=$?"
```
**Diharapkan:**
```
.gitignore:3:data/	data/raw/2026-12-09/paksa.json
pre-commit: memeriksa 2 file...
  [TOLAK] data/raw/2026-12-09/paksa.json → file runtime tidak boleh di-commit (lihat .gitignore)
  [TOLAK] scripts/uji_rusak.sh → syntax error: …
pre-commit: commit DITOLAK (2 masalah, 0 peringatan).
exit=1
```

> 📸 **S09 — Screenshot wajib (R30).** Isi layar: semua perintah dan output Langkah 3. Nama file: `S09_favian_precommit.png`.

**Bersihkan:**
```bash
git restore --staged scripts/uji_rusak.sh data/raw/2026-12-09/paksa.json
rm -f scripts/uji_rusak.sh data/raw/2026-12-09/paksa.json
git status            # tidak boleh ada perubahan
```

---

## Langkah 4 — Push dan PR

Commit sudah dibuat di Langkah 2.
```bash
git log --oneline -1          # feat(deploy): post-merge hook dan deploy.sh
git push -u origin feature/do-deploy-hook
```
Buat PR: base **`dev`**, judul `feat(deploy): post-merge hook dan deploy.sh`, reviewer **Marvin**. Tempel output Uji 2 di deskripsi.

---

## Langkah 5 — Review PR Kia di VM integrasi

PR `feature/de-transform` berisi `fetch_access_log.sh`, `transform_weather.sh`, `transform_access_log.sh`, dan `sample/access_sample.log`.

```bash
cd ~/weatherflow
git fetch origin
git switch feature/de-transform

# Data contoh: hasil harus persis
RUN_DATE=2026-12-08 WF_APACHE_LOG=sample/access_sample.log ./scripts/fetch_access_log.sh >/dev/null
RUN_DATE=2026-12-08 ./scripts/transform_access_log.sh >/dev/null
cat data/clean/2026-12-08/access_summary.csv

# Data asli hari ini
./scripts/fetch_weather.sh >/dev/null
./scripts/transform_weather.sh >/dev/null
./scripts/fetch_access_log.sh >/dev/null
./scripts/transform_access_log.sh >/dev/null
D="data/clean/$(date +%F)"
awk -F, '{ print NF }' "$D/weather_hourly.csv" | sort | uniq -c
cat "$D/weather_summary.csv" "$D/access_summary.csv"
find data -name '*.tmp'
```

**Daftar periksa:**
- [ ] `access_summary.csv` contoh berisi `total_requests,all,15`, `unique_ips,all,4`, `status,200,9`, `status,304,2`, `status,404,4`, dan 5 baris `top_path` (lihat H3_KIA.md Langkah 3.2).
- [ ] `weather_hourly.csv` hari ini: `25 5`.
- [ ] `weather_summary.csv` berisi satu baris data dengan `source` = `api`.
- [ ] `access_summary.csv` hari ini berisi request dari Windows (`192.168.26.11`) jika kamu membuka dashboard hari ini.
- [ ] `find` tidak menampilkan apa pun.
- [ ] Ketiga script `100755` (`git ls-files -s scripts/*.sh`).

Jika semua tercentang: **Approve** → **Merge pull request**. Lalu `git switch dev && git pull origin dev`.

---

## Langkah 6 — Pemantauan akhir hari (sebelum 21.00)

1. Pastikan 3 PR H3 sudah di-merge:
   ```bash
   gh pr list --repo favianzd/mp-wsoj --state merged --limit 5
   ```
2. Pastikan `dev` lengkap:
   ```bash
   git switch dev && git pull origin dev
   ls scripts/admin/setup_system.sh scripts/archive_old_data.sh scripts/fetch_access_log.sh \
      scripts/transform_weather.sh scripts/transform_access_log.sh scripts/deploy.sh hooks/post-merge
   ```
3. Kumpulkan laporan harian dan daftar screenshot yang sudah ada (S03–S09). Kirim ke Claude Code untuk status dan panduan H4.

**Rencana H4 untukmu (persiapan):** PR `dev` → `main`, lalu menjalankan `setup_system.sh` (buatan Marvin) di VM integrasi dengan branch `main`. Setelah itu `git pull` sebagai `weatherflow` akan memicu hook ini dengan kondisi asli.

---

## Troubleshooting

| Gejala | Penyebab | Solusi |
|---|---|---|
| Hook tidak jalan sama sekali saat merge | `core.hooksPath` belum di-set atau hook tidak executable | `git config core.hooksPath` → `hooks`; `chmod +x hooks/post-merge` |
| `Already up to date.` dan hook tidak jalan | Tidak ada yang di-merge; post-merge hanya jalan jika merge terjadi | Ikuti urutan Langkah 2 persis (commit kosong di `uji-a`) |
| `deploy harus dari repo di …` | `WF_HOME` menunjuk folder lain | `echo "$WF_HOME"` → `/home/favian/weatherflow` |
| `pre-commit` tidak menolak file `data/` | `git add -f` tidak dijalankan, jadi file memang tidak di-stage | Ulangi perintah `git add -f` |

## Checklist akhir H3

- [ ] Uji 1, 2, 3 di Langkah 2 sesuai harapan; branch uji sudah dihapus.
- [ ] 📸 S09 tersimpan.
- [ ] PR `feature/do-deploy-hook` dibuat, reviewer Marvin.
- [ ] PR Kia di-review di VM integrasi.
- [ ] Semua PR H3 ada di `dev`.
- [ ] Laporan harian + daftar screenshot terkumpul; panduan H4 diminta.
