# Paket Dokumen Rekayasa Perangkat Lunak (UAS RPL) — CapyMeal

**Judul Projek:** Sistem Pendukung Keputusan (SPK) Pemilihan Pola Makan Berdasarkan Kebutuhan Gizi Menggunakan Metode *Simple Additive Weighting* (SAW)  
**Nama Aplikasi:** **CapyMeal** (`com.capymeal.capymeal`)  
**Platform & Stack:** Flutter (Android/iOS) + Firebase (Auth, Cloud Firestore Offline Persistence) + BangunWebAI (`deepseek-v4.1-flash`) + Native Android Widget `4x2` & In-Place APK Updater  
**Referensi Teknis:** `docs/PRD_CapyMeal.md` (v1.1), `design/capymeal_ui.figcraft`, `firestore.rules`

---

## 1. Arsitektur Perangkat Lunak (3-Layer Clean Architecture Ringan)

```mermaid
flowchart TD
    UI["Presentation Layer (10 Layar Bento Claymorphism + Widget 4x2)"]
    STATE["State Controllers (Session, DailyTracker, AppUpdate)"]
    DOMAIN["Domain Layer (Pure Dart: NutritionCalculator, SawDecisionEngine, CheatRecoveryCalculator, RecipeNutritionCalculator)"]
    DATA["Data Layer (Repositories, MasterSeedData 42 Pangan URT, CapyMealAiService)"]
    FB["Firebase Auth + Cloud Firestore (Offline Persistence)"]
    AI["BangunWebAI Router (deepseek-v4.1-flash, 2-Key Failover)"]
    NATIVE["Native Android Bridge (CapyMealWidgetProvider 4x2, FileProvider APK Updater, HttpURLConnection)"]

    UI --> STATE
    STATE --> DOMAIN
    STATE --> DATA
    DATA --> FB
    DATA --> AI
    DATA --> NATIVE
```

---

## 2. Use Case Diagram

```mermaid
flowchart LR
    USER(["Pengguna (User)"])
    ADMIN(["Pengelola Rilis (Firebase Console)"])

    UC1["Masuk / Daftar Akun"]
    UC2["Isi Profil Biometrik, Pantangan & Prioritas"]
    UC3["Lihat & Simulasi Pola Pilihan (SAW Live)"]
    UC4["Catat Makan Harian (Jadwal / Manual URT / Tukar Lauk)"]
    UC5["Pindai Lauk Kamera + Konfirmasi Takaran"]
    UC6["Racik Resep Sesuai Sisa Kuota & Kulkas"]
    UC7["Konsultasi Koki Kapi AI"]
    UC8["Pantau Progress 4 Minggu & Unduh Laporan PDF"]
    UC9["Akses Cepat via Home Screen Widget 4x2"]
    UC10["Cek & Pasang Pembaruan App In-Place"]

    USER --> UC1
    USER --> UC2
    USER --> UC3
    USER --> UC4
    USER --> UC5
    USER --> UC6
    USER --> UC7
    USER --> UC8
    USER --> UC9
    USER --> UC10
    ADMIN --> UC10
```

---

## 3. Activity Diagram — Alur Utama SPK & Pelacakan Gizi

```mermaid
flowchart TD
    START([Mulai]) --> SPLASH["Putar Splash Video (Cold Start)"]
    SPLASH --> AUTH{"Sudah Login?"}
    AUTH -- Tidak --> LOGIN["01_Masuk / 02_Daftar (Firebase Auth)"]
    LOGIN --> ONB_CHK
    AUTH -- Ya --> ONB_CHK{"Profil Gizi Lengkap?"}
    ONB_CHK -- Tidak --> PREF["03_Preferensi (Biometrik, Pantangan, Budget, Prioritas 2x2)"]
    PREF --> GUARD{"Target Aman >= BMR & <= 1 kg/mgg?"}
    GUARD -- Tidak --> ADJUST["Sesuaikan ke Batas Aman Medis"]
    ADJUST --> SAW
    GUARD -- Ya --> SAW["Jalankan Tahap 0 Hard Filter + Mesin SAW"]
    SAW --> POLA["05_Pola_Pilihan (Hero + Breakdown + Live Re-ranking)"]
    ONB_CHK -- Ya --> HOME["04_Beranda (Sisa Kalori, Makro, Jadwal, Log URT)"]
    POLA --> HOME
    HOME --> LOG["Catat Makan (Jadwal / Manual / Scan / Resep / Chat / Widget)"]
    LOG --> SURPLUS{"Surplus > 200 kkal & Penyeimbang Aktif?"}
    SURPLUS -- Ya --> REC["Aktifkan Mode Penyeimbang (Bagi ke 2-3 Hari >= BMR)"]
    SURPLUS -- Tidak --> SYNC["Simpan Firestore Offline + Perbarui Widget 4x2"]
    REC --> SYNC
    SYNC --> DONE([Selesai])
```

---

## 4. Sequence Diagram — Perhitungan SPK SAW & Simulasi Prioritas Live

```mermaid
sequenceDiagram
    actor User
    participant UI as PatternChoiceScreen (05)
    participant Ctrl as CapyMealSessionController
    participant Engine as SawDecisionEngine (Pure Dart)
    participant Repo as SawRepository (Firestore)

    User->>UI: Geser slider prioritas (Budget / Protein / Kalori / Bahan)
    UI->>Ctrl: previewPriorities(nextRatings)
    Ctrl->>Engine: evaluate(input, patterns, criteria)
    Engine->>Engine: Tahap 0 Hard Filter (eliminasi pola melanggar pantangan)
    Engine->>Engine: Normalisasi bobot sum(w_j) = 1.0
    Engine->>Engine: Normalisasi R_ij (Benefit x/max, Cost min/x)
    Engine->>Engine: Hitung V_i = sum(w_j * r_ij) & urutkan peringkat
    Engine-->>Ctrl: SawEvaluation (peringkat #1..#N + daftar disaring)
    Ctrl-->>UI: notifyListeners() (< 5 ms)
    UI->>UI: Animasi bar breakdown & FLIP glide kartu #2/#3 (280 ms)
    User->>UI: Ketuk "Aktifkan / Simpan Penyesuaian"
    UI->>Ctrl: applyPatternSelection(patternId)
    Ctrl->>Repo: saveEvaluation(auditTrail) ke users/{uid}/saw_evaluations
    Repo-->>Ctrl: Tersimpan (Firestore + cache lokal)
```

---

## 5. ERD Konseptual & Pemetaan Cloud Firestore

```mermaid
erDiagram
    USERS ||--o{ SAW_EVALUATIONS : "memiliki"
    USERS ||--o{ DAILY_SUMMARIES : "memantau"
    USERS ||--o{ FOOD_LOGS : "mencatat"
    USERS ||--o{ CHEAT_RECOVERY_PLANS : "mengaktifkan"
    USERS ||--o{ WEEKLY_PROGRESS : "mengevaluasi"
    DIET_PATTERNS ||--o{ SAW_EVALUATIONS : "dinilai_dalam"
    HEALTH_CONSTRAINTS }o--o{ DIET_PATTERNS : "menyaring"
    FOOD_ITEMS ||--o{ FOOD_LOGS : "dirujuk_oleh"
    FOOD_ITEMS ||--o{ CURATED_RECIPES : "menyusun"
```

| Entitas Konseptual | Koleksi Cloud Firestore | Aturan Keamanan (`firestore.rules`) |
| :--- | :--- | :--- |
| Master Pantangan (7) | `health_constraints/{id}` | Read-only untuk user login |
| Master Pola Makan (7 + `A0`) | `diet_patterns/{id}` | Read-only untuk user login |
| Master Kriteria SAW (6) | `saw_criteria/{id}` | Read-only untuk user login |
| Master Pangan Lokal URT (42) | `food_items/{id}` | Read-only untuk user login |
| Master Resep Kurasi (5) | `curated_recipes/{id}` | Read-only untuk user login |
| Konfigurasi Update APK | `app_config/android` | Read publik, write-protected |
| Profil & Pengaturan User | `users/{uid}` | Strict owner (`request.auth.uid == uid`) |
| Audit Trail SAW | `users/{uid}/saw_evaluations/{evalId}` | Strict owner |
| Ringkasan & Jadwal Harian | `users/{uid}/daily_summaries/{yyyy-MM-dd}` | Strict owner |
| Catatan Makan Aktual | `users/{uid}/food_logs/{logId}` | Strict owner |
| Rencana Mode Penyeimbang | `users/{uid}/cheat_recovery_plans/{planId}` | Strict owner |
| Evaluasi Progres Mingguan | `users/{uid}/weekly_progress/{weekId}` | Strict owner |

---

## 6. Contoh Verifikasi Perhitungan Manual SAW (Sinkron dengan Unit Test)

**Skenario Uji:** User tujuan `Turun BB`, budget harian `Rp 35.000`, pantangan `GERD` + `Vegetarian`, prioritas `Budget = 5`, `Kalori = 4`, `Bahan = 4`, `Lambung = 4`, `Makro = 3`, `Rutinitas = 3`.

1. **Tahap 0 — *Hard Filter* Keamanan:**
   - `A2 Tinggi Protein Lokal` $\rightarrow$ **Dieliminasi** (*pantangan: Vegetarian*).
   - `A3 Rendah Karbohidrat` $\rightarrow$ **Dieliminasi** (*pantangan: GERD, Vegetarian*).
   - Lolos evaluasi SAW: `A7 Ekonomis` (`Rp32rb`), `A6 Ramah Lambung` (`Rp40rb`), `A1 Defisit` (`Rp45rb`), `A5 Rendah IG` (`Rp46rb`), `A4 DASH` (`Rp48rb`).
2. **Normalisasi Bobot ($w_j$):**
   $$w_j = \frac{w_{\text{default}, j} \times (p_j / 3)}{\sum_{k=1}^{6} w_{\text{default}, k} \times (p_k / 3)}, \quad \sum_{j=1}^{6} w_j = 1.0000$$
3. **Normalisasi Matriks Keputusan ($r_{ij}$):**
   - Kriteria **Benefit** ($C_1, C_2, C_4, C_5, C_6$): $r_{ij} = \frac{x_{ij}}{\max_i x_{ij}}$.
   - Kriteria **Cost** ($C_3$ Biaya): $\min C_3 = \text{Rp}32.000$ (`A7 Ekonomis`), sehingga:
     - $r_{A7,3} = 32.000 / 32.000 = 1.0000$
     - $r_{A6,3} = 32.000 / 40.000 = 0.8000$
     - $r_{A1,3} = 32.000 / 45.000 = 0.7111$
4. **Skor Preferensi Akhir ($V_i = \sum w_j \cdot r_{ij}$):**
   - `A7 Ekonomis Gizi Seimbang` menempati **Peringkat #1** karena unggul pada Cost $C_3$ ($r = 1.0$), ketersediaan bahan $C_4$, dan keberlanjutan $C_5$, sambil tetap mendukung kondisi `GERD` & `Vegetarian`.

---

## 7. Matriks Pengujian Perangkat Lunak (*White-Box* & *Black-Box*)

### 7.1 Pengujian Otomatis *White-Box* & Widget (`flutter test` — 59/59 Lulus)

| Suite Uji | File Pengujian | Jumlah Kasus | Cakupan Verifikasi | Status |
| :--- | :--- | :---: | :--- | :---: |
| **Fase 1 Data Integrity** | `test/data/fase1_data_audit_test.dart` | 7 | Integritas 7 pantangan, 6 kriteria ($\sum w = 1$), 7 pola makan, 42 pangan URT, 24 substitusi, 5 resep deterministik, serialisasi & `firestore.rules`. | **LULUS** |
| **Fase 2 Core Domain** | `test/domain/fase2_core_engine_test.dart` | 15 | Rumus Mifflin-St Jeor BMR/TDEE, guardrail $\le 1\text{ kg/mgg}$ & lantai BMR, Tahap 0 Hard Filter + fallback `A0`, normalisasi Benefit/Cost SAW, Mode Penyeimbang 2–3 hari, anti-halusinasi resep & Tukar Lauk bebas alergi. | **LULUS** |
| **Fase 3 Design System** | `test/presentation/fase3_design_system_audit_test.dart` | 14 | Token Palet Holst, `Reduce Motion`, `SoundHapticService` (`sfx_click` vs `sfx_chat_reply`), komponen Claymorphism (`>= 48dp`), `ExpandingBottomNav` `360px`, `SplashScreen` cold/warm start. | **LULUS** |
| **Fase 4 Auth, Onboarding & SAW UI** | `test/presentation/fase4_auth_onboarding_pola_audit_test.dart` + `widget_test.dart` | 8 | Validasi `01_Masuk`/`02_Daftar`, kekuatan sandi 4 segmen, guardrail `03_Preferensi`, accordion `disaring`, live slider & FLIP `05_Pola_Pilihan` di `360px`, audit `Riwayat`, dan alur E2E user baru. | **LULUS** |
| **Fase 5 Beranda, Offline & Settings** | `test/presentation/fase5_beranda_tracker_settings_audit_test.dart` | 5 | Jadwal aman alergi, *Optimistic Check-Off*, `Tukar Lauk`, log manual URT, aktivasi Mode Penyeimbang + carry-over hari berikutnya, serta grid 2-kolom & modal blur `10_Pengaturan` di `360px`. | **LULUS** |
| **Fase 6 AI, Updater & PDF** | `test/presentation/fase6_ai_updater_progress_audit_test.dart` | 7 | Failover 2 API key BangunWebAI (`deepseek-v4.1-flash`), deteksi update APK `app_config/android`, wajib konfirmasi URT `06_Scan_Lauk`, anti-halusinasi `07_Resep`, audio `sfx_chat_reply.mp3` `08_Kapi_Chat`, dan verifikasi `%PDF-` `09_Progress`. | **LULUS** |
| **Fase 7 Widget `4x2` & QA Final** | `test/presentation/fase7_widget_qa_audit_test.dart` | 3 | Kelengkapan file native Android Widget `4x2` & 5 mipmap ikon launcher, sinkronisasi `HomeWidgetBridge`, serta navigasi penuh semua layar di viewport `430x932` + `Reduce Motion`. | **LULUS** |

### 7.2 Pengujian *Black-Box* & Kualitas Build
- **Analisis Statis (`flutter analyze`):** **0 error, 0 warning, 0 info**.
- **Audit Bahasa Produk (Copy Hygiene):** **0 istilah teknis** (`SAW`, `Hard Filter`, `C1–C6`, `BMR/TDEE`, `.mp3`) muncul di UI pengguna.
- **Build Android APK:** `flutter build apk --debug --dart-define-from-file=env.json` menghasilkan `build/app/outputs/flutter-apk/app-debug.apk` lengkap dengan Firebase (`capymeal-app`), ikon launcher CapyMeal, Widget `4x2` native, `FileProvider` updater, dan 2 API key BangunWebAI.
