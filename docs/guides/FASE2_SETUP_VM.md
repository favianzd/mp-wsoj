# Fase 2 — Persiapan Environment Debian 13

Penanggung jawab: **Marvin (System Administrator)**. Langkah 1–7 dijalankan **setiap anggota** di VM masing-masing. Langkah 8 hanya untuk **VM integrasi** di laptop Favian.

Hasil setiap langkah dicatat di tabel §10 untuk bukti laporan.

---

## A. Tujuan

Memastikan ketiga VM punya fondasi yang sama sebelum ada kode: Debian 13 terverifikasi, jam dan zona waktu benar, internet dan DNS jalan, paket terpasang, API bisa diakses **dari dalam VM**, dan Apache melayani halaman serta menulis access log.

## B. Konsep

Pipeline akan bergantung pada semua hal di atas. Kalau salah satu berbeda antar VM, muncul masalah "jalan di VM saya, tidak di VM kamu" (risiko T11 dan T12). Karena itu lingkungan diverifikasi **sebelum** coding, bukan setelah ada error.

---

## C. Langkah

### Langkah 1 — Identitas sistem

```bash
cat /etc/os-release | grep -E '^(PRETTY_NAME|VERSION_ID)'
cat /etc/debian_version
uname -r
whoami
groups
```
**Diharapkan:** `PRETTY_NAME="Debian GNU/Linux 13 (trixie)"`, `VERSION_ID="13"`. Output `groups` memuat `sudo`.

**Jika `sudo` tidak ada di `groups`:** ini terjadi bila password root diisi saat instalasi Debian. Perbaikannya:
```bash
su -                        # masuk sebagai root (pakai password root)
usermod -aG sudo <username>
exit
```
Lalu **logout dan login ulang** (keanggotaan grup baru berlaku setelah login ulang).

### Langkah 2 — Jam dan zona waktu

```bash
timedatectl
sudo timedatectl set-timezone Asia/Jakarta
sudo timedatectl set-ntp true
timedatectl
```
**Diharapkan:** `Time zone: Asia/Jakarta (WIB, +0700)` dan `System clock synchronized: yes`. Status sinkron bisa butuh satu menit.

**Kenapa penting:** nama folder data (`YYYY-MM-DD`), jadwal cron, dan pencocokan tanggal di log Apache semuanya bergantung pada jam sistem. VM yang di-*suspend* sering jamnya tertinggal.

### Langkah 3 — Jaringan (diuji per lapisan)

```bash
ip -brief address           # lapisan 1: interface punya IP?
ip route                    # lapisan 2: ada default gateway?
getent hosts api.open-meteo.com   # lapisan 3: DNS bisa resolve?
nc -zv -w 5 api.open-meteo.com 443   # lapisan 4: port TCP 443 terbuka?
curl -sS -o /dev/null -w 'HTTP %{http_code} dalam %{time_total}s\n' https://api.open-meteo.com/v1/forecast?latitude=0\&longitude=0\&hourly=temperature_2m
```
**Diharapkan** (mode NAT VirtualBox):
- Interface (biasanya `enp0s3`) berstatus `UP` dengan IP `10.0.2.15/24`.
- `default via 10.0.2.2 dev enp0s3`.
- `getent` menampilkan satu atau lebih alamat IP.
- `nc` menampilkan `Connection to api.open-meteo.com ... 443 port [tcp/https] succeeded!`
- `HTTP 200 dalam 0.xxx s`.

Urutan ini **sama** dengan yang nanti diotomasi oleh `check_network.sh`. Dengan begitu kalian sudah paham logikanya sebelum script ditulis.

### Langkah 4 — Paket

```bash
sudo apt update
sudo apt install -y curl jq git apache2 cron rsync openssh-server netcat-openbsd iputils-ping dnsutils procps
```
Verifikasi:
```bash
curl --version | head -1
jq --version
git --version
apache2 -v | head -1
rsync --version | head -1
nc -h 2>&1 | head -1
systemctl is-active cron ssh
```
**Diharapkan:** setiap perintah menampilkan versi, dan `cron` serta `ssh` berstatus `active`.

| Paket | Dipakai untuk |
|---|---|
| `curl` | Request HTTP ke API & cek konektivitas |
| `jq` | Parsing dan validasi JSON |
| `git` | Version control |
| `apache2` | Web server portal + sumber access log |
| `cron` | Penjadwalan |
| `rsync` | Backup ke user lain (wajib menurut dosen) |
| `openssh-server` | Tujuan backup via SSH key-based authentication |
| `netcat-openbsd` | `nc` untuk cek port (disebut dosen bersama `ping`) |
| `iputils-ping`, `dnsutils` | `ping`, `dig` untuk diagnosis jaringan |
| `procps` | `ps` dan `top` untuk pencatatan resource (biasanya sudah terpasang) |

### Langkah 5 — Uji API dari dalam VM (menutup tugas Fase 1)

```bash
curl -sS "https://api.open-meteo.com/v1/forecast?latitude=-7.25&longitude=112.75&hourly=temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m&timezone=Asia%2FJakarta&forecast_days=1" -o /tmp/wx.json
jq -e '.hourly.time | length == 24' /tmp/wx.json
jq -r '.hourly | [.time, .temperature_2m, .relative_humidity_2m, .precipitation, .wind_speed_10m] | transpose[] | @csv' /tmp/wx.json | head -3
```
**Diharapkan** (angka akan berbeda sesuai tanggal dan cuaca):
```
true
"2026-12-02T00:00",28.3,79,0.0,7.2
"2026-12-02T01:00",27.4,84,0.0,4.1
...
```
Perintah `transpose` inilah inti transformasi yang nanti dipakai Kia. Perhatikan dua hal di output:
1. Kolom waktu diberi tanda kutip oleh `@csv`.
2. Bagaimana `jq` menulis angka seperti `0.0`: tetap `0.0` atau menjadi `0`. Ini tergantung versi jq dan **belum diverifikasi** di Debian 13. Catat hasilnya di tabel §H.

Keduanya dirapikan di tahap cleaning (misalnya dengan `awk` + `printf "%.1f"`) agar sesuai kontrak CSV (ARCHITECTURE.md §6.5).

### Langkah 6 — Apache

```bash
systemctl status apache2 --no-pager | head -5
curl -sI http://localhost | head -1
ls -l /var/www/html/
ls -l /var/log/apache2/
grep -R "CustomLog" /etc/apache2/sites-enabled/
tail -n 3 /var/log/apache2/access.log
```
**Diharapkan:**
- `Active: active (running)`.
- `HTTP/1.1 200 OK`.
- `/var/www/html/index.html` (halaman default Debian) ada.
- `access.log` dimiliki `root adm` dengan mode `-rw-r-----` (640).
- `CustomLog ${APACHE_LOG_DIR}/access.log combined`.
- `tail` menampilkan baris dari request `curl` barusan, kira-kira:
  `127.0.0.1 - - [02/Dec/2026:14:03:11 +0700] "HEAD / HTTP/1.1" 200 255 "-" "curl/8.x"`

**Catat:** pemilik `root:adm` dan mode `640` adalah alasan user pipeline nanti dimasukkan ke grup `adm` (risiko T3). Format `combined` adalah dasar parsing `awk` untuk Kia (`$1` IP, `$7` path, `$9` status).

### Langkah 6b — Format `ps` dan `top` (khusus Marvin, bahan `common.sh`)

```bash
top -b -n 1 | head -5
ps -o pid,%cpu,%mem,rss,etime,cmd -p $$
```
**Tujuan:** melihat format asli di Debian 13 sebelum menulis parser `resource_snapshot` (ARCHITECTURE.md §6.2). Simpan output-nya di `docs/reports/`. Perhatikan baris `load average`, `%Cpu(s)`, dan `MiB Mem`.

### Langkah 7 — Git

Ikuti `docs/git/GIT_WORKFLOW.md` §2 (identitas, SSH key, clone, `core.hooksPath`). Langkah ini bisa dilakukan setelah Favian membuat repo di GitHub.

### Langkah 8 — Khusus VM integrasi (laptop Favian)

**Port forwarding** agar dashboard bisa dibuka dari browser Windows:

VirtualBox → pilih VM → **Settings → Network → Adapter 1 (NAT) → Advanced → Port Forwarding** → tambah aturan:

| Name | Protocol | Host IP | Host Port | Guest IP | Guest Port |
|---|---|---|---|---|---|
| http | TCP | 127.0.0.1 | 8080 | *(kosong)* | 80 |
| ssh *(opsional)* | TCP | 127.0.0.1 | 2222 | *(kosong)* | 22 |

Alternatif lewat PowerShell di Windows (saat VM menyala):
```powershell
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" controlvm "<nama VM>" natpf1 "http,tcp,127.0.0.1,8080,,80"
```

**Verifikasi:** buka `http://localhost:8080` di browser Windows → tampil halaman default Apache Debian ("It works!"). Lalu di VM, jalankan `tail -n 1 /var/log/apache2/access.log`. Akan ada baris baru dari IP `10.0.2.2`, yaitu host Windows yang dilihat dari balik NAT.

**Kenapa `127.0.0.1` sebagai Host IP?** Agar port 8080 hanya bisa dibuka dari laptop itu sendiri, tidak dari perangkat lain di Wi-Fi kampus.

SSH (opsional, memudahkan VS Code Remote-SSH dan copy-paste perintah): `sudo apt install -y openssh-server`, lalu dari Windows: `ssh -p 2222 <user>@127.0.0.1`.

---

## G. Troubleshooting

| Gejala | Kemungkinan penyebab | Solusi |
|---|---|---|
| `<user> is not in the sudoers file` | User belum di grup `sudo` | Langkah 1 |
| `apt update` gagal resolve `deb.debian.org` | DNS/jaringan VM | Cek Langkah 3; pastikan adapter VM *Cable Connected* |
| `getent` kosong, tapi `ping 8.8.8.8` berhasil | Masalah DNS saja | `cat /etc/resolv.conf`; restart jaringan / VM |
| `ping` gagal tapi `curl` berhasil | ICMP diblokir jaringan | Normal di beberapa jaringan; jadikan HTTP sebagai penentu (risiko T8) |
| `curl: (60) SSL certificate problem` | Jam VM salah | Langkah 2 |
| `localhost:8080` tidak terbuka dari Windows | Port forwarding salah / Apache mati | Cek aturan di VirtualBox; `systemctl status apache2`; coba `curl -I http://localhost` di dalam VM |
| Port 8080 sudah dipakai di Windows | Aplikasi lain memakai 8080 | Ganti Host Port, misalnya 8081 |

---

## H. Checkpoint — hasil per VM

Isi setelah selesai, lalu tempel output terminal penting (screenshot) di `docs/reports/`.

| Langkah | Favian (VM integrasi) | Kia | Marvin |
|---|---|---|---|
| 1. Debian 13 + sudo | ⬜ | ⬜ | ⬜ |
| 2. Asia/Jakarta + NTP sinkron | ⬜ | ⬜ | ⬜ |
| 3. IP, gateway, DNS, `nc` 443, HTTPS | ⬜ | ⬜ | ⬜ |
| 4. Paket terpasang | ⬜ | ⬜ | ⬜ |
| 5. API OK + `jq` 24 baris | ⬜ | ⬜ | ⬜ |
| 6. Apache 200 + log `combined` | ⬜ | ⬜ | ⬜ |
| 6b. Output `top`/`ps` disimpan | — | — | ⬜ |
| 7. Git + SSH key + hook aktif | ⬜ | ⬜ | ⬜ |
| 8. Port forwarding 8080 | ⬜ | — | — |
