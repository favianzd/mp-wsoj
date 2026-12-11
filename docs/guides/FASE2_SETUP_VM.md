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
- `nc` menampilkan `... 443 (https) open` (format pesan bisa berbeda per versi `nc`).

**Temuan 7 Des (VM Favian):** `nc -v` juga menampilkan `DNS fwd/rev mismatch: api.open-meteo.com != customer-api-eu02.open-meteo.com`. Pesan ini **bukan error**. Opsi `-v` melakukan *reverse DNS*, dan nama balik IP server memang berbeda dari nama yang kita minta (umum pada layanan dengan banyak domain). Script `check_network.sh` memakai `nc -z -w 5` **tanpa** `-v` dan hanya membaca exit code (0 = port terbuka).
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
/usr/sbin/apache2 -v | head -1     # apache2 ada di /usr/sbin, bukan di PATH user biasa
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

Keduanya dirapikan di tahap cleaning agar sesuai kontrak CSV (ARCHITECTURE.md §6.5).

**Terverifikasi 7 Des (VM Favian, jq 1.7):** `jq` **mempertahankan angka persis seperti di JSON**. Contoh: `0.10` tetap `0.10`, tidak menjadi `0.1` atau `0`. Kolom presipitasi dari API berformat 2 desimal (`0.10`, `2.70`). Jadi yang perlu dibersihkan hanya tanda kutip pada kolom waktu dan nilai `null`.

### Langkah 6 — Apache

```bash
systemctl status apache2 --no-pager | head -5
curl -sI http://localhost | head -1
ls -l /var/www/html/
sudo ls -l /var/log/apache2/      # folder ini root:adm 750, user biasa ditolak
grep -R "CustomLog" /etc/apache2/sites-enabled/
grep -R -E "ServerName|DocumentRoot" /etc/apache2/sites-enabled/
sudo apache2ctl -S                 # menampilkan virtual host DEFAULT
sudo tail -n 3 /var/log/apache2/access.log
```
**Diharapkan:**
- `Active: active (running)`.
- `HTTP/1.1 200 OK`.
- `/var/www/html/index.html` (halaman default Debian) ada.
- `access.log` dimiliki `root adm` dengan mode `-rw-r-----` (640).
- `CustomLog ${APACHE_LOG_DIR}/access.log combined`.
- `apache2ctl -S` menunjukkan virtual host default yang `DocumentRoot`-nya **`/var/www/html`**. Kalau berbeda, catat dan laporkan (lihat temuan di bawah).
- `tail` menampilkan baris dari request `curl` barusan, kira-kira:
  `127.0.0.1 - - [02/Dec/2026:14:03:11 +0700] "HEAD / HTTP/1.1" 200 255 "-" "curl/8.x"`

**Temuan 7 Des (VM integrasi):** VM masih memiliki virtual host dari praktikum sebelumnya (`000-web.conf`, `favian010.lab`, `favian010.host`, `blog.favian010.local`). Request ke IP VM dilayani oleh situs `favian010.local`, **bukan** `/var/www/html`. Pipeline akan menulis dashboard ke `/var/www/html`, jadi konfigurasi ini **harus diputuskan** sebelum Fase 6 (lihat ARCHITECTURE.md §9).

**Catat:** pemilik `root:adm` dan mode `640` adalah alasan user pipeline nanti dimasukkan ke grup `adm` (risiko T3). Format `combined` adalah dasar parsing `awk` untuk Kia (`$1` IP, `$7` path, `$9` status).

### Langkah 6b — Format `ps` dan `top` (khusus Marvin, bahan `common.sh`)

```bash
top -b -n 1 | head -5
ps -o pid,%cpu,%mem,rss,etime,cmd -p $$
```
**Tujuan:** melihat format asli di Debian 13 sebelum menulis parser `resource_snapshot` (ARCHITECTURE.md §6.2). Simpan output-nya sebagai screenshot di Google Drive tim (`Laporan WeatherFlow/Screenshot Laporan/`). Perhatikan baris `load average`, `%Cpu(s)`, dan `MiB Mem`.

**Temuan 7 Des (VM Marvin):**
- `%Cpu(s)` pada iterasi pertama `top -b -n 1` diukur dalam interval yang sangat pendek. Hasilnya tidak stabil (contoh: `15.4 sy`, `15.4 si` pada sistem yang hampir diam). Gunakan `top -b -n 2 -d 1` dan ambil **iterasi kedua**.
- Urutan baris `MiB Mem` adalah `total, free, used, buff/cache`. Parser harus mencari nilai berdasarkan **label** (`total`, `used`), bukan posisi kolom.
- Format `ps` (`etime` = `MM:SS`, bisa `HH:MM:SS` atau `D-HH:MM:SS`) sesuai kontrak.

### Langkah 6c — Virtual host WeatherFlow (khusus VM integrasi)

**Tujuan:** membuat `http://192.168.26.10` menampilkan isi `/var/www/html`, folder yang nanti diisi pipeline.

**Konsep:** Apache memilih situs berdasarkan header `Host`. Jika tidak ada `ServerName` yang cocok (misalnya request memakai alamat IP), Apache memakai situs **pertama** sebagai default. Situs default lama (`000-web.conf`) menunjuk `/var/www/webhtml`. Kita menonaktifkan situs lama lalu mengaktifkan satu situs khusus.

```bash
# 1. Cadangkan konfigurasi Apache sebelum diubah
sudo cp -a /etc/apache2 ~/apache2-backup-$(date +%F)

# 2. Lihat nama file situs yang aktif, lalu nonaktifkan situs praktikum lama.
#    Tulis nama tanpa ".conf". File di sites-available TIDAK dihapus.
ls /etc/apache2/sites-enabled/
sudo a2dissite 000-web blog.favian010.local favian010.host favian010.lab

# 3. Pasang dan aktifkan virtual host WeatherFlow dari repo
sudo cp ~/weatherflow/config/apache/weatherflow.conf /etc/apache2/sites-available/
sudo a2ensite weatherflow

# 4. Uji sintaks, lalu muat ulang tanpa memutus koneksi yang sedang berjalan
sudo apache2ctl configtest
sudo systemctl reload apache2

# 5. Verifikasi
sudo apache2ctl -S
ls /etc/apache2/sites-enabled/
curl -s http://localhost | grep -o '<title>.*</title>'
```
**Diharapkan:**
- `configtest` → `Syntax OK`.
- `apache2ctl -S` → `default server weatherflow.local (/etc/apache2/sites-enabled/weatherflow.conf:...)`.
- `sites-enabled/` hanya berisi `weatherflow.conf`.
- Judul halaman → `<title>Apache2 Debian Default Page: It works</title>` (isi `/var/www/html` saat ini).

**Membatalkan (jika perlu):** `sudo a2dissite weatherflow && sudo a2ensite 000-web blog.favian010.local favian010.host favian010.lab && sudo systemctl reload apache2`.

| Gejala | Penyebab | Solusi |
|---|---|---|
| `Site 000-web already disabled` | Situs sudah nonaktif sebelumnya (`sites-enabled/` kosong) | Tidak perlu tindakan |
| `ERROR: Site 000-web does not exist!` | Nama tidak cocok | Lihat nama persis dengan `ls /etc/apache2/sites-enabled/`, tulis tanpa `.conf` |
| `configtest` gagal | Salah ketik di file vhost | Baca baris yang ditunjuk; bandingkan dengan file di repo |
| Halaman masih `favian010.local` | Browser cache / reload belum jalan | `sudo systemctl reload apache2`; buka dengan Ctrl+F5 |

### Langkah 7 — Git

Ikuti `docs/git/GIT_WORKFLOW.md` §2 (identitas, SSH key, clone, `core.hooksPath`). Langkah ini bisa dilakukan setelah Favian membuat repo di GitHub.

### Langkah 8 — Khusus VM integrasi (laptop Favian)

**Keputusan 7 Des (K21): pakai Host-Only `http://192.168.26.10`.** Port forwarding di bawah **tidak perlu** dibuat; bagian itu disimpan sebagai alternatif.

**Temuan 7 Des:** VM integrasi sudah punya adapter **Host-Only** (`enp0s8`, `192.168.26.10`), dan Windows punya adapter `192.168.26.11`. Dari Windows, `http://192.168.26.10` sudah menjawab HTTP 200. Port forwarding `localhost:8080` belum dibuat. Pilih **salah satu** cara akses (keputusan dicatat di ARCHITECTURE.md §9):

| Cara | Kelebihan | Kekurangan |
|---|---|---|
| Host-Only `http://192.168.26.10` | Sudah jalan; tidak bergantung jaringan luar | IP tergantung konfigurasi VirtualBox laptop ini |
| NAT port forwarding `http://localhost:8080` | URL sama di laptop mana pun | Perlu konfigurasi tambahan (di bawah) |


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

Isi setelah selesai. Screenshot output terminal penting disimpan di Google Drive tim (`Laporan WeatherFlow/Screenshot Laporan/`), bukan di repo (RENCANA_KERJA.md §8).

| Langkah | Favian (VM integrasi) | Kia | Marvin |
|---|---|---|---|
| 1. Debian 13 + sudo | ✅ 13.8, kernel 6.12, grup `sudo` | ✅ (dilaporkan 7 Des) | ✅ (dilaporkan 7 Des) |
| 2. Asia/Jakarta + NTP sinkron | ✅ WIB +0700, synchronized | ✅ (dilaporkan 7 Des) | ✅ (dilaporkan 7 Des) |
| 3. IP, gateway, DNS, `nc` 443, HTTPS | ✅ HTTP 200 (1,19 s) | ✅ (dilaporkan 7 Des) | ✅ (dilaporkan 7 Des) |
| 4. Paket terpasang | ✅ curl 8.14.1, jq 1.7, git 2.47.3, Apache 2.4.71, rsync 3.5.0, nc OpenBSD; cron & ssh aktif | ✅ (dilaporkan 7 Des) | ✅ (dilaporkan 7 Des) |
| 5. API OK + `jq` 24 baris | ✅ `true`; `transpose` benar | ✅ (dilaporkan 7 Des) | ✅ (dilaporkan 7 Des) |
| 6. Apache 200 + log `combined` | ✅ Apache jalan, log `combined` OK | ✅ (dilaporkan 7 Des) | ✅ (dilaporkan 7 Des) |
| 6c. Virtual host WeatherFlow | ✅ `default server weatherflow.local`; dari Windows `http://192.168.26.10` → HTTP 200, 10703 byte | — | — |
| 6b. Output `top`/`ps` disimpan | — | — | ✅ (7 Des) |
| 7. Git + SSH key + hook aktif | ✅ SSH OK, clone `~/weatherflow`, `core.hooksPath` = `hooks` | ✅ (dilaporkan 7 Des) | ✅ (dilaporkan 7 Des) |
| 8. Akses dashboard dari Windows | ✅ Host-Only `http://192.168.26.10` → HTTP 200 (K21) | — | — |

Sumber: screenshot terminal 7 Des 2026 + uji dari Windows (`curl.exe`, `route print`).
