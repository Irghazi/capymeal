# Rencana Pengerjaan Step-by-Step — CapyMeal (Flutter + Firebase)
**Acuan Utama:** `docs/PRD_CapyMeal.md` (v1.1) & `design/capymeal_ui.figcraft`  
**Tech Stack Terkunci:** **Flutter** (Mobile Android/iOS) + **Firebase** (Auth, Cloud Firestore + Offline Persistence, Storage)  
**Prinsip Pengerjaan:** Modular, Terverifikasi per Fase, dan **Aman untuk Modifikasi di Tengah Jalan** (*Change-Friendly Architecture*).

---

## 1. Strategi Agar Aman Dimodifikasi di Tengah Jalan

Supaya penambahan atau perubahan fitur di tengah pengerjaan tidak merusak kode yang sudah jadi, seluruh proyek mengikuti 4 pagar arsitektur ini:

1. **Pemisahan 3 Layer Ketat (*Clean Architecture Ringan*):**
   - `presentation/` (UI Bento Claymorphism, Animasi, Widget) — mengubah warna/layout/copy **tidak menyentuh logika SAW atau database**.
   - `domain/` (Rumus BMR/TDEE, *Hard Filter*, Mesin SAW, Mode Penyeimbang, Kalkulator Gizi Resep) — pure logic tanpa ketergantungan framework, **100% teruji unit test**.
   - `data/` (Cloud Firestore Repositories, Local Cache / Seed Fallback, `AIServiceInterface`) — mengganti sumber data atau model AI cukup ganti 1 implementasi adapter.
2. **Design Tokens Terpusat:** Semua warna Palet Holst, radius clay, shadow, durasi motion, dan path audio/video dikumpulkan di satu file (`lib/core/theme/capymeal_tokens.dart`). Ubah di 1 tempat $\rightarrow$ semua layar otomatis ikut berubah.
3. **Mock-First untuk Layanan AI & Mode Demo Lokal:** Fitur AI Kamera, AI Resep, dan Koki Kapi dibangun memakai `MockAIService` terlebih dahulu (dan seluruh repository mendukung *local fallback* jika Firebase belum dikonfigurasi), lalu dihubungkan ke API nyata (Gemini / Firebase AI Logic).
4. **Skema & Rules Berversi:** Aturan keamanan Firestore (`firestore.rules`), indeks (`firestore.indexes.json`), dan data seed master (`lib/data/seed/master_seed_data.dart`) dipisahkan rapi sehingga penambahan kriteria/pangan di tengah jalan selalu aman dan terkontrol.

---

## 2. Roadmap Pengerjaan Step-by-Step (8 Fase + Checkpoint Modifikasi)

### Fase 0 — Inisialisasi Flutter, Integrasi Aset & Setup Firebase
**Target:** Fondasi proyek Flutter siap jalan tanpa error, seluruh aset visual/audio terdaftar di `pubspec.yaml`, dan struktur Clean Architecture + konfigurasi Firebase siap dipakai.
- [x] **0.1** Inisialisasi proyek Flutter (`capymeal`) di workspace + struktur folder modular (`lib/core/`, `lib/domain/`, `lib/data/`, `lib/presentation/`).
- [x] **0.2** Pasang dependensi inti di `pubspec.yaml`: `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_fonts`, `video_player`, `audioplayers`, `shared_preferences`, `uuid`, `intl` *(paket Fase 6–7 seperti `image_picker`, `pdf`, `printing`, `flutter_local_notifications`, `home_widget` dipasang tepat saat masuk fasenya)*.
- [x] **0.3** Daftarkan seluruh aset terkunci ke `pubspec.yaml` & `lib/core/constants/asset_paths.dart`.
- [x] **0.4** Siapkan `FirebaseBootstrap`, `firestore.rules`, `firestore.indexes.json`, serta sinkronkan Android ke project Firebase `capymeal-app` (`android/app/google-services.json` + plugin `google-services` v4.6.0, lulus `flutter build apk --debug`).
> **Checkpoint 0 (Ruang Modifikasi):** Pastikan `flutter analyze` bersih, aset terbaca, dan koneksi project Firebase (Auth + Firestore) berhasil terhubung.

---

### Fase 1 — Model Data Firestore, Security Rules & Data Seeding Lokal Indonesia
**Target:** Seluruh model Dart, aturan keamanan `firestore.rules`, dan data awal (7 pola makan, 6 kriteria SAW, 40+ pangan lokal URT, 15+ Tukar Lauk) siap digunakan.
- [x] **1.1** Buat file `firestore.rules` (master read-only untuk user terautentikasi; `users/{uid}/**` hanya bisa diakses oleh pemilik `uid`) & `firestore.indexes.json`.
- [x] **1.2** Buat model & serialisasi Dart (`lib/data/models/`) untuk seluruh koleksi Firestore: `UserProfile`, `HealthConstraint`, `DietPattern`, `SawCriterion`, `SawEvaluation`, `FoodItem`, `FoodLog`, `DailySummary`, `MealSchedule`, `CheatRecoveryPlan`, `Recipe`, `ChatMessage`, `WeeklyProgress`.
- [x] **1.3** Buat modul seeding `lib/data/seed/master_seed_data.dart` + helper `FirestoreSeeder` (7 pantangan, 7 pola makan, 6 kriteria SAW, 42 pangan lokal URT TKPI, 24 substitusi Tukar Lauk, 5 resep kurasi) — terverifikasi 7/7 audit test.
> **Checkpoint 1 (Ruang Modifikasi):** Cek daftar pola makan, kriteria SAW, atau tambahan lauk favorit Indonesia sebelum masuk ke mesin perhitungan.

---

### Fase 2 — Core Engine & Unit Testing (Pure Dart Domain Logic)
**Target:** Seluruh logika perhitungan tervalidasi 100% secara matematis lewat `flutter test` sebelum dihubungkan ke UI.
- [x] **2.1** Implementasi `NutritionCalculator` (Mifflin-St Jeor BMR, TDEE, target kalori & makro + *safety guardrail* lantai BMR & batas penurunan BB aman).
- [x] **2.2** Implementasi `SawDecisionEngine` (Tahap 0 *Hard Filter* + fallback medis, normalisasi bobot $\sum w_j = 1$, matriks dinamis & Cost $C_3$, skor $V_i \rightarrow$ persen `Kecocokan`).
- [x] **2.3** Implementasi `CheatRecoveryCalculator` (surplus `> 200 kkal`, redistribusi 2–3 hari tanpa melanggar lantai BMR).
- [x] **2.4** Implementasi `RecipeNutritionCalculator` (hitung kalori/makro resep deterministik dari `food_items`, tolak bahan halusinasi AI, + `findSafeSubstitutes` Tukar Lauk bebas alergi).
- [x] **2.5** Tulis **Unit Test Lengkap** di `test/domain/fase2_core_engine_test.dart` (15 skenario) — lulus 22/22 test bersama audit Fase 1.
> **Checkpoint 2 (Ruang Modifikasi):** Verifikasi tabel perhitungan SAW untuk laporan UAS RPL; mudah menambah kriteria atau mengubah bobot di sini.

---

### Fase 3 — Design System Bento Claymorphism, Audio/Haptic, Splash & Expanding Nav
**Target:** Semua komponen visual & fondasi interaktif siap pakai sehingga pembuatan 10 layar cepat dan konsisten.
- [x] **3.1** Buat `lib/core/theme/capymeal_tokens.dart` & komponen dasar (`ClayCard`, `ClayInput`, `ClayButton`, `ClayToggle`, `ClayChip`, `ClayProgressBar`, `RollingNumberText`, tipografi `Figtree` + `tabular-nums`, Palet Holst).
- [x] **3.2** Bangun `SoundHapticService`:
  - `playClick()` $\rightarrow$ memutar `sfx_click.mp3` + *light haptic* (terikat toggle Pengaturan).
  - `playChatReply()` $\rightarrow$ memutar `sfx_chat_reply.mp3` (terikat toggle Pengaturan).
  - Hormati `MediaQuery.disableAnimations` (*Reduce Motion*).
- [x] **3.3** Implementasi **Splash Screen Video** (`splashcapymeal.mp4` untuk *cold start* $\rightarrow$ cross-fade `220ms`; *warm start* & *Reduce Motion* bypass langsung).
- [x] **3.4** Bangun komponen reusable **Expanding Label Bottom Navbar** (`Beranda`, `Pola`, `Scan`, `Resep`, `Kapi`, `Atur`) dengan animasi pill `220ms` + `playClick()` dan tata letak anti-overflow hingga lebar `360px`.
> **Checkpoint 3 (Ruang Modifikasi):** Uji rasa klik (`sfx_click`), kehalusan expanding navbar, dan efek claymorphism di layar HP/emulator.

---

### Fase 4 — Autentikasi Firebase, Onboarding & Layar Pola Pilihan (Screen `01`, `02`, `03`, `05`)
**Target:** User bisa mendaftar/login lewat Firebase Auth, mengisi profil gizi & pantangan, mendapatkan rekomendasi pola makan, dan bermain dengan simulator prioritas *live*.
- [x] **4.1** `AuthRepository` (Firebase Auth Email/Password + Google Sign-In dengan *local fallback*) + layar **`01_Masuk`** & **`02_Daftar`** (Bento Clean, meter kekuatan sandi 4 segmen, reset sandi).
- [x] **4.2** Layar **`03_Preferensi`** (Onboarding 4 langkah dengan `<` & `Lewati`, validasi guardrail medis ramah pengguna, Bento `2x2` prioritas, CTA `Temukan Polaku`).
- [x] **4.3** `UserProfileRepository` & `SawRepository` untuk menyimpan profil & *Audit Trail* ke `users/{uid}/saw_evaluations` (Firestore + cache lokal).
- [x] **4.4** Layar **`05_Pola_Pilihan`** (Asymmetric Hero + `Kecocokan`, accordion `disaring`, 6 bar breakdown bersih, slider **`Sesuaikan Prioritas`** dengan animasi **FLIP Live Re-ranking**, kartu `#2/#3`, dan sheet `Riwayat`).
> **Checkpoint 4 (Ruang Modifikasi):** Demo alur lengkap Daftar $\rightarrow$ Onboarding $\rightarrow$ Live Re-Ranking SAW.

---

### Fase 5 — Beranda Bento, Food Tracker Offline-First, Penyeimbang & Pengaturan (Screen `04` & `10`)
**Target:** Aplikasi sudah benar-benar berguna dipakai harian dengan **Cloud Firestore Offline Persistence**.
- [x] **5.1** Layar **`04_Beranda`** sesuai mockup Bento V2 (Asymmetric Hero Sisa Kalori + *Rolling Number Tween*, kartu `Pola Aktif` & `Penyeimbang`, 3 Bento Makro, Kartu Jadwal Berikutnya + *Optimistic Check-Off* `Sudah Makan` & `Tukar Lauk`, dan kartu `Catatan Hari Ini` + sheet tambah makan manual dari 42 pangan lokal URT).
- [x] **5.2** Implementasi **Mode Penyeimbang Otomatis (*Cheat Recovery*)** dengan transisi warna lembut ke `#C88A3B` (`350ms`) saat surplus `> 200 kkal` + redistribusi hari berikutnya tanpa melanggar batas aman dasar.
- [x] **5.3** `DailyTrackerRepository` berbasis **Cloud Firestore Offline Persistence** + jembatan cache lokal `SharedPreferences` (`WidgetSnapshot`) untuk Widget `4x2`.
- [x] **5.4** Layar **`10_Pengaturan`** sesuai Bento V2 (Profil, Bento `2x2` Target Gizi / Pantangan / Pengingat / Penyeimbang, toggle **Suara Klik** & **Suara Kapi AI**, `Getar & Widget 4x2`, status sinkronisasi, dan `Keluar`).
> **Checkpoint 5 (Ruang Modifikasi):** Uji Airplane Mode (matikan internet $\rightarrow$ catat makan $\rightarrow$ nyalakan internet $\rightarrow$ verifikasi otomatis tersinkron ke Firestore).

---

### Fase 6 — Fitur Cerdas AI, Smart Reminder, Progress & PDF (Screen `06`, `07`, `08`, `09`) + In-App Updater
**Target:** Seluruh fitur nilai tambah AI (BangunWebAI `deepseek-v4.1-flash` dengan rotasi 2 API key), evaluasi progres, PDF medis, dan tombol Update in-place berjalan terintegrasi tanpa halusinasi.
- [x] **6.1** Implementasi **`06_Scan_Lauk`** (`image_picker` Kamera/Galeri $\rightarrow$ `CapyMealAiService.scanFoodPhoto` dengan fallback lokal aman $\rightarrow$ Konfirmasi wajib stepper URT `-` / `+` + `+ Item` $\rightarrow$ simpan ke `food_logs` dengan `is_user_confirmed = true`).
- [x] **6.2** Implementasi **`07_Resep`** (Context sisa kuota & pantangan + filter isi kulkas/alat/waktu $\rightarrow$ BangunWebAI JSON bahan $\rightarrow$ kalori dihitung deterministik oleh `RecipeNutritionCalculator` dari `food_items` $\rightarrow$ `Ganti Bahan`, `Catat Masakan`, & `Tukar Hemat`).
- [x] **6.3** Implementasi **`08_Kapi_Chat`** (Injeksi snapshot profil/sisa kalori/pantangan $\rightarrow$ inline action card `Catat` $\rightarrow$ panggil **`SoundHapticService.playChatReply()`** tepat saat balasan Koki Kapi selesai).
- [x] **6.4** Implementasi **Smart Contextual Reminder** (`flutter_local_notifications` untuk jadwal makan & pengingat defisit protein) + **Pembaruan App In-Place** (`app_config/android` Firestore + `FileProvider` APK installer tanpa uninstall) & adaptasi **`10_Pengaturan`** 2-kolom Grid + Modal Blur ala SmartFi dalam style Claymorphism Holst.
- [x] **6.5** Implementasi **`09_Progress`** (Bento Berat Badan & Kepatuhan, grafik garis 4 minggu 1x *Path Draw* `450ms`, kartu `Evaluasi Pola -> Sesuaikan Ulang`, dan **Unduh PDF** laporan ringkas 7/30 hari).
> **Checkpoint 6 (Ruang Modifikasi):** Uji akurasi anti-halusinasi resep, konfirmasi URT kamera, suara respon Koki Kapi, tombol Update APK, dan hasil PDF.

---

### Fase 7 — Home Screen Widget `4x2`, QA Menyeluruh & Paket Sidang UAS RPL
**Target:** Produk siap presentasi UAS RPL tanpa cacat visual maupun fungsional.
- [x] **7.1** Implementasi **Home Screen Widget Layout 1 (`4x2`)** native Android (`CapyMealWidgetProvider.kt`, `capymeal_widget_4x2.xml`, `HomeWidgetBridge`): blok gelap `#314C3B` sisa kalori + progress bar (berubah `#C88A3B` saat Mode Penyeimbang) + `P / K / L`, blok kanan jadwal berikutnya + tombol cepat `Makan`, `Tukar`, dan `Pindai Lauk` (*deep link*).
- [x] **7.2** Pasang **ikon launcher CapyMeal** (5 kepadatan `mipmap-*` + `launch_background.xml` `#F7F3EA`) & Audit Kualitas Visual (`360px`–`430px`, `Reduce Motion`, 0 jargon teknis).
- [x] **7.3** Pengujian RPL menyeluruh (*White-Box* & Widget `flutter test` 59/59 lulus + `flutter analyze` 0 issue + build APK final).
- [x] **7.4** Finalisasi artifak dokumen UAS RPL di `docs/DOKUMEN_UAS_RPL_CapyMeal.md` (Use Case, Activity, Sequence Diagram SAW, ERD Konseptual + Mapping Firestore, Perhitungan Manual SAW, & Matriks Uji).

---

## 3. Protokol Modifikasi di Tengah Jalan (*Change Request Playbook*)

Setiap kali di tengah pengerjaan kita ingin mengubah atau menambahkan sesuatu (misal menambah kriteria baru, mengubah warna/layout kartu, atau menambah fitur kecil), ikuti 4 langkah singkat agar tidak merusak progres:

1. **Catat di PRD (`docs/PRD_CapyMeal.md`):** Update versi PRD (`v1.1`, `v1.2`, dst.) dan tulis perubahan pada bagian terkait.
2. **Identifikasi Dampak Layer:**
   - *Hanya UI/Copy/Warna?* $\rightarrow$ Ubah di `theme/capymeal_tokens` atau layar terkait saja.
   - *Mengubah Rumus/Kriteria?* $\rightarrow$ Ubah di `domain/` + tambahkan 1 unit test baru.
   - *Mengubah Data/Kolom?* $\rightarrow$ Buat file migrasi baru `database/00X_...sql` (jangan edit migrasi lama yang sudah jalan).
3. **Jalankan Uji Regresi:** Pastikan unit test Fase 2 dan layar yang disentuh tetap lulus.
4. **Update Status Checklist** di bawah ini sebelum lanjut ke tugas berikutnya.

---

## 4. Ringkasan Tracker Progres Pengerjaan

| Fase | Fokus Utama | Status | Catatan / Modifikasi |
| :--- | :--- | :---: | :--- |
| **Pra-Fase** | Brainstorming, ERD, Branding, Aset (Logo/Splash/SFX), Mockup FigCraft V2 Bento, PRD | `[x] Selesai` | V2 Bento Clean + istilah non-teknis |
| **Fase 0** | Setup Flutter, Registrasi Aset & Firebase Bootstrap | `[x] Selesai` | Tersinkron ke Firebase `capymeal-app` (lulus `flutter build apk --debug`) |
| **Fase 1** | Model Firestore, `firestore.rules` & Seeding 42 Pangan URT | `[x] Selesai` | Lulus `flutter analyze` + 7/7 audit test |
| **Fase 2** | Core Engine (BMR/TDEE, Hard Filter, SAW, Recovery) + Unit Test | `[x] Selesai` | Lulus 15/15 White-Box test (Total 22/22) |
| **Fase 3** | Design System Bento Claymorphism, Audio/Haptic, Splash & Expanding Nav | `[x] Selesai` | Lulus `flutter analyze` (0 issue) + 15/15 test Fase 3 (Total 37/37) |
| **Fase 4** | Firebase Auth (`Masuk`/`Daftar`), `Preferensi` & `Pola Pilihan` (Live FLIP) | `[x] Selesai` | Lulus `flutter analyze` (0 issue) + 44/44 test (+E2E & 360px) |
| **Fase 5** | Layar `Beranda` Bento, Offline Firestore Tracker, Penyeimbang & `Pengaturan` | `[x] Selesai` | Lulus `flutter analyze` (0 issue) + 49/49 test (+360px & Widget cache) |
| **Fase 6** | AI Kamera, AI Resep Anti-Halusinasi, Koki Kapi Chat, Reminder, PDF & In-App Updater | `[x] Selesai` | BangunWebAI (`deepseek-v4.1-flash`, 2-key failover), Pengaturan 2-kolom ala SmartFi, 56/56 test + APK |
| **Fase 7** | Home Screen Widget `4x2`, QA Final & Paket Sidang UAS RPL | `[x] Selesai` | Widget `4x2` native + ikon launcher + `DOKUMEN_UAS_RPL_CapyMeal.md` + 59/59 test + APK final |
