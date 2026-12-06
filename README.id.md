# PC Health Logger

![Platform](https://img.shields.io/badge/platform-Windows-0078D6?logo=windows&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

Mencatat CPU, RAM, dan ruang disk ke file CSV lalu menampilkannya di dashboard web kecil.

## Fitur

- Sampling berkala lewat CIM/WMI - tanpa tool eksternal
- Penyimpanan CSV dengan format angka invariant (aman untuk locale Indonesia yang memakai koma desimal)
- Dashboard web: kartu CPU/RAM/disk terkini, grafik riwayat canvas, pemilih rentang, dan refresh otomatis tiap 5 detik
- Logger dan dashboard terpisah - jalankan salah satu, keduanya, atau bergantian
- Ramah HP: dashboard bisa dibuka dari perangkat apa pun di LAN

## Kebutuhan

- Windows 10/11 dengan Windows PowerShell 5.1
- CIM/WMI tersedia (sudah bawaan Windows)

## Mulai cepat

Jalankan logger di satu terminal:

```powershell
.\logger.ps1
```

Jalankan dashboard di terminal lain:

```powershell
.\Start-Health.ps1
```

Konsol menampilkan `http://localhost:8764/` untuk PC dan `http://<ip-lan>:8764/` untuk HP. Buka salah satunya, grafik akan terisi seiring sampel tercatat.

### Opsi logger.ps1

| Parameter | Default | Keterangan |
| --- | --- | --- |
| `-IntervalSec` | `60` | Jeda antar sampel dalam detik |
| `-Samples` | `0` | Berhenti setelah N sampel (`0` = terus-menerus) |
| `-OutFile` | `data\metrics.csv` | Tujuan file CSV |

```powershell
.\logger.ps1 -Samples 5 -IntervalSec 2   # 5 sampel cepat
```

### Opsi Start-Health.ps1

| Parameter | Default | Keterangan |
| --- | --- | --- |
| `-Port` | `8764` | Port HTTP dashboard |
| `-NoBrowser` | mati | Jangan buka browser otomatis |

## Format CSV

```
timestamp,cpu,ramPercent,diskFreeGb
2026-12-06 12:04:09,8,80,47.43
```

Satu baris per sampel: waktu lokal, CPU %, RAM terpakai %, dan ruang bebas `C:` dalam GB. Angka selalu memakai `.` sebagai pemisah desimal.

## API

| Metode | Endpoint | Keterangan |
| --- | --- | --- |
| `GET` | `/api/info` | IP LAN, port, dan hostname |
| `GET` | `/api/metrics` | `{ "ok": true, "metrics": [{ "t": ..., "cpu": ..., "ram": ..., "diskFreeGb": ... }] }` |

## Data runtime

`data/metrics.csv` adalah **data runtime**: diabaikan git dan tidak pernah ikut di-commit. Hapus file itu untuk mereset riwayat; logger membuatnya kembali lengkap dengan header pada run berikutnya.

## Struktur proyek

```
pc-health-logger/
  Start-Health.ps1        # server dashboard + API
  logger.ps1              # sampler CSV
  server/
    HttpServer.ps1        # server HTTP minimal di atas TcpListener
  public/
    index.html            # dashboard
    css/style.css
    js/app.js             # fetch + grafik canvas
  data/                   # metrics.csv runtime (diabaikan)
  Test-HealthLogger.ps1   # smoke test yang dipakai CI
```

## Pengujian

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-HealthLogger.ps1
```

Smoke test menjalankan logger beberapa sampel, memeriksa baris CSV, menyalakan dashboard di port bebas dengan file metrik yang sudah diketahui, lalu memverifikasi API dan file statis. Skrip yang sama berjalan di CI pada setiap push.

## Lisensi

MIT - lihat [LICENSE](LICENSE).
