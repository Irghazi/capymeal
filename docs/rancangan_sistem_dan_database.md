# Rancangan Sistem, Fitur, Metode SAW, Widget, dan Database
**Proyek UAS Rekayasa Perangkat Lunak (RPL)**  
**Kasus:** Sistem Pendukung Keputusan (SPK) Pemilihan Pola Makan Berdasarkan Kebutuhan Gizi (Aplikasi Mobile)  
**Metode SPK:** Simple Additive Weighting (SAW)

---

## 1. Daftar Fitur Final
1. **Manajemen Profil, Kondisi Medis & Kalkulator Gizi (BMR / TDEE / Target Makro)**
2. **Hard Filter Keamanan & Pantangan** *(alergi, halal/vegetarian, diabetes, hipertensi, maag/GERD)*
3. **SPK Pemilihan Pola Makan (Metode SAW)** *(termasuk Simulator "What-If" & Audit Trail)*
4. **Penghitung Gizi Harian (*Food Tracker*)** *(mendukung satuan lokal Indonesia / URT & arsitektur offline-first)*
5. **Tukar Lauk** *(substitusi bahan/menu setara gizi & budget lokal)*
6. **AI Pemindai Lauk via Kamera** *(wajib konfirmasi & edit porsi oleh user sebelum disimpan)*
7. **AI Panduan Resep Masakan Cerdas (*Constraint-Based*)** *(terikat sisa kuota gizi, pola makan SAW, pantangan, alat masak, & bahan tersedia; kalori dihitung deterministik dari database)*
8. **Chatbot Konsultan Gizi Kontekstual** *(membaca profil, hasil SAW, & log harian user)*
9. **Smart Contextual Reminder** *(notifikasi actionable berbasis waktu makan & defisit/surplus makro)*
10. **Mode "Anti-Nyerah" (*Cheat Meal Recovery*)** *(redistribusi surplus kalori secara ringan ke 2–3 hari berikutnya)*
11. **Progress Tracker, Evaluasi Mingguan & Re-kalibrasi SAW + Export Laporan Ringkas**
12. **Home Screen Widget Layout 1 (`4x2`)** *(Kolom Kiri: Sisa Kalori & Progres P/K/L; Kolom Kanan: Saran Menu Berikutnya + Aksi `[✓ Makan]`, `[⇄ Tukar]`, `[📷 Scan Lauk AI]`)*

---

## 2. Alur Onboarding (4 Langkah Singkat)
1. **Data Fisik & Aktivitas:** Jenis kelamin, tanggal lahir, tinggi, berat sekarang, berat target, tingkat aktivitas (+ validasi batas aman kesehatan).
2. **Tujuan & *Hard Filter* Kesehatan:** Tujuan utama (*cutting/bulking/maintain/medical*) + chip alergi/pantangan/penyakit.
3. **Realita Gaya Hidup:** Budget makan harian, gaya makan (*masak/beli/campuran*), alat masak tersedia, jadwal makan.
4. **Prioritas Preferensi (Bobot SAW):** Slider skala 1–5 yang dinormalisasi menjadi bobot $w_1 \dots w_6$.

---

## 3. Rumusan Model SAW
- **Alternatif ($A_i$):** Kandidat Pola Makan (*Defisit Seimbang, Tinggi Protein, Rendah Karbo, DASH, Rendah IG, Ramah Lambung, Ekonomis Seimbang*).
- **Tahap 0 (*Hard Filter*):** Mengeliminasi alternatif yang bertentangan dengan `user_health_constraints` sebelum SAW dijalankan.
- **Kriteria ($C_j$):**
  - $C_1$: Kesesuaian Target Kalori & Tujuan (*Benefit*)
  - $C_2$: Kecocokan Rasio Makronutrisi (*Benefit*)
  - $C_3$: Estimasi Biaya Harian (*Cost*)
  - $C_4$: Kemudahan & Ketersediaan Bahan Lokal (*Benefit*)
  - $C_5$: Tingkat Kepatuhan / *Sustainability* (*Benefit*)
  - $C_6$: Dukungan Kondisi Kesehatan Sekunder (*Benefit*)

---

## 4. Arsitektur & Skema Database (PostgreSQL + SQLite Offline Cache)

```mermaid
erDiagram
    USERS ||--|| USER_PROFILES : memiliki
    USERS ||--o{ USER_HEALTH_CONSTRAINTS : punya_pantangan
    HEALTH_CONSTRAINTS ||--o{ USER_HEALTH_CONSTRAINTS : dirujuk
    HEALTH_CONSTRAINTS ||--o{ DIET_PATTERN_EXCLUSIONS : menyaring
    DIET_PATTERNS ||--o{ DIET_PATTERN_EXCLUSIONS : dikecualikan

    DIET_PATTERNS ||--o{ SAW_PATTERN_SCORES : dinilai_pada
    SAW_CRITERIA ||--o{ SAW_PATTERN_SCORES : menjadi_kriteria
    USERS ||--o{ SAW_EVALUATIONS : menjalankan
    SAW_EVALUATIONS ||--o{ SAW_EVALUATION_DETAILS : menghasilkan
    DIET_PATTERNS ||--o{ SAW_EVALUATION_DETAILS : dievaluasi

    USERS ||--o{ MEAL_SCHEDULES : punya_jadwal
    FOOD_ITEMS ||--o{ MEAL_SCHEDULES : direkomendasikan
    FOOD_ITEMS ||--o{ FOOD_ITEM_CONSTRAINTS : mengandung
    HEALTH_CONSTRAINTS ||--o{ FOOD_ITEM_CONSTRAINTS : memicu
    FOOD_ITEMS ||--o{ FOOD_SUBSTITUTIONS : ditukar_dengan

    USERS ||--o{ FOOD_LOGS : mencatat
    FOOD_ITEMS ||--o{ FOOD_LOGS : dicatat_dari
    RECIPES ||--o{ FOOD_LOGS : dicatat_dari
    RECIPES ||--o{ RECIPE_INGREDIENTS : terdiri_dari
    FOOD_ITEMS ||--o{ RECIPE_INGREDIENTS : bahan_dari

    USERS ||--o{ DAILY_NUTRITION_SUMMARIES : ringkasan_harian
    USERS ||--o{ CHEAT_RECOVERY_PLANS : penyeimbang
    USERS ||--o{ WEEKLY_PROGRESS_LOGS : evaluasi_mingguan
    USERS ||--o{ CHAT_SESSIONS : konsultasi
    CHAT_SESSIONS ||--o{ CHAT_MESSAGES : berisi
    USERS ||--o{ REMINDER_SETTINGS : mengatur
```

### Daftar Tabel (22 Tabel Terpadu dalam 6 Modul)
- **Modul A (User & Filter Kesehatan):** `users`, `user_profiles`, `health_constraints`, `user_health_constraints`.
- **Modul B (SPK Metode SAW):** `diet_patterns`, `diet_pattern_exclusions`, `saw_criteria`, `saw_pattern_scores`, `saw_evaluations`, `saw_evaluation_details`.
- **Modul C (Pangan Lokal, Tukar Lauk & Jadwal):** `food_items`, `food_item_constraints`, `food_substitutions`, `meal_schedules`.
- **Modul D (Tracking Harian & Recovery):** `food_logs`, `daily_nutrition_summaries`, `cheat_recovery_plans`.
- **Modul E (AI Resep Anti-Halusinasi):** `recipes`, `recipe_ingredients`.
- **Modul F (Chatbot, Reminder & Evaluasi):** `chat_sessions`, `chat_messages`, `reminder_settings`, `weekly_progress_logs`.

### Sinkronisasi Offline & Widget `4x2` (SQLite Mobile)
Mobile menyimpan salinan lokal untuk `daily_nutrition_summaries`, `meal_schedules`, `food_items`, dan antrean `food_logs` (`UUID` dibuat di client) sehingga widget tetap dapat menampilkan sisa kalori/makro dan menerima tap `[✓ Makan]` saat offline, lalu disinkronkan ke PostgreSQL ketika koneksi tersedia.
