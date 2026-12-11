# Panduan Git Tim — WeatherFlow

Pemilik: Favian (DevOps Engineer). Berlaku untuk semua anggota.
Referensi: `docs/architecture/ARCHITECTURE.md` §8.

---

## 1. Gambaran alur

```
feature/de-fetch-weather ─┐
feature/sa-backup ────────┼──PR + 1 review──► dev ──PR (saat stabil)──► main ──► VM integrasi (deploy)
feature/do-hooks ─────────┘
```

| Branch | Fungsi | Siapa yang boleh merge |
|---|---|---|
| `main` | Versi stabil yang di-deploy | Favian, lewat PR dari `dev` |
| `dev` | Tempat menyatukan kerja tim | Siapa saja, lewat PR yang sudah di-review |
| `feature/<role>-<topik>` | Kerja individu | Pemilik branch |

Prefix role: `de-` (Kia), `sa-` (Marvin), `do-` (Favian).
Contoh: `feature/de-transform-weather`, `feature/sa-cron`, `feature/do-deploy`.

**Kenapa ada `dev`?** Nama `main`, `dev`, dan branch fitur mengikuti dokumen alur kerja dosen. Agar `main` hanya berisi kode yang sudah terbukti jalan bersama. VM integrasi men-deploy dari `main`, jadi kode yang setengah jadi tidak pernah ikut tampil di dashboard.

---

## 2. Setup sekali di VM masing-masing

### 2.1 Identitas Git

```bash
git config --global user.name "Nama Kamu"
git config --global user.email "email-yang-terdaftar-di-github@example.com"
git config --global init.defaultBranch main
git config --global pull.rebase false
```

`pull.rebase false` berarti `git pull` melakukan merge. Ini lebih mudah dipahami untuk tim pemula.

### 2.2 Autentikasi ke GitHub (untuk push)

Repo bersifat **publik**, jadi `clone` dan `pull` tidak perlu login. Untuk **push**, GitHub tidak menerima password biasa. Gunakan SSH key:

```bash
ssh-keygen -t ed25519 -C "nama-vm-kamu"     # tekan Enter untuk lokasi default
cat ~/.ssh/id_ed25519.pub                    # salin seluruh baris ini
```

Tempel isinya di GitHub: **Settings → SSH and GPG keys → New SSH key**. Lalu uji:

```bash
ssh -T git@github.com
```
Output yang diharapkan: `Hi <username>! You've successfully authenticated, but GitHub does not provide shell access.`

> Yang ditempel ke GitHub hanya file **`.pub`** (kunci publik). File `id_ed25519` tanpa `.pub` adalah kunci privat dan tidak boleh dibagikan ke siapa pun.

### 2.3 Clone dan aktifkan hook

```bash
git clone git@github.com:favianzd/mp-wsoj.git ~/weatherflow
cd ~/weatherflow
git config core.hooksPath hooks
git checkout dev
```

Cek bahwa hook aktif:
```bash
git config core.hooksPath      # harus menampilkan: hooks
```

**Kenapa `core.hooksPath`?** Folder `.git/hooks/` tidak ikut ter-commit. Dengan perintah ini, Git memakai folder `hooks/` milik repo, sehingga semua anggota otomatis memakai hook yang sama.

---

## 3. Alur kerja harian

```bash
# 1. Mulai dari dev terbaru
git checkout dev
git pull origin dev

# 2. Buat branch fitur (sekali per tugas)
git checkout -b feature/de-fetch-weather

# 3. Kerjakan, lalu commit kecil-kecil
git status
git add scripts/fetch_weather.sh
git commit -m "feat(fetch): ambil data cuaca dari Open-Meteo"

# 4. Kirim ke GitHub
git push -u origin feature/de-fetch-weather     # -u hanya perlu saat push pertama
```

5. Buka GitHub → muncul tombol **Compare & pull request** → base: `dev`, compare: branch kamu.
6. Tulis di deskripsi PR: apa yang diubah dan **bagaimana cara mengujinya**.
7. Minta satu anggota lain me-review. Setelah di-approve, klik **Merge pull request**.
8. Kembali ke langkah 1 untuk tugas berikutnya.

### Format pesan commit

`<jenis>(<area>): <deskripsi singkat>`

| Jenis | Dipakai untuk |
|---|---|
| `feat` | fitur/script baru |
| `fix` | perbaikan bug |
| `docs` | dokumentasi |
| `test` | script uji |
| `chore` | konfigurasi, rapi-rapi |

---

## 4. Saat hook menolak commit

Contoh output:
```
pre-commit: memeriksa 1 file...
  [TOLAK] scripts/fetch_weather.sh → mengandung CRLF. Perbaiki: sed -i 's/\r$//' "scripts/fetch_weather.sh" lalu git add ulang
pre-commit: commit DITOLAK (1 masalah, 0 peringatan).
```

| Pesan | Penyebab | Perbaikan |
|---|---|---|
| `mengandung CRLF` | File disimpan dengan line ending Windows | `sed -i 's/\r$//' file` → `git add file`. Di VS Code: klik `CRLF` di status bar → pilih `LF` |
| `syntax error` | Kesalahan penulisan Bash | Baca baris yang ditunjuk, perbaiki, `git add` ulang |
| `file runtime tidak boleh di-commit` | Ada file dari `data/`, `logs/`, `backups/` | `git restore --staged <file>` |
| `[PERINGATAN] belum executable` | Bit executable belum tersimpan di Git | Linux: `chmod +x file` → `git add file`. Windows: `git update-index --chmod=+x file` |

---

## 5. Konflik merge

Terjadi jika dua orang mengubah baris yang sama. Aturan kepemilikan file (ARCHITECTURE.md §3) membuat ini jarang, tetapi tetap mungkin terjadi.

```bash
git checkout feature/de-fetch-weather
git pull origin dev          # Git melaporkan CONFLICT pada file tertentu
```

Buka file tersebut. Git menandai bagian yang bentrok:
```
<<<<<<< HEAD
versi kamu
=======
versi dari dev
>>>>>>> dev
```
Pilih atau gabungkan isinya, hapus ketiga baris penanda, lalu:
```bash
git add <file>
git commit                       # pesan merge otomatis sudah terisi
git push
```
Kalau ragu, **jangan dipaksa**. Hubungi pemilik file atau Favian.

---

## 6. Tag versi (wajib menurut dosen)

Tag menandai titik penting di riwayat `main`, misalnya "versi yang dipakai saat demo". Hanya Favian yang membuat tag, setelah PR `dev` → `main` di-merge.

```bash
git checkout main
git pull origin main
git tag -a v0.2.0 -m "Ingestion + network check"
git push origin v0.2.0
git tag -n                       # daftar tag + pesannya
```

Rencana tag ada di `docs/architecture/ARCHITECTURE.md` §8.1 (`v0.1.0` skeleton … `v1.0.0` siap demo). Jangan memindahkan atau menghapus tag yang sudah di-push.

---

## 7. Aturan tim

1. Jangan push langsung ke `main` atau `dev`. (Setelah repo dibuat, ini juga dikunci lewat branch protection.)
2. Satu branch untuk satu tugas; jangan biarkan branch hidup terlalu lama.
3. Jangan pakai `git commit --no-verify` atau `git push --force` di branch bersama.
4. Sebelum membuat PR, uji script-mu sendiri dan tulis cara mengujinya di deskripsi PR.
5. Jangan commit rahasia (password, token, kunci privat).

---

## 8. Setup GitHub (dikerjakan Favian sekali)

1. Buat repo **publik**, lalu push skeleton awal ke `main`, buat branch `dev` dari `main`, dan push.
2. **Settings → Collaborators** → undang Kia dan Marvin.
3. **Settings → Rules → Rulesets → New branch ruleset** (nama: `Branch protection`, Enforcement: **Active**):
   - **Target branches:** *Add target → Include by pattern* → `main`, lalu `dev`. **Jangan pakai "All branches"**: aturan PR akan ikut berlaku untuk `feature/*`, sehingga branch fitur tidak bisa di-push (aturan ini mewajibkan commit dibuat di branch *non-target*).
   - ☑ **Require a pull request before merging** → Required approvals: **1**. Pembuat PR tidak bisa meng-approve PR-nya sendiri, jadi setiap PR butuh review anggota lain.
   - ☑ **Block force pushes**: riwayat `main`/`dev` tidak bisa ditulis ulang.
   - ☑ **Restrict deletions**: `main`/`dev` tidak bisa dihapus.
   - *Bypass list* dibiarkan kosong. Aturan juga berlaku untuk pemilik repo.
   - *Allowed merge methods*: **Merge** saja (disarankan). Merge commit membuat percabangan terlihat jelas di `git log --graph`, dan ini berguna untuk demo R16.
4. **Settings → General → Default branch** → `dev` (agar PR otomatis mengarah ke `dev`).

Verifikasi dari terminal mana pun (repo publik, tanpa login):
```bash
curl -s https://api.github.com/repos/favianzd/mp-wsoj/rules/branches/main               # harus ada "pull_request"
curl -s https://api.github.com/repos/favianzd/mp-wsoj/rules/branches/feature/contoh      # harus []
```
