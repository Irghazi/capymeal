# Dataset Terbuka CapyMeal — SPK Pemilihan Pola Makan (Metode SAW)

Folder ini berisi **dua dataset terbuka (open data)** yang sudah dikurasi, dibersihkan, dan diselaraskan dengan skema **Sistem Pendukung Keputusan (SPK) Pemilihan Pola Makan Berdasarkan Kebutuhan Gizi — Metode SAW** milik aplikasi CapyMeal (masing-masing ≥ 100 data asli tanpa data karangan).

---

## 1. Dataset Profil Kebutuhan Gizi & Rekomendasi Pola Makan (`100` Baris)

- **File:**
  - `open_diet_profiles_100.csv`
  - `open_diet_profiles_100.json`
- **Sumber Terbuka:** *Diet Recommendations Dataset* (Kaggle Open Dataset, 1.000 baris asli; mirror terbuka di `https://github.com/thunderstormers/healthfuel/blob/main/diet_recommendations_dataset.csv`).
- **Tujuan di Model SPK SAW:**
  - Mengatasi keterbatasan input tunggal (1 pengguna saat onboarding) dengan menyediakan **100 profil kasus pengguna terbuka** sebagai **data masukan uji & validasi (benchmarking) model SPK SAW**.
  - Setiap baris mempertahankan seluruh kolom asli (`patient_id`, `age`, `gender`, `height_cm`, `weight_kg`, `bmi`, `disease_type`, `severity`, `physical_activity_level`, `daily_caloric_intake`, `cholesterol_mg_dl`, `blood_pressure_mmhg`, `glucose_mg_dl`, `dietary_restrictions`, `allergies`, `weekly_exercise_hours`, `adherence_pct`, `reference_diet_recommendation`) sekaligus menambahkan kolom pemetaan langsung ke engine SPK CapyMeal:
    - `capy_goal_type` (`loseWeight`, `maintain`, `medical`)
    - `capy_activity_level` (`sedentary`, `moderate`, `active`)
    - `capy_health_constraints` (`diabetes`, `hypertension`, `none`)
    - `capy_daily_budget_idr` (`25000`–`55000` IDR)
    - `capy_bmr_kcal`, `capy_tdee_kcal`, `capy_target_kcal` (dihitung dengan rumus Mifflin-St Jeor + batas aman BMR).
- **Distribusi Stratifikasi (Seimbang — 100 Baris):**
  - Kondisi Kesehatan: `None` (25), `Obesity` (25), `Diabetes` (25), `Hypertension` (25)
  - Jenis Kelamin: `Male` (49), `Female` (51)
  - Label Referensi Klinis: `Balanced` (50), `Low_Carb` (25), `Low_Sodium` (25)

---

## 2. Dataset Komposisi Pangan Indonesia Resmi TKPI Kemenkes RI (`120` Baris)

- **File:**
  - `open_tkpi_foods_120.csv`
  - `open_tkpi_foods_120.json`
- **Sumber Terbuka & Lisensi:**
  - **Sumber Primer:** *Tabel Komposisi Pangan Indonesia (TKPI)* — Kementerian Kesehatan Republik Indonesia (`https://www.panganku.org`).
  - **Repositori Terbuka Terkurasi (MIT License):** Purbasari, I. Y., & Anggraeny, F. T. (*UPN "Veteran" Jawa Timur*), `https://github.com/intanypurbasari/food-nutrition` (`data_clean/tkpi_clean.csv`, 1.146 bahan pangan).
- **Tujuan di Model SPK & Tracker Gizi:**
  - Memperkaya basis data pangan lokal CapyMeal (dari 42 item seed awal menjadi **120 bahan pangan terbuka resmi Indonesia**) dengan nilai gizi per 100g: `energy_kcal`, `protein_g`, `fat_g`, `carbohydrate_g`, `fiber_g`, `sodium_mg`, `calcium_mg`, `iron_mg`, `vitamin_c_mg`, serta `completeness_score` (≥ 0.75).
- **Distribusi 9 Kategori Pangan (`120` Item):**
  - `serealia` (18), `umbi berpati` (10), `daging` (16), `ikan/kerang/udang dll` (18), `telur` (8), `kacang-kacangan` (16), `sayuran` (16), `buah` (12), `susu` (6).

---

## Pemetaan ke Kriteria SPK SAW CapyMeal (`C1`–`C6`)

| Kode | Kriteria SAW | Tipe | Pemetaan dari Dataset Terbuka |
| :--- | :--- | :--- | :--- |
| `Stage 0` | Hard Filter Keamanan Medis | Non-kompensatori | `disease_type`, `dietary_restrictions`, `allergies` → `capy_health_constraints` |
| `C1` | Kesesuaian Target Kalori & Tujuan | Benefit | `age`, `gender`, `height_cm`, `weight_kg`, `bmi`, `physical_activity_level` → `capy_target_kcal` & `capy_goal_type` |
| `C2` | Kecocokan Rasio Makronutrisi | Benefit | `capy_goal_type` & komposisi `protein_g`, `carbohydrate_g`, `fat_g` dari TKPI |
| `C3` | Estimasi Biaya Harian | Cost | `capy_daily_budget_idr` vs estimasi biaya harian pola makan |
| `C4` | Ketersediaan Bahan Lokal | Benefit | Ketersediaan bahan pangan lokal pada `open_tkpi_foods_120.csv` |
| `C5` | Tingkat Kepatuhan & Fleksibilitas | Benefit | `adherence_pct` & `weekly_exercise_hours` |
| `C6` | Dukungan Kondisi Kesehatan Sekunder | Benefit | `disease_type` (`Diabetes`, `Hypertension`, `Obesity`), `sodium_mg`, `fiber_g` |
