# PC Health Logger

![Platform](https://img.shields.io/badge/platform-Windows-0078D6?logo=windows&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

Records CPU, RAM and free disk space to a CSV file and shows them in a small web dashboard.

## Features

- Periodic sampling through CIM/WMI - no external tools
- CSV storage with invariant number formatting (safe on Indonesian locale, which uses a decimal comma)
- Web dashboard: current CPU/RAM/disk cards, canvas history chart, range selector and 5-second auto refresh
- Logger and dashboard are independent - run one, the other, or both
- Phone-friendly: the dashboard works from any device on the LAN

## Requirements

- Windows 10/11 with Windows PowerShell 5.1
- CIM/WMI available (built into Windows)

## Quick start

Start the logger in one terminal:

```powershell
.\logger.ps1
```

Start the dashboard in another:

```powershell
.\Start-Health.ps1
```

The console prints `http://localhost:8764/` for the PC and `http://<lan-ip>:8764/` for phones. Open it and the chart fills up as samples are recorded.

### logger.ps1 options

| Parameter | Default | Description |
| --- | --- | --- |
| `-IntervalSec` | `60` | Seconds between samples |
| `-Samples` | `0` | Stop after N samples (`0` = run forever) |
| `-OutFile` | `data\metrics.csv` | CSV destination |

```powershell
.\logger.ps1 -Samples 5 -IntervalSec 2   # quick 5-sample run
```

### Start-Health.ps1 options

| Parameter | Default | Description |
| --- | --- | --- |
| `-Port` | `8764` | HTTP port for the dashboard |
| `-NoBrowser` | off | Do not open the browser automatically |

## CSV format

```
timestamp,cpu,ramPercent,diskFreeGb
2026-12-06 12:04:09,8,80,47.43
```

One row per sample: local timestamp, CPU %, RAM used %, free space on `C:` in GB. Numbers always use `.` as the decimal separator.

## API

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/api/info` | LAN IP, port and hostname |
| `GET` | `/api/metrics` | `{ "ok": true, "metrics": [{ "t": ..., "cpu": ..., "ram": ..., "diskFreeGb": ... }] }` |

## Runtime data

`data/metrics.csv` is **runtime data**: it is ignored by git and never committed. Delete it to reset the history; the logger recreates it with the header on the next run.

## Project structure

```
pc-health-logger/
  Start-Health.ps1        # dashboard + API server
  logger.ps1              # CSV sampler
  server/
    HttpServer.ps1        # minimal HTTP server on TcpListener
  public/
    index.html            # dashboard
    css/style.css
    js/app.js             # fetch + canvas chart
  data/                   # runtime metrics.csv (ignored)
  Test-HealthLogger.ps1   # smoke test used by CI
```

## Testing

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-HealthLogger.ps1
```

The smoke test runs the logger for a few samples, checks the CSV rows, starts the dashboard on a free port with a known metrics file and verifies the API and static files. The same script runs in CI on every push.

## License

MIT - see [LICENSE](LICENSE).
