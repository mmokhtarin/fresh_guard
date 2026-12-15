# FreshGuard: Intelligent Cold Storage Diagnostics (FG-ICSD)

![Flutter](https://img.shields.io/badge/Flutter-3.19%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.3%2B-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Backend-Firebase%20Spark-FFCA28?logo=firebase&logoColor=black)
![AI](https://img.shields.io/badge/AI-Gemini%203.5%20Flash%20Lite-8E75B2?logo=googlegemini&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android%208.0--16-3DDC84?logo=android&logoColor=white)

**Group:** G01_T11 – Byte 67  
**Motto:** *"Precision Engineering, Zero Waste"*  
**Course:** TMA3084 Software Engineering Laboratory (Semester 1, 2026/2027)  
**Faculty:** Faculty of Computer Science and Information Technology (FCSIT), Universiti Malaysia Sarawak (UNIMAS)  
**Lecturer:** Ts. Nurfauza Jali  
**Lab Group 1 Demonstrator:** Mr. Md. Aminul Islam Rakib  
**Client Organisation:** FreshGuard IoT (FEAST 2.0, UNIMAS) - Cik Nur Najla Maisarah Binti Norman & Encik Naim Bin Kamaruzaman  

---

## Project Overview

**FreshGuard (FG-ICSD)** is a mobile-first Android decision-support application built with **Flutter 3.19+ / Dart 3.3+** (Material Design 3), **Provider** state management, **Google Firebase** and the **Google Gemini API (`gemini-3.5-flash-lite`)** routed through a **Cloudflare Worker** serverless proxy.

It replaces twice-daily manual paper temperature logbooks in regional cold storage facilities (targeting 20%–30% annual perishable inventory loss) with:

- **Real-Time 4-Sensor Telemetry (`FR-04`–`FR-06`):** Streams live Temperature (°C), Relative Humidity (%RH), Ethylene (C₂H₄ ppm) and Ammonia (NH₃ ppm) via Cloud Firestore `.snapshots()` (`<1.5s`) with Green / Amber / Red zone stability badges.
- **Automated Threshold Breach Alerting (`FR-07`–`FR-09`):** Dispatches immediate red in-app banners, Android OS push notifications (FCM + `flutter_local_notifications`) and a persistent 12-month incident audit log.
- **Cloud Generative AI Diagnostics & Offline Fallback (`FR-AI-01`–`FR-AI-04`):** Sends anonymised 6-field JSON payloads (zero PII / PDPA 2010 compliant) to `gemini-3.5-flash-lite` via a Cloudflare Worker holding `GEMINI_API_KEY` server-side. Includes a 5-minute local cache, rate limiter (max 5 calls / 10 min) and a **`<200ms` deterministic local heuristic fallback** (`LocalHeuristicEngine`) when offline.
- **Dynamic FEFO Inventory Queue (`FR-10`–`FR-12`):** Automatically deducts `-6 hours` from effective shelf-life per `15 minutes` of critical breach (`BR-03`) and sorts stressed stock to Priority #1 for dispatch.
- **Education for Sustainable Development (`FR-SUS-01`, `NFR-SUS-01`–`05`):**
  - **[SDG 12.3]** Tracks and reports total perishable crates saved from spoilage (`savedFromBreach`).
  - **[SDG 7.3]** Flags compartments whose compressor duty cycle exceeds expected limits by `>15%` for `>=10 minutes`.
  - **Green & Accessible Engineering:** WCAG 2.2 AA contrast (`>=4.5:1`), `>=48 dp` touch targets, `200%` text scaling, release APK `<=30 MB`, cold start `<=2.5s`, `<=2 MB` data per 10-minute session and **RM0/month** free-tier operation.

---

## Team Roster & Module Ownership (Byte 67)

| No. | Name | Matric No. | TSPi Role | Owned Requirements & Screens |
| :-: | :--- | :-: | :--- | :--- |
| 1 | **Muhammad Mokhtarin Bin Dawari** | 105256 | Team Leader & Sustainability Champion | `FR-01`–`FR-03`, `FR-SUS-01` (`UI-01`, `UI-02`, `UI-06`) |
| 2 | **Nur Damia Syazana Binti Sulaili** | 102833 | Development Manager | `FR-AI-01`–`FR-AI-04` (`UI-05` & Cloudflare Worker Proxy) |
| 3 | **Fernandez Rugu** | 104184 | Support Manager | `FR-10`–`FR-12` (`UI-06`, CI/CD & Release APK `v1.0.0`) |
| 4 | **Danial Naseem Iman Bin Zamizan** | 103768 | Quality / Process Manager | `FR-07`–`FR-09` (`UI-04`, Testing & Coverage) |
| 5 | **Ahmad Haziq Irfan Bin Aidi** | 103121 | Planning Manager | `FR-04`–`FR-06`, `NFR-SUS-01` (`UI-03` & Schedule/SRS) |

---

## Repository Structure

```text
fresh_guard/
├── .github/workflows/ci.yml      # GitHub Actions: pub get -> analyze -> test -> coverage
├── cloudflare_worker/            # Serverless AI proxy (GEMINI_API_KEY stored in Edge Secrets)
│   ├── src/index.js              # HTTPS POST /diagnose -> gemini-3.5-flash-lite
│   └── wrangler.toml             # Worker config (zero secrets committed)
├── docs/                         # Proposal PRD, SRS v2.0, SDS v2.0, STD v2.0, Manuals
├── process_forms/                # TSPi Workbooks (LOGT, LOGD, LOGTEST, LOGAI) & Minutes
├── src/                          # Flutter / Dart mobile application project
│   ├── lib/
│   │   ├── main.dart             # App entry point, Firebase init & MultiProvider
│   │   ├── core/                 # Material 3 theme (WCAG 2.2 AA), constants, routes, exceptions
│   │   ├── models/               # Data models (users, rooms, telemetry, incidents, batches, AI)
│   │   ├── repositories/         # Abstract + Firestore repositories
│   │   ├── services/             # DiagnosticService, LocalHeuristicEngine, NotificationService
│   │   ├── providers/            # Provider ChangeNotifiers (Auth, Facility, Telemetry, Incident, FEFO, AI)
│   │   ├── screens/              # UI-01 to UI-06 + 4-tab MainShellScreen
│   │   └── widgets/              # Reusable accessible cards and status/ESD banners
│   └── test/                     # Automated tests (unit ~60%, widget ~30%, integration ~10%)
├── .gitignore                    # Excludes build artifacts, keystores & .env secrets (NFR-02)
└── README.md                     # Project overview & setup guide
