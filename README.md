# CapyMeal

**Sistem Pendukung Keputusan (SPK) Pemilihan Pola Makan Berdasarkan Kebutuhan Gizi Menggunakan Metode Simple Additive Weighting (SAW)** — Projek UAS Rekayasa Perangkat Lunak (RPL).

## Fitur Utama
- **SPK Metode SAW + Tahap 0 *Hard Filter* Medis:** Rekomendasi 7 pola makan Indonesia + simulasi prioritas *What-If* live (`05_Pola_Pilihan`) dengan *audit trail* Cloud Firestore.
- **Pelacak Gizi Lokal Ber-URT (*Offline-First*):** 42 pangan lokal Indonesia (TKPI), *Optimistic Check-Off*, `Tukar Lauk` aman alergi, dan **Mode Penyeimbang (*Cheat Recovery*)** otomatis (`04_Beranda`).
- **Asisten AI Terkendali (BangunWebAI `deepseek-v4.1-flash`):** Pemindai lauk kamera wajib konfirmasi takaran (`06_Scan_Lauk`), panduan resep anti-halusinasi dihitung deterministik dari DB (`07_Resep`), serta chatbot kontekstual **Koki Kapi** (`08_Kapi_Chat`).
- **Progress 4 Minggu & Laporan Medis PDF:** Grafik tren berat badan (*Path Draw*) + export laporan ringkas PDF 7/30 hari (`09_Progress`).
- **Home Screen Widget `4x2` Native Android & In-Place APK Updater:** Pantau sisa kalori langsung dari layar beranda HP dan perbarui aplikasi dari GitHub Releases tanpa perlu uninstall (`10_Pengaturan`).

## Menjalankan Proyek Secara Lokal
1. Salin `env.example.json` menjadi `env.json` dan isi API key BangunWebAI.
2. Letakkan konfigurasi Firebase Android di `android/app/google-services.json`.
3. Jalankan aplikasi:
   ```bash
   flutter run --dart-define-from-file=env.json
   ```
4. Build Release APK:
   ```bash
   flutter build apk --release --dart-define-from-file=env.json
   ```

## Dokumentasi
- [PRD CapyMeal](docs/PRD_CapyMeal.md)
- [Dokumen Sidang UAS RPL (Diagram & Matriks Pengujian)](docs/DOKUMEN_UAS_RPL_CapyMeal.md)
- [Rencana Pengerjaan](docs/RENCANA_PENGERJAAN.md)
