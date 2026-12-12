# Troubleshooting — WeatherFlow

Diperbarui: 12 Desember 2026 · Berlaku untuk baseline `dev` (pasca-E2E H5 & audit akhir PR #23).

Dokumen ini merangkum masalah **nyata yang pernah terjadi atau direproduksi** selama pengembangan serta **masalah yang paling mungkin muncul saat demo** (14 Desember 2026).

**Penanda status entri:**
- **`[Pernah terjadi]`** — benar-benar ditemui di VM anggota/VM integrasi atau direproduksi saat pengujian & audit akhir (tanggal/bukti tercatat di sumber).
- **`[Antisipasi demo]`** — dicatat di panduan H2–H5, Fase 2, atau analisis risiko sebagai kendala umum yang perlu diantisipasi.

---

## 1. Jaringan & API

### 1.1 `nc -v` menampilkan pesan `DNS fwd/rev mismatch` `[Pernah terjadi]`
- **Gejala:** Saat menguji port 443 dengan `nc -zv -w 5 api.open-meteo.com 443`, muncul pesan `DNS fwd/rev mismatch: api.open-meteo.com != customer-api-eu02.open-meteo.com`.
- **Penyebab:** Opsi `-v` pada `netcat-openbsd` melakukan *reverse DNS lookup*, dan nama balik IP server Open-Meteo memang berbeda dari domain yang diminta. Pesan ini **bukan error**.
- **Solusi:** Gunakan `nc -z -w 5` tanpa `-v` (sudah diterapkan di `scripts/check_network.sh:56`) dan baca exit code saja (`0` = port terbuka).
  ```bash
  nc -z -w 5 api.open-meteo.com 443; echo "exit=$?"
  ```
- **Cara verifikasi:** Exit code `0` tanpa output error, atau jalankan `sudo -u weatherflow /opt/weatherflow/scripts/check_network.sh 2>/dev/null` → `[OK   ] tcp443`.
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` §C Langkah 3 (temuan 7 Des, VM Favian); `scripts/check_network.sh:54-56`.

### 1.2 Uji atau kondisi API offline / host tidak bisa di-resolve `[Antisipasi demo]`
- **Gejala:** `check_network.sh` mencetak `[GAGAL] dns : <host> tidak bisa di-resolve (cek /etc/resolv.conf)` dan `HASIL: OFFLINE (gagal di lapisan dns)` (exit `3`), atau `run_pipeline.sh` masuk mode `STATUS=DEGRADED DATA_SOURCE=fallback`.
- **Penyebab:** Jaringan/DNS VM bermasalah, API Open-Meteo tidak dapat dijangkau, atau sedang melakukan simulasi offline dengan override `API_HOST=offline.invalid` (K24).
- **Solusi:**
  - Untuk **uji/demo mode offline** secara terkendali di VM integrasi (tanpa mencabut adapter jaringan):
    ```bash
    sudo -u weatherflow env API_HOST=offline.invalid /opt/weatherflow/scripts/run_pipeline.sh
    ```
  - Jika terjadi **tidak sengaja**, periksa jaringan per lapisan dan pastikan adapter NAT VirtualBox aktif (*Cable Connected*):
    ```bash
    ip -brief address
    ip route
    cat /etc/resolv.conf
    sudo -u weatherflow /opt/weatherflow/scripts/check_network.sh
    ```
  - Kembalikan ke data API normal setelah jaringan pulih atau uji selesai:
    ```bash
    sudo -u weatherflow /opt/weatherflow/scripts/run_pipeline.sh
    ```
- **Cara verifikasi:** Saat uji offline, `sudo cat /opt/weatherflow/logs/last_run.status` menampilkan `STATUS=DEGRADED` dan `DATA_SOURCE=fallback`; setelah normal kembali, menampilkan `STATUS=OK` dan `DATA_SOURCE=api`.
- **Sumber:** `docs/reports/AUDIT_AKHIR.md` §7; `docs/guides/H2_KIA.md` Langkah 2.4; `docs/guides/H4_KIA.md` Langkah 2.3; `docs/architecture/ARCHITECTURE.md` K24.

### 1.3 `[WARN] gateway ... tidak membalas ping, lanjut cek DNS` `[Antisipasi demo]`
- **Gejala:** `check_network.sh` mencatat `[WARN ] gateway : <IP> tidak membalas ping, lanjut cek DNS`.
- **Penyebab:** Jaringan lokal/kampus memblokir paket ICMP (`ping`), padahal koneksi HTTPS berjalan normal.
- **Solusi:** Tidak perlu tindakan jika lapisan `dns`, `tcp443`, dan `https` tetap `[OK]` — desain script sengaja menjadikan kegagalan `ping` sebagai `WARN` saja, bukan fatal.
- **Cara verifikasi:** Pastikan baris terakhir output `sudo -u weatherflow /opt/weatherflow/scripts/check_network.sh 2>/dev/null` tetap `HASIL: ONLINE` (exit `0`).
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` §G; `docs/guides/H2_KIA.md` §Troubleshooting; `docs/architecture/ANALISIS_TAHAP_0.md` risiko T8; `scripts/check_network.sh:38-43`.

### 1.4 `request gagal: TLS/sertifikat gagal` / `curl: (60) SSL certificate problem` `[Antisipasi demo]`
- **Gejala:** `check_network.sh` mencetak `TLS/sertifikat gagal (cek jam sistem)` (exit `3`) atau `fetch_weather.sh` mencetak `request gagal: TLS/sertifikat gagal` (exit `3`).
- **Penyebab:** Jam sistem VM meleset (umum terjadi setelah VM VirtualBox di-*suspend*), sehingga sertifikat TLS HTTPS dianggap belum berlaku atau kedaluwarsa.
- **Solusi:** Aktifkan sinkronisasi NTP dan pastikan zona waktu `Asia/Jakarta`:
  ```bash
  sudo timedatectl set-timezone Asia/Jakarta
  sudo timedatectl set-ntp true
  timedatectl
  ```
- **Cara verifikasi:** `timedatectl` menampilkan `Time zone: Asia/Jakarta (WIB, +0700)` dan `System clock synchronized: yes`, lalu `sudo -u weatherflow /opt/weatherflow/scripts/check_network.sh` → `HASIL: ONLINE`.
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` §C Langkah 2 & §G; `docs/guides/H2_KIA.md` §Troubleshooting; `docs/architecture/ANALISIS_TAHAP_0.md` risiko T9.

### 1.5 `HTTP 400 dari API` atau `JSON tidak sesuai kontrak` (exit 4) `[Antisipasi demo]`
- **Gejala:** `fetch_weather.sh` keluar dengan exit `4` dan pesan `HTTP 400 dari API: Parameter 'start_date' is out of allowed range ...` atau `JSON tidak sesuai kontrak (harus 24 jam bertanggal <RUN_DATE> dengan 4 variabel)`.
- **Penyebab:** `RUN_DATE` berada di luar rentang prakiraan Open-Meteo (contoh saat uji `RUN_DATE=2031-01-01`), jam sistem VM salah, atau respons API tidak memuat tepat 24 jam dan 4 variabel array.
- **Solusi:** Pastikan tanggal sistem benar (`date +%F`) dan tidak ada override `RUN_DATE` yang keliru. Jika perlu memeriksa respons mentah dari API:
  ```bash
  curl -sS "https://api.open-meteo.com/v1/forecast?latitude=-7.25&longitude=112.75&hourly=temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m&timezone=Asia%2FJakarta&forecast_days=1" | jq '.hourly.time | length'
  ```
- **Cara verifikasi:** `sudo -u weatherflow /opt/weatherflow/scripts/fetch_weather.sh` keluar dengan exit `0`, mencetak path `weather_*.json`, dan `find /opt/weatherflow/data -name '*.tmp'` kosong.
- **Sumber:** `docs/guides/H2_KIA.md` Langkah 3.4 & §Troubleshooting; `docs/guides/H2_FAVIAN.md` Langkah 4; `scripts/fetch_weather.sh:52-68`.

---

## 2. Ingest access log

### 2.1 `access.log tidak bisa dibaca oleh user <user> (masukkan user ke grup adm)` `[Antisipasi demo]`
- **Gejala:** `fetch_access_log.sh` gagal dengan exit `5`: `/var/log/apache2/access.log tidak bisa dibaca oleh user <user> (masukkan user ke grup adm)`.
- **Penyebab:** `/var/log/apache2/access.log` dimiliki `root:adm` bermode `640`. User yang menjalankan script belum masuk grup `adm`, atau di sesi pengembangan user belum login ulang setelah `usermod -aG adm`.
- **Solusi:**
  - Di VM integrasi, pastikan `weatherflow` anggota `adm` (dilakukan otomatis oleh `setup_system.sh`):
    ```bash
    sudo usermod -aG adm weatherflow
    ```
  - Di VM pengembangan, tambahkan user aktif ke `adm` lalu **logout dan login ulang**:
    ```bash
    sudo usermod -aG adm "$USER"
    ```
- **Cara verifikasi:** `id -nG weatherflow | grep -w adm` dan `sudo -u weatherflow test -r /var/log/apache2/access.log && echo "bisa baca"`.
- **Sumber:** `docs/guides/H3_KIA.md` Langkah 0.3 & §Troubleshooting; `docs/guides/FASE2_SETUP_VM.md` Langkah 6; `docs/architecture/ANALISIS_TAHAP_0.md` risiko T3; `scripts/fetch_access_log.sh:30`.

### 2.2 `access log tidak ditemukan` → `STATUS=FAIL FAILED_STEP=fetch_access_log` `[Antisipasi demo]`
- **Gejala:** `fetch_access_log.sh` exit `5` (`access log tidak ditemukan: ...`), dan bila dipanggil lewat `run_pipeline.sh` menghasilkan `STATUS=FAIL ... FAILED_STEP=fetch_access_log` (exit `1`) serta badge merah di dashboard.
- **Penyebab:** Variabel `WF_APACHE_LOG` menunjuk path yang tidak ada (misalnya saat uji gagal `WF_APACHE_LOG=/tidak/ada.log`) atau Apache belum pernah menerima request sama sekali sehingga `access.log` belum dibuat.
- **Solusi:** Pastikan Apache aktif, kirim minimal satu request HTTP, dan jalankan ulang pipeline tanpa override `WF_APACHE_LOG`:
  ```bash
  sudo systemctl status apache2 --no-pager | head -5
  curl -s -o /dev/null http://localhost/
  sudo -u weatherflow /opt/weatherflow/scripts/run_pipeline.sh
  ```
- **Cara verifikasi:** `sudo ls -l /var/log/apache2/access.log` ada, dan `sudo cat /opt/weatherflow/logs/last_run.status` kembali `STATUS=OK` dengan `FAILED_STEP=` kosong.
- **Sumber:** `docs/guides/H3_KIA.md` Langkah 1.4; `docs/guides/H4_KIA.md` Langkah 2.3; `docs/guides/H5_FAVIAN.md` Bagian C2 uji 9; `docs/guides/H5_KIA.md` Langkah 3.3.

### 2.3 `[WARN] tidak ada request pada <RUN_DATE>` / statistik akses bernilai `0` `[Antisipasi demo]`
- **Gejala:** `fetch_access_log.sh` mencatat `[WARN] tidak ada request pada <RUN_DATE> di ...` (exit `0`) dan `access_summary.csv` hanya berisi `total_requests,all,0` dan `unique_ips,all,0`.
- **Penyebab:** Belum ada kunjungan ke Apache pada tanggal tersebut (termasuk setelah rotasi log harian `logrotate` — meski `fetch_access_log.sh` sudah otomatis membaca `access.log.1` sebelum `access.log` sesuai K25).
- **Solusi:** Bangkitkan beberapa request lokal atau buka dashboard dari browser Windows, lalu jalankan ulang pipeline:
  ```bash
  for i in 1 2 3; do curl -s -o /dev/null http://localhost/; done
  sudo -u weatherflow /opt/weatherflow/scripts/run_pipeline.sh
  ```
- **Cara verifikasi:** `sudo cat "/opt/weatherflow/data/clean/$(date +%F)/access_summary.csv"` menunjukkan `total_requests,all,<angka > 0>`.
- **Sumber:** `docs/guides/H3_KIA.md` Langkah 1.4 & §Troubleshooting; `docs/architecture/ARCHITECTURE.md` K25; `docs/architecture/ANALISIS_TAHAP_0.md` risiko T4–T5.

---

## 3. Transform & CSV

### 3.1 `tidak ada weather_*.json di raw/<tanggal>` (exit 5) `[Antisipasi demo]`
- **Gejala:** `transform_weather.sh` gagal dengan exit `5`: `tidak ada weather_*.json di raw/<RUN_DATE> (jalankan fetch_weather.sh dulu)`.
- **Penyebab:** Script dijalankan secara mandiri sebelum `fetch_weather.sh` menghasilkan JSON pada tanggal `RUN_DATE` tersebut, atau `RUN_DATE` tidak cocok dengan folder di `data/raw/`.
- **Solusi:** Jalankan `fetch_weather.sh` lebih dulu (atau jalankan orkestrator `run_pipeline.sh`):
  ```bash
  sudo -u weatherflow /opt/weatherflow/scripts/fetch_weather.sh
  sudo -u weatherflow /opt/weatherflow/scripts/transform_weather.sh
  ```
- **Cara verifikasi:** `sudo awk -F, '{ print NF }' "/opt/weatherflow/data/clean/$(date +%F)/weather_hourly.csv" | sort | uniq -c` menampilkan `25 5`.
- **Sumber:** `docs/guides/H3_KIA.md` Langkah 2.4 & §Troubleshooting; `scripts/transform_weather.sh:28`.

### 3.2 `CSV per jam berisi N baris, seharusnya 24` atau nilai `null` `[Antisipasi demo]`
- **Gejala:** `transform_weather.sh` keluar dengan exit `4` (`CSV per jam berisi N baris, seharusnya 24`), atau mencatat `[WARN] N nilai kosong (null/tidak valid) di CSV per jam`.
- **Penyebab:** Respons JSON API tidak lengkap (bukan 24 jam) atau mengandung nilai `null`/non-numerik pada salah satu variabel cuaca. Nilai `null` sengaja dikosongkan dan rata-rata hanya dihitung dari field yang valid; jika tidak ada satu pun jam dengan suhu valid, script berhenti dengan exit `4`.
- **Solusi:** Periksa JSON mentah terakhir di `data/raw/<RUN_DATE>/`. Jika API sedang mengirim data rusak, jalankan ulang atau pakai fallback lewat `run_pipeline.sh`:
  ```bash
  f="$(sudo ls -t "/opt/weatherflow/data/raw/$(date +%F)"/weather_*.json | head -1)"
  sudo jq '.hourly | {time: (.time|length), temp: (.temperature_2m|length)}' "$f"
  ```
- **Cara verifikasi:** `sudo -u weatherflow /opt/weatherflow/tests/test_data.sh` bagian 1 & 2 seluruhnya `[LULUS]`.
- **Sumber:** `docs/guides/H3_KIA.md` §Troubleshooting; `docs/architecture/ANALISIS_TAHAP_0.md` risiko T13; `scripts/transform_weather.sh:67-91`.

### 3.3 `tests/test_data.sh` gagal pada kecocokan `datasets/` atau `total_requests` `[Antisipasi demo]`
- **Gejala:** `tests/test_data.sh` mencetak `[GAGAL] datasets/<tanggal> identik dengan data/clean/<tanggal> (diff -r)` atau `[GAGAL] total_requests = baris valid (grep)`.
- **Penyebab:** Render terakhir lebih lama daripada CSV yang baru diubah, atau `data/raw/<tanggal>/access.log` diperbarui oleh `fetch_access_log.sh` tanpa menjalankan ulang `transform_access_log.sh` dan `render_dashboard.sh`.
- **Solusi:** Jalankan satu siklus lengkap `run_pipeline.sh` agar raw, clean, dataset web, dan `index.html` berasal dari run yang sama:
  ```bash
  sudo -u weatherflow /opt/weatherflow/scripts/run_pipeline.sh
  ```
- **Cara verifikasi:** `sudo -u weatherflow /opt/weatherflow/tests/test_data.sh` menampilkan `Hasil: 33 lulus, 0 gagal` (exit `0`).
- **Sumber:** `docs/guides/H5_KIA.md` §Troubleshooting; `tests/test_data.sh:91,108`.

---

## 4. Cron

### 4.1 `logs/cron.log` belum ada atau `journalctl -u cron` tidak memuat `CMD` `[Antisipasi demo]`
- **Gejala:** `/opt/weatherflow/logs/cron.log` belum terbentuk atau `sudo journalctl -u cron --since today | grep weatherflow` kosong.
- **Penyebab:** Belum lewat menit jadwal (`00` untuk pipeline atau `30` untuk backup) sejak crontab dipasang, crontab `weatherflow` belum dipasang, service `cron` mati/tidak *enabled*, atau VM sempat dimatikan.
- **Solusi:** Pastikan service `cron` aktif dan crontab user `weatherflow` terpasang dari `config/weatherflow.cron`:
  ```bash
  sudo systemctl enable --now cron
  sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
  ```
- **Cara verifikasi:** `systemctl is-active cron` → `active`; `sudo crontab -u weatherflow -l` menampilkan 2 jadwal aktif; setelah lewat menit `00` atau `30`, `sudo journalctl -u cron --since "-10 min" | grep weatherflow` menampilkan entri `CMD`.
- **Sumber:** `docs/guides/H4_MARVIN.md` §Troubleshooting; `docs/guides/H5_MARVIN.md` §Troubleshooting; `docs/guides/H5_FAVIAN.md` §Troubleshooting uji 18.

### 4.2 Script jalan manual tetapi gagal saat dijalankan cron `[Antisipasi demo]`
- **Gejala:** Pipeline/backup sukses di terminal, tetapi di `logs/cron.log` gagal (misalnya `command not found` atau kunci SSH tidak ditemukan).
- **Penyebab:** Cron memakai environment minimal (`SHELL=/bin/sh`, `PATH=/usr/bin:/bin`, tanpa `~/.bashrc`).
- **Solusi:** Selalu pasang crontab langsung dari file `config/weatherflow.cron` yang sudah mendefinisikan `SHELL=/bin/bash`, `PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin`, `MAILTO=""`, serta path absolut:
  ```bash
  sudo crontab -u weatherflow /opt/weatherflow/config/weatherflow.cron
  ```
- **Cara verifikasi:** `sudo crontab -u weatherflow -l` memuat baris `SHELL=`, `PATH=`, `MAILTO=""`, dan `sudo tail -n 5 /opt/weatherflow/logs/cron.log` menunjukkan `STATUS=OK` atau `BACKUP_STATUS=OK`.
- **Sumber:** `config/weatherflow.cron:10-14`; `docs/guides/H4_MARVIN.md` Langkah 4; `docs/architecture/ANALISIS_TAHAP_0.md` risiko T2.

### 4.3 `[WARN] pipeline lain masih berjalan (lock: .../pipeline.lock), run ini dibatalkan` `[Antisipasi demo]`
- **Gejala:** `run_pipeline.sh` langsung keluar dengan exit `1` dan pesan `pipeline lain masih berjalan (lock: .../pipeline.lock), run ini dibatalkan`.
- **Penyebab:** Ada run lain yang sedang memegang kunci `flock` (biasanya run cron di menit `00`, deploy yang sedang berlangsung, atau proses uji `flock ... sleep` yang belum selesai).
- **Solusi:** Tunggu sekitar 1 menit sampai run cron selesai (hindari menjalankan uji manual pada menit `58–02`), lalu ulangi. Di sesi uji pengembangan, periksa job latar belakang dengan `jobs` lalu `wait` atau `kill %1`. Untuk menunggu lock secara otomatis, set `WF_LOCK_WAIT`:
  ```bash
  sudo -u weatherflow env WF_LOCK_WAIT=60 /opt/weatherflow/scripts/run_pipeline.sh
  ```
- **Cara verifikasi:** Run selesai dengan `STATUS=OK` (exit `0`).
- **Sumber:** `docs/guides/H4_KIA.md` §Troubleshooting; `docs/guides/H4_FAVIAN.md` §Troubleshooting; `docs/guides/H5_FAVIAN.md` Bagian C2 & §Troubleshooting; `docs/architecture/ANALISIS_TAHAP_0.md` risiko T10.

---

## 5. Log & resource

### 5.1 `%Cpu(s)` pada iterasi pertama `top -b -n 1` tidak stabil `[Pernah terjadi]`
- **Gejala:** Pengujian `top -b -n 1` di Debian 13 menunjukkan pembacaan `%Cpu(s)` yang tidak realistis (contoh: `15.4 sy`, `15.4 si` pada sistem yang hampir diam), dan urutan kolom `MiB Mem` adalah `total, free, used, buff/cache`.
- **Penyebab:** Iterasi pertama `top` menghitung statistik CPU dalam interval sampling yang sangat singkat sehingga nilainya fluktuatif; selain itu `top` dapat menempelkan angka ke kolom sebelumnya (contoh `0.0 ni,100.0 id,`).
- **Solusi:** Gunakan **iterasi kedua** dari `top -b -n 2 -d 1` dan parse nilai berdasarkan **label** (`id`, `total`, `used`), bukan nomor kolom — sudah diimplementasikan di `_wf_top_summary` (`scripts/lib/common.sh:138-159`, keputusan K18; dokumentasi R11 diselaraskan di audit A05).
- **Cara verifikasi:** Bandingkan output `sudo tail -n 2 /opt/weatherflow/logs/resource.log` dengan `top -b -n 2 -d 1 | grep -E '^(top|%Cpu|MiB Mem)'`, dan jalankan `./tests/test_common.sh` di VM Debian (bagian 5 lulus, 11 kolom terisi).
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` Langkah 6b (temuan 7 Des, VM Marvin); `docs/architecture/ARCHITECTURE.md` K18 & §6.2; `docs/reports/AUDIT_AKHIR.md` A05; `scripts/lib/common.sh:133-159`.

### 5.2 `common.sh: PERINGATAN: /opt/weatherflow/logs tidak bisa ditulis` & exit 5 di mode pengembangan `[Pernah terjadi]`
- **Gejala:** Saat menjalankan `fetch_weather.sh` sebagai user biasa (`favian`) di VM pengembangan, muncul `common.sh: PERINGATAN: /opt/weatherflow/logs tidak bisa ditulis, log hanya tampil di layar` dan `tidak bisa membuat folder /opt/weatherflow/...` (exit `5`).
- **Penyebab:** Variabel environment mode pengembangan (`WF_HOME` dan `WF_WEB_ROOT`) belum di-export, sehingga `config/weatherflow.conf` memakai path default produksi `/opt/weatherflow` yang tidak bisa ditulis user biasa. Pernah terjadi pada H2 (8 Des) di VM Favian karena panduan `H2_FAVIAN.md` awal belum memuat blok mode pengembangan (diperbaiki di PR #7).
- **Solusi:** Tambahkan override mode pengembangan ke `~/.bashrc` di VM pengembangan (khusus user pengembangan, bukan user `weatherflow`):
  ```bash
  cat >> ~/.bashrc <<'WF_EOF'
  export WF_HOME="$HOME/weatherflow"
  export WF_WEB_ROOT="$HOME/weatherflow/tmp/www"
  WF_EOF
  source ~/.bashrc
  ```
- **Cara verifikasi:** `echo "$WF_HOME"` menampilkan `/home/<user>/weatherflow` dan `./scripts/fetch_weather.sh` keluar dengan exit `0`.
- **Sumber:** `docs/plan/RENCANA_KERJA.md` §7 Catatan H2 (8 Des); PR #7 (`feature/do-fix-h2-favian`); `docs/guides/H2_FAVIAN.md` Langkah 0 & §Troubleshooting; `docs/guides/H2_MARVIN.md` §Troubleshooting.

### 5.3 Kolom sistem di `logs/resource.log` kosong + `[WARN] resource: gagal membaca top` `[Antisipasi demo]`
- **Gejala:** `pipeline.log` mencatat `[WARN] resource: gagal membaca top, kolom sistem dikosongkan` (atau `proses <pid> tidak ditemukan oleh ps`), dan kolom sistem di `logs/resource.log` berisi kosong (`,,,`).
- **Penyebab:** Paket `procps` tidak terpasang, format baris memori `top` bukan `MiB Mem` (misalnya `KiB Mem`), atau script diuji di lingkungan non-Linux (seperti Git Bash Windows pada audit akhir §5.2).
- **Solusi:** Di VM Debian, pastikan paket `procps` terpasang dan cek header `top`:
  ```bash
  sudo apt install -y procps
  top -b -n 2 -d 1 | grep -E '^(top|%Cpu|MiB Mem|KiB Mem)'
  ```
- **Cara verifikasi:** `./tests/test_common.sh` lulus pada `baris start dan end berisi 11 kolom tanpa kolom kosong`.
- **Sumber:** `docs/guides/H2_MARVIN.md` §Troubleshooting; `docs/guides/H5_MARVIN.md` §Troubleshooting; `docs/reports/AUDIT_AKHIR.md` §5.2; `scripts/lib/common.sh:176-185`.

---

## 6. Permission

### 6.1 `403 Forbidden` saat membuka preview di `/var/www/html/preview/` `[Pernah terjadi]`
- **Gejala:** Browser menampilkan `403 Forbidden` ketika membuka `http://192.168.26.10/preview/` setelah menyalin `tmp/www` ke web root dengan `cp -r`.
- **Penyebab:** `tmp/www` dibuat oleh pipeline yang memakai `umask 027`, sehingga foldernya bermode `750`. Perintah `cp -r` menyalin mode `750` tersebut, akibatnya user Apache (`www-data`) tidak memiliki izin masuk (`x`) maupun baca (`r`). Pernah terjadi saat pelaksanaan H4 (11 Des) dan diperbaiki di panduan lewat commit `a0c770c`.
- **Solusi:** Beri izin baca untuk file dan izin masuk untuk folder setelah menyalin preview (dan hapus folder `preview` selesai uji):
  ```bash
  sudo chmod -R a+rX /var/www/html/preview
  ```
- **Cara verifikasi:** `curl -sI http://192.168.26.10/preview/ | head -1` mengembalikan `HTTP/1.1 200 OK`.
- **Sumber:** `docs/plan/RENCANA_KERJA.md` §7 Catatan H4 (11 Des); commit `a0c770c`; `docs/guides/H4_FAVIAN.md` Bagian B; `docs/guides/H5_KIA.md` §Troubleshooting.

### 6.2 `Permission denied` saat menjalankan script di `/opt/weatherflow` sebagai user biasa `[Antisipasi demo]`
- **Gejala:** Menjalankan `./scripts/run_pipeline.sh`, `./tests/test_data.sh`, `cat scripts/lib/common.sh`, atau `ls data` di `/opt/weatherflow` sebagai `favian`/`marvin` menghasilkan `Permission denied` (exit `126`).
- **Penyebab:** Ini adalah **perilaku pengamanan yang disengaja** (R12, K19, K25): script executable bermode `700`, `scripts/lib/common.sh` `600`, dan `data/`/`logs/` `750`/`640` milik `weatherflow:weatherflow`.
- **Solusi:** Jalankan perintah pipeline, uji data, dan deploy sebagai user `weatherflow`:
  ```bash
  sudo -u weatherflow /opt/weatherflow/scripts/run_pipeline.sh
  sudo -u weatherflow /opt/weatherflow/tests/test_data.sh
  ```
  (Untuk `backup.sh` dan `restore.sh`, tambahkan `-H` agar `HOME=/home/weatherflow`.)
- **Cara verifikasi:** Perintah dengan `sudo -u weatherflow` berhasil (exit `0`), sementara tanpa `sudo` tetap ditolak `Permission denied`.
- **Sumber:** `docs/guides/H4_FAVIAN.md` Bagian A4; `docs/guides/H5_FAVIAN.md` §Troubleshooting; `docs/guides/H5_MARVIN.md` Langkah 3; `docs/architecture/ARCHITECTURE.md` §7.1.

### 6.3 `deploy harus dijalankan sebagai weatherflow` (exit 2) `[Antisipasi demo]`
- **Gejala:** Menjalankan `./scripts/deploy.sh` langsung menghasilkan `[ERROR] [deploy] deploy harus dijalankan sebagai weatherflow (sekarang: <user>)` (exit `2`).
- **Penyebab:** `deploy.sh` menolak dieksekusi user selain `weatherflow` agar file CSS, permission, dan log tetap dimiliki `weatherflow`.
- **Solusi:** Jalankan dengan `sudo -u weatherflow`:
  ```bash
  sudo -u weatherflow /opt/weatherflow/scripts/deploy.sh
  ```
- **Cara verifikasi:** Baris terakhir `/opt/weatherflow/logs/deploy.log` mencatat `status=OK`.
- **Sumber:** `docs/guides/H3_FAVIAN.md` Langkah 2 Uji 3; `docs/guides/H5_MARVIN.md` §Troubleshooting; `scripts/deploy.sh:22-23`.

---

## 7. Backup/restore & SSH

### 7.1 Bug SIGPIPE (exit `141`) pada `scripts/restore.sh` saat `diff -r` panjang `[Pernah terjadi]`
- **Gejala:** Pada `scripts/restore.sh` versi awal, baris `printf '%s\n' "$diff_out" | head -10` di bawah `set -euo pipefail` dapat gagal dengan exit `141` (SIGPIPE) ketika output `diff -r` melebihi buffer pipe, sehingga script berhenti sebelum memeriksa `archive` dan mencetak `RESTORE_DIR`. Direproduksi saat audit akhir 12 Des (`set -euo pipefail; printf '%s\n' "$(seq 1 50000)" | head -10` → exit `141`).
- **Penyebab:** `head -10` menutup *standard input* setelah 10 baris; `printf` yang masih menulis menerima sinyal SIGPIPE (`128 + 13 = 141`), dan `pipefail` menjadikan exit `141` sebagai kegagalan pipeline.
- **Solusi:** Sudah diperbaiki di commit `3fae879` (PR #23): menambahkan `awk` di `require_cmd` dan mengganti `head -10` menjadi `awk 'NR <= 10'` (membaca seluruh stream hingga selesai sehingga tidak memicu SIGPIPE). Pastikan VM integrasi menarik rilis terbaru dari `main`:
  ```bash
  cd /opt/weatherflow
  sudo -u weatherflow git pull origin main
  ```
- **Cara verifikasi:** Jalankan di VM integrasi (wajib diverifikasi ulang sebelum demo):
  ```bash
  sudo -H -u weatherflow /opt/weatherflow/scripts/backup.sh
  sudo -H -u weatherflow /opt/weatherflow/scripts/restore.sh
  ```
  Harus selesai dengan exit `0` dan mencetak baris `RESTORE_DIR=...`.
- **Sumber:** `docs/reports/AUDIT_AKHIR.md` A01 & §5.4; commit `3fae879` (PR #23); `scripts/restore.sh:14,36`.

### 7.2 `kunci SSH tidak bisa dibaca` (exit 6, `BACKUP_STATUS=FAIL`) `[Antisipasi demo]`
- **Gejala:** `backup.sh` keluar dengan exit `6`, pesan `kunci SSH tidak bisa dibaca: /home/<user>/.ssh/wf_backup_ed25519 (jalankan sebagai weatherflow)`, dan `logs/backup.status` berisi `BACKUP_STATUS=FAIL`.
- **Penyebab:** `backup.sh` dijalankan tanpa `sudo -H -u weatherflow` sehingga `$HOME` masih menunjuk home user biasa, bukan `/home/weatherflow`, atau `setup_system.sh` belum membuat kunci backup.
- **Solusi:** Selalu pakai flag **`-H`** saat menjalankan `backup.sh` atau `restore.sh` secara manual (cron mengisi `HOME=/home/weatherflow` secara otomatis):
  ```bash
  sudo -H -u weatherflow /opt/weatherflow/scripts/backup.sh
  ```
- **Cara verifikasi:** Output `BACKUP_STATUS=OK ...` (exit `0`) dan `sudo cat /opt/weatherflow/logs/backup.status` menampilkan `BACKUP_STATUS=OK`.
- **Sumber:** `docs/guides/H4_MARVIN.md` Langkah 1.4 & Catatan 3.4; `scripts/backup.sh:35`.

### 7.3 SSH backup gagal tanpa password / diminta password / `Host key verification failed` `[Antisipasi demo]`
- **Gejala:** `setup_system.sh` gagal di langkah 5 (`[GAGAL] SSH weatherflow → wfbackup@localhost gagal tanpa password`), atau `backup.sh` gagal exit `6` dengan pesan `Host key verification failed` / `Permission denied (publickey)`.
- **Penyebab:** Service `ssh` mati, permission `/home/wfbackup/.ssh` (harus `700`) atau `authorized_keys` (harus `600`) terlalu longgar, kunci publik belum terdaftar, atau host key `localhost` belum ada di `/home/weatherflow/.ssh/known_hosts`.
- **Solusi:** Pastikan service `ssh` aktif, periksa log autentikasi, lalu jalankan ulang `setup_system.sh` (bersifat idempoten):
  ```bash
  sudo systemctl enable --now ssh
  sudo tail -20 /var/log/auth.log
  sudo /opt/weatherflow/scripts/admin/setup_system.sh
  ```
- **Cara verifikasi:**
  ```bash
  sudo -H -u weatherflow ssh -i /home/weatherflow/.ssh/wf_backup_ed25519 -o BatchMode=yes wfbackup@localhost true && echo "SSH OK"
  ```
- **Sumber:** `docs/guides/H3_MARVIN.md` §Troubleshooting; `docs/guides/H4_MARVIN.md` §Troubleshooting; `docs/guides/H4_FAVIAN.md` §Troubleshooting.

### 7.4 `DIFF clean: BERBEDA` saat restore atau `tujuan restore tidak boleh folder data asli` `[Antisipasi demo]`
- **Gejala:** `restore.sh` mencetak `DIFF clean: BERBEDA (N baris perbedaan)` (exit `0`), atau menolak tujuan dengan exit `2`: `tujuan restore tidak boleh folder data asli (/opt/weatherflow/data)`.
- **Penyebab:** `BERBEDA` wajar terjadi jika ada run pipeline baru setelah jadwal backup terakhir (atau file sengaja dihapus saat latihan pemulihan). Exit `2` adalah proteksi K26 agar restore tidak pernah menimpa data live secara otomatis.
- **Solusi:**
  - Untuk menyinkronkan backup terbaru sebelum uji restore:
    ```bash
    sudo -H -u weatherflow /opt/weatherflow/scripts/backup.sh
    sudo -H -u weatherflow /opt/weatherflow/scripts/restore.sh
    ```
  - Untuk memulihkan satu file yang hilang secara terkendali (sesuai latihan H5): salin file spesifik dari `RESTORE_DIR` dengan `sudo -u weatherflow cp -p ...`, lalu hapus folder uji:
    ```bash
    sudo -u weatherflow sh -c 'rm -rf /opt/weatherflow/tmp/restore-*'
    ```
- **Cara verifikasi:** `DIFF clean: IDENTIK` dan `DIFF archive: IDENTIK`.
- **Sumber:** `docs/guides/H4_MARVIN.md` Langkah 3.4–3.5 & §Troubleshooting; `docs/guides/H5_MARVIN.md` Langkah 5; `docs/architecture/ARCHITECTURE.md` K26.

---

## 8. Apache & dashboard

### 8.1 Virtual host praktikum lama menunjuk `/var/www/webhtml`, dashboard tidak tampil `[Pernah terjadi]`
- **Gejala:** Saat diakses lewat `http://192.168.26.10` pada Fase 2 (7 Des), Apache melayani situs lama `favian010.local` dari `/var/www/webhtml`, bukan `/var/www/html` yang diisi pipeline.
- **Penyebab:** VM integrasi masih memiliki 4 virtual host praktikum sebelumnya (`000-web.conf`, `favian010.lab`, `favian010.host`, `blog.favian010.local`), dan ketika diakses via IP tanpa header `Host` khusus, Apache memakai situs pertama di `sites-enabled/`.
- **Solusi:** Nonaktifkan 4 situs lama (file di `sites-available/` tidak dihapus), pasang `config/apache/weatherflow.conf`, uji sintaks, lalu reload Apache (keputusan K22):
  ```bash
  sudo a2dissite 000-web blog.favian010.local favian010.host favian010.lab
  sudo cp /opt/weatherflow/config/apache/weatherflow.conf /etc/apache2/sites-available/weatherflow.conf
  sudo a2ensite weatherflow
  sudo apache2ctl configtest && sudo systemctl reload apache2
  ```
- **Cara verifikasi:** `sudo apache2ctl -S` menampilkan `default server weatherflow.local (/etc/apache2/sites-enabled/weatherflow.conf:...)`, `ls /etc/apache2/sites-enabled/` hanya berisi `weatherflow.conf`, dan `http://192.168.26.10` menampilkan dashboard WeatherFlow.
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` Langkah 6 & 6c (temuan 7 Des, VM integrasi); `docs/architecture/ARCHITECTURE.md` K22.

### 8.2 `render_dashboard.sh` gagal (exit 5) saat `$WF_DATA_DIR/clean` belum ada `[Antisipasi demo]`
- **Gejala (ditemukan lewat pembacaan kode saat audit akhir, belum pernah terlihat di VM):** Pada direktori kerja baru di mana `data/clean` belum pernah terbentuk, jika `run_pipeline.sh` gagal di tahap awal (misalnya `fetch_weather` tanpa fallback), `render_dashboard.sh` ikut gagal dengan exit `5` (`rsync dataset ke .../datasets gagal`), sehingga panel kesehatan `FAIL` tidak ter-render.
- **Penyebab:** `scripts/render_dashboard.sh` sebelumnya hanya memanggil `ensure_dir` untuk `$WF_WEB_ROOT` dan `$WF_WEB_ROOT/datasets`, belum untuk `$WF_DATA_DIR/clean` sebelum `rsync` (ditemukan saat audit akhir 12 Des).
- **Solusi:** Sudah diperbaiki di commit `3fae879` (PR #23) dengan menambahkan `ensure_dir "$WF_DATA_DIR/clean"` sebelum `rsync`. Tarik perubahan terbaru ke VM integrasi lewat `sudo -u weatherflow git pull origin main`.
- **Cara verifikasi:** Di VM integrasi setelah deploy, jalankan `sudo -u weatherflow /opt/weatherflow/scripts/render_dashboard.sh` → exit `0`, dan `sudo -u weatherflow /opt/weatherflow/tests/test_data.sh` → `33 lulus, 0 gagal`.
- **Sumber:** `docs/reports/AUDIT_AKHIR.md` A02; commit `3fae879` (PR #23); `scripts/render_dashboard.sh:57-63`.

### 8.3 `/datasets/` mengembalikan HTTP `200` (directory listing terlihat) alih-alih `403` `[Antisipasi demo]`
- **Gejala:** `curl -sI http://192.168.26.10/datasets/ | head -1` menampilkan `HTTP/1.1 200 OK` (isi direktori terbuka untuk dijelajah).
- **Penyebab:** Virtual host `weatherflow.conf` (yang berisi `Options -Indexes`) tidak aktif atau tertimpa vhost lain.
- **Solusi:** Pastikan hanya `weatherflow.conf` yang aktif di Apache:
  ```bash
  ls /etc/apache2/sites-enabled/
  sudo a2ensite weatherflow
  sudo apache2ctl configtest && sudo systemctl reload apache2
  ```
- **Cara verifikasi:** `curl -sI http://192.168.26.10/datasets/ | head -1` menampilkan `HTTP/1.1 403 Forbidden`, sementara `curl -sI http://192.168.26.10/ | head -1` tetap `HTTP/1.1 200 OK`.
- **Sumber:** `docs/guides/H5_FAVIAN.md` Bagian C2 uji 13 & §Troubleshooting; `config/apache/weatherflow.conf:22`.

### 8.4 Tampilan dashboard di browser masih versi lama setelah deploy `[Antisipasi demo]`
- **Gejala:** Setelah `deploy.sh` selesai (`status=OK`), warna aksen atau waktu `Diperbarui` di browser Windows tidak berubah.
- **Penyebab:** Cache browser menyimpan `style.css`/`index.html` lama, atau `deploy.sh` belum berjalan.
- **Solusi:** Tekan **`Ctrl+F5`** (*hard reload*) di browser Windows. Jika masih sama, periksa file langsung di web server:
  ```bash
  curl -s http://192.168.26.10/style.css | grep 'accent:'
  sudo tail -n 3 /opt/weatherflow/logs/deploy.log
  ```
- **Cara verifikasi:** Warna aksen di `style.css` sesuai commit terbaru dan waktu `Diperbarui` di halaman cocok dengan `FINISHED_AT` di `logs/last_run.status`.
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` Langkah 6c; `docs/guides/H4_FAVIAN.md` §Troubleshooting; `docs/guides/H5_FAVIAN.md` §Troubleshooting.

### 8.5 `template memakai placeholder yang tidak dikenal` atau `blok yang tidak dikenal` `[Antisipasi demo]`
- **Gejala:** `render_dashboard.sh` berhenti dengan exit `5` (`template memakai placeholder yang tidak dikenal: {{...}}` atau `blok yang tidak dikenal: ...`), atau `preview_template.sh` gagal dengan exit `1`.
- **Penyebab:** Ada salah ketik atau penambahan placeholder `{{...}}` / penanda `<!-- BLOCK:... -->` di `web/template.html` (termasuk di dalam komentar HTML!) yang melanggar kontrak `ARCHITECTURE.md` §6.10.
- **Solusi:** Samakan seluruh 19 placeholder dan 5 penanda blok di `web/template.html` dengan kontrak `ARCHITECTURE.md` §6.10 dan jangan menuliskan contoh placeholder di komentar HTML. Uji dulu sebelum commit:
  ```bash
  ./tests/preview_template.sh
  ```
- **Cara verifikasi:** `./tests/preview_template.sh` mencetak `preview: OK -> .../index.html` (exit `0`) dan `render_dashboard.sh` keluar dengan exit `0` tanpa mengubah `index.html` lama bila gagal.
- **Sumber:** `docs/guides/H2_FAVIAN.md` §Troubleshooting; `docs/guides/H4_KIA.md` Langkah 1.4; `docs/plan/REDESIGN_UI.md` B2–B3; `web/template.html:7-8`.

---

## 9. Git hooks & deploy

### 9.1 `git pull` di `/opt/weatherflow` menjawab `Already up to date.` dan `post-merge` tidak jalan `[Pernah terjadi]`
- **Gejala:** Menjalankan `sudo -u weatherflow git pull origin main` mencetak `Already up to date.` tanpa memicu `hooks/post-merge` maupun `scripts/deploy.sh`.
- **Penyebab:** Tidak ada commit baru di `origin/main` (misalnya PR rilis `dev` → `main` belum dibuat atau belum di-merge). Hook `post-merge` hanya dijalankan Git bila benar-benar terjadi merge/fast-forward. Pernah terjadi saat pelaksanaan H4 (11 Des) ketika Langkah C1 sempat terlewat.
- **Solusi:** Pastikan PR rilis `dev` → `main` sudah di-merge di GitHub, lalu jalankan ulang `git pull`. Jika hanya ingin men-deploy ulang commit yang sudah ada di lokal, panggil `deploy.sh` secara eksplisit:
  ```bash
  cd /opt/weatherflow
  sudo -u weatherflow git pull origin main
  # atau jika sudah up-to-date dan ingin deploy ulang manual:
  sudo -u weatherflow ./scripts/deploy.sh
  ```
- **Cara verifikasi:** Output menampilkan `post-merge: branch 'main' diperbarui, menjalankan scripts/deploy.sh` dan `sudo tail -1 /opt/weatherflow/logs/deploy.log` mencatat `status=OK pipeline=exit0`.
- **Sumber:** `docs/plan/RENCANA_KERJA.md` §7 Catatan H4 (11 Des); `docs/guides/H4_FAVIAN.md` §Troubleshooting; `docs/guides/H5_FAVIAN.md` §Troubleshooting.

### 9.2 `grep $'\r'` di Git Bash Windows tidak mendeteksi CRLF pada `hooks/pre-commit` `[Pernah terjadi]`
- **Gejala:** Saat pengujian awal `hooks/pre-commit` di Git Bash Windows, pengecekan CRLF memakai `grep $'\r'` lolos begitu saja padahal file staged mengandung CRLF (`\r\n`), yang jika masuk ke Debian akan gagal dengan error `$'\r': command not found`.
- **Penyebab:** `grep` di lingkungan Git Bash Windows otomatis membuang karakter `\r` sebelum pencocokan.
- **Solusi:** `hooks/pre-commit:53-61` sudah memakai pencocokan pola Bash murni `[[ "$content" == *$'\r'* ]]` ditambah `.gitattributes` (`* text=auto eol=lf`). Bila commit ditolak karena file mengandung CRLF, perbaiki line ending lalu stage ulang:
  ```bash
  sed -i 's/\r$//' <file>
  git add <file>
  ```
- **Cara verifikasi:** Commit script ber-LF menampilkan `pre-commit: OK (0 peringatan).`; file ber-CRLF ditolak dengan `[TOLAK] ... mengandung CRLF`.
- **Sumber:** `hooks/pre-commit:50-61`; `.gitattributes:1-4`; `docs/git/GIT_WORKFLOW.md` §4; `docs/guides/H2_MARVIN.md` §Troubleshooting.

### 9.3 Perubahan mode `755` → `700` berisiko dianggap perubahan lokal oleh Git (`core.fileMode`) `[Antisipasi demo]`
- **Gejala:** `git status` di `/opt/weatherflow` menandai seluruh script sebagai *modified* atau `git pull` tertolak karena perbedaan mode file.
- **Penyebab:** Git menyimpan mode `100755`/`100644`, sementara `setup_system.sh` dan `deploy.sh` menerapkan mode `700`/`600` (R12, K19, K25). Jika `core.fileMode` bernilai `true`, Git melihat perubahan bit permission tersebut sebagai perubahan file.
- **Solusi:** Nonaktifkan pelacakan mode file di clone deploy `/opt/weatherflow` (sudah dilakukan otomatis oleh `setup_system.sh:91`):
  ```bash
  sudo -u weatherflow git -C /opt/weatherflow config core.fileMode false
  ```
- **Cara verifikasi:** `sudo -u weatherflow git -C /opt/weatherflow config core.fileMode` menampilkan `false`, dan `sudo -u weatherflow git -C /opt/weatherflow status` bersih (*working tree clean*).
- **Sumber:** `docs/architecture/ARCHITECTURE.md` K25 & §7.1; `scripts/admin/setup_system.sh:91`; `docs/guides/H3_MARVIN.md` Langkah 2; `docs/guides/H4_MARVIN.md` Langkah 2.

### 9.4 `post-merge` melewati deploy atau `fatal: detected dubious ownership` di `/opt/weatherflow` `[Antisipasi demo]`
- **Gejala:** `git pull` di `/opt/weatherflow` mencetak `post-merge: user 'favian' bukan 'weatherflow', deploy dilewati` atau `fatal: detected dubious ownership in repository at '/opt/weatherflow'`.
- **Penyebab:** Perintah Git di `/opt/weatherflow` dijalankan sebagai user biasa (`favian`/`marvin`), bukan `weatherflow` (pemilik repo).
- **Solusi:** Selalu awali perintah Git di `/opt/weatherflow` dengan `sudo -u weatherflow`. Jika pull terlanjur selesai oleh user lain, jalankan deploy manual sebagai `weatherflow`:
  ```bash
  cd /opt/weatherflow
  sudo -u weatherflow git pull origin main
  sudo -u weatherflow ./scripts/deploy.sh
  ```
- **Cara verifikasi:** `sudo -u weatherflow git -C /opt/weatherflow status` tanpa warning ownership, dan `logs/deploy.log` mencatat deploy terbaru `status=OK`.
- **Sumber:** `docs/guides/H4_FAVIAN.md` §Troubleshooting; `docs/guides/H4_MARVIN.md` §Troubleshooting; `hooks/post-merge:20-23`.

### 9.5 Hook tidak berjalan sama sekali saat commit atau merge `[Antisipasi demo]`
- **Gejala:** `git commit` tidak mencetak `pre-commit: memeriksa ...` atau `git pull` di `main` tidak mencetak `post-merge: ...`.
- **Penyebab:** `core.hooksPath` belum diaktifkan di clone tersebut (`.git/hooks/` tidak ikut ter-commit), atau file di `hooks/` tidak bermode executable.
- **Solusi:** Aktifkan `core.hooksPath` dan pastikan mode executable:
  ```bash
  git config core.hooksPath hooks
  chmod +x hooks/pre-commit hooks/post-merge
  ```
  (Di `/opt/weatherflow`, jalankan dengan `sudo -u weatherflow` dan mode `700`.)
- **Cara verifikasi:** `git config core.hooksPath` menampilkan `hooks`, dan `git ls-files -s hooks/` menunjukkan `100755`.
- **Sumber:** `docs/git/GIT_WORKFLOW.md` §2.3; `docs/guides/H3_FAVIAN.md` §Troubleshooting; `docs/guides/H4_FAVIAN.md` §Troubleshooting.

### 9.6 Tag versi tidak bisa dipasang di merge commit lama atau PR rilis konflik `[Antisipasi demo]`
- **Gejala:** `git merge-base --is-ancestor <commit> origin/main` gagal setelah PR `dev` → `main` di-merge, atau push tag ditolak dengan `already exists`.
- **Penyebab:** PR rilis `dev` → `main` di-merge dengan *Squash* atau *Rebase*, bukan *Create a merge commit* (melanggar K26), sehingga riwayat `main` terpisah dari `dev`; atau tag dengan nama yang sama sudah pernah di-push.
- **Solusi:** Selalu gunakan **Create a merge commit** untuk PR `dev` → `main`. Periksa daftar tag di remote sebelum membuat tag baru (jangan menimpa tag lama):
  ```bash
  git fetch origin --tags
  git ls-remote --tags origin
  git tag -n
  ```
- **Cara verifikasi:** `git log --graph --oneline --decorate -16 origin/main` memperlihatkan merge commit PR `feature/*` → `dev` → `main` beserta tag `v0.1.0`–`v1.0.0`.
- **Sumber:** `docs/guides/H4_FAVIAN.md` Bagian A1, A3 & §Troubleshooting; `docs/guides/H4_MARVIN.md` Langkah 6; `docs/architecture/ARCHITECTURE.md` K26.

---

## 10. Lingkungan VM/VirtualBox

### 10.1 `tests/test_common.sh` dan `tests/test_data.sh` gagal jika dijalankan di host Windows + Git Bash `[Pernah terjadi]`
- **Gejala:** Saat audit akhir di host Windows + Git Bash (12 Des), `bash tests/test_common.sh` menghasilkan `15 lulus, 4 gagal` (3 uji permission `640`/`750` + 1 uji `resource.log`), dan `bash tests/test_data.sh` menghasilkan `2 lulus, 7 gagal`.
- **Penyebab:** Filesystem NTFS Windows tidak menerapkan bit permission POSIX (`umask 027`, `640`, `750`), dan perintah Linux (`jq`, `rsync`, `flock`, `top`, `ps` procps, `apache2`, `cron`) serta path `/opt/weatherflow` tidak tersedia di Git Bash Windows.
- **Solusi:** Jalankan uji penuh di **VM Debian 13** (bukan di host Windows):
  ```bash
  cd /opt/weatherflow
  ./tests/test_common.sh
  sudo -u weatherflow ./tests/test_data.sh
  ```
- **Cara verifikasi:** Di VM Debian 13, `test_common.sh` lulus `19 lulus, 0 gagal` dan `test_data.sh` lulus `33 lulus, 0 gagal`.
- **Sumber:** `docs/reports/AUDIT_AKHIR.md` §2 & §5.2–5.3 (12 Des).

### 10.2 `<user> is not in the sudoers file` `[Antisipasi demo]`
- **Gejala:** Perintah `sudo ...` di Debian 13 ditolak dengan `<user> is not in the sudoers file. This incident will be reported.`
- **Penyebab:** Saat instalasi Debian, password `root` diisi sehingga user utama tidak otomatis dimasukkan ke grup `sudo`.
- **Solusi:** Tambahkan user ke grup `sudo` lewat `su -`, lalu **logout dan login ulang**:
  ```bash
  su -
  usermod -aG sudo <username>
  exit
  ```
- **Cara verifikasi:** Setelah login ulang, `groups` memuat `sudo` dan `sudo true` berhasil.
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` §C Langkah 1 & §G.

### 10.3 Paket wajib belum terpasang (exit 2) atau service mati setelah reboot `[Antisipasi demo]`
- **Gejala:** Script keluar dengan exit `2` (`perintah tidak ditemukan: nc` / `jq` / `rsync`), `setup_system.sh` gagal di prasyarat, atau setelah reboot `apache2`/`cron`/`ssh` tidak berstatus `active`.
- **Penyebab:** Instalasi minimal Debian belum memuat seluruh paket target, atau salah satu daemon belum di-*enable* saat boot.
- **Solusi:** Pasang seluruh paket wajib dan pastikan ketiga service aktif serta *enabled*:
  ```bash
  sudo apt update
  sudo apt install -y curl jq git apache2 cron rsync openssh-server netcat-openbsd iputils-ping dnsutils procps
  sudo systemctl enable --now apache2 cron ssh
  ```
- **Cara verifikasi:** `systemctl is-active apache2 cron ssh` menghasilkan `active` tiga kali, dan `curl -s -o /dev/null -w '%{http_code}\n' http://localhost/` → `200`.
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` Langkah 4; `docs/guides/H2_KIA.md` §Troubleshooting; `docs/guides/H3_MARVIN.md` §Troubleshooting; `docs/guides/H5_FAVIAN.md` Bagian C2 uji 18 & §Troubleshooting.

### 10.4 Dashboard `http://192.168.26.10` tidak bisa dibuka dari browser Windows `[Antisipasi demo]`
- **Gejala:** Browser Windows menampilkan *connection timed out* / *unable to connect* saat membuka `http://192.168.26.10`.
- **Penyebab:** Adapter VirtualBox Host-Only (`enp0s8` di VM ↔ `Ethernet 2` `192.168.26.11` di Windows) tidak aktif/berubah IP, atau service `apache2` berhenti.
- **Solusi:** Cek status Apache dan alamat IP di dalam VM:
  ```bash
  systemctl is-active apache2
  curl -sI http://localhost | head -1
  ip -brief address
  ```
  Jika Apache `active` dan `localhost` menjawab `200`, tetapi Host-Only `192.168.26.10` tetap tidak terjangkau dari Windows, gunakan jalur alternatif **NAT port forwarding** dari PowerShell Windows (saat VM menyala):
  ```powershell
  & "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" controlvm "<nama VM>" natpf1 "http,tcp,127.0.0.1,8080,,80"
  ```
  Lalu buka `http://localhost:8080` di browser Windows (jika port `8080` sudah dipakai aplikasi lain, ganti `8080` menjadi `8081`).
- **Cara verifikasi:** `curl.exe -sI http://192.168.26.10` (atau `http://localhost:8080`) dari Windows mengembalikan `HTTP/1.1 200 OK`.
- **Sumber:** `docs/guides/FASE2_SETUP_VM.md` Langkah 8 & §G; `docs/architecture/ARCHITECTURE.md` K21 & §9.

---

## Rencana Cadangan Saat Demo (14 Desember 2026)

Seluruh skenario cadangan di bawah memanfaatkan mekanisme yang **sudah ada di desain dan teruji**, tanpa mengubah kode saat hari H:

| Skenario darurat | Dampak | Tindakan langsung saat demo |
|---|---|---|
| **1. API Open-Meteo mati / Wi-Fi kampus putus** | `check_network.sh` atau `fetch_weather.sh` gagal (exit 3/4) | Tidak perlu panik: jalankan `sudo -u weatherflow /opt/weatherflow/scripts/run_pipeline.sh` seperti biasa — pipeline **otomatis** memakai `sample/weather_fallback.json`, menghasilkan `STATUS=DEGRADED`, `DATA_SOURCE=fallback`, dan dashboard tampil utuh dengan badge kuning (justru menjadi bukti nyata keandalan fallback R02/R29). |
| **2. VM integrasi lambat / macet** | Perintah terminal tertunda atau waktu demo 5 menit terancam habis | (a) Nyalakan VM dan buka terminal + browser minimal 15 menit sebelum pukul 08.00; (b) hindari menjalankan uji manual pada menit `58–02` agar tidak tertahan `flock` cron; (c) jika VM perlu di-reboot, semua layanan (`apache2`, `cron`, `ssh`) sudah lolos uji reboot (E2E #18); (d) bila VM utama benar-benar tidak bisa dipakai, beralih ke **VM replika Marvin** (sudah dikonfigurasi di `/opt/weatherflow` branch `main` pada H5) atau tampilkan bukti **23 screenshot wajib (`S01`–`S23`)** di Google Drive tim. |
| **3. Dashboard tidak terbuka dari browser host (`http://192.168.26.10`)** | Adapter Host-Only tidak terjangkau dari Windows | Cek cepat `curl -sI http://localhost` di dalam VM untuk memastikan Apache hidup (`200 OK`). Jika Host-Only bermasalah, aktifkan alternatif **NAT port forwarding** via PowerShell Windows (`VBoxManage.exe controlvm "<nama VM>" natpf1 "http,tcp,127.0.0.1,8080,,80"`) lalu buka `http://localhost:8080` (sesuai `FASE2_SETUP_VM.md` Langkah 8). |
