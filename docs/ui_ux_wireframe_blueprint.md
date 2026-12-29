# UI/UX Design Blueprint & ASCII Wireframes — CapyMeal
**Disusun dengan:** `ui-ux-pro-max` + `unslop` + Palet Warna 1 ("Holst")  
**Target Frame Figcraft (Mobile):** `390 x 844 px` (Safe Area Top `54px`, Bottom `34px`, Margin Horizontal `16px`, Grid `4px/8px`)

---

## 1. Design Direction (Unslop 5-Line Framework)
- **Product:** Aplikasi mobile SPK pemilihan pola makan metode SAW dan pelacak gizi harian berbasis pangan lokal Indonesia.
- **Character:** Tenang, terukur, dan hangat.
- **World:** Jurnal gizi pagi di atas kertas oat hangat (`#F7F3EA`) dengan tinta hijau hutan (`#314C3B`) dan angka yang presisi.
- **Moments:** (1) Kartu Sisa Kuota & Makro Harian di Beranda, (2) Kartu Ranking SAW dengan Horizontal Breakdown Bar 6 kriteria yang berubah live.
- **Signature Detail:** Label satuan Takaran Rumah Tangga (URT) lokal + maskot **Koki Kapi** yang ekspresinya kontekstual (hanya di Chatbot, Cheat Recovery, dan Empty State).

---

## 2. Design Tokens (Siap untuk Figcraft)

### Color Tokens (Palet 1 "Holst" — Teruji Kontras >= 4.5:1)
| Token | Hex | Kegunaan |
| :--- | :--- | :--- |
| `--bg-canvas` | `#F7F3EA` | Latar belakang utama semua layar |
| `--surface-card` | `#FCFBF7` | Kartu konten utama & bottom sheet |
| `--surface-raised` | `#EFECE3` | Kolom input, chip tidak aktif, baris aktif ringan |
| `--border-hairline` | `#E2DED2` | Garis pemisah & border kartu `1px` |
| `--text-primary` | `#314C3B` | Judul, angka utama, tombol CTA primer (kontras >8:1 di canvas) |
| `--text-secondary` | `#4C6B55` | Subjudul, label penting, aksen grafik aktif |
| `--text-muted` | `#56725C` | Caption, meta, ikon pasif (diturunkan sedikit dari `#6D8C73` agar kontras teks kecil >=4.5:1) |
| `--accent-soft` | `#92AA97` | Track progress pasif, garis grid grafik, aksen sekunder |
| `--mascot-oat` | `#C49666` | Aksen maskot Kapi & badge ringan |
| `--semantic-ok` | `#4C6B55` | Target tercapai / On track |
| `--semantic-recovery` | `#C88A3B` | Mode Cheat Meal Recovery / peringatan ringan |
| `--semantic-alert` | `#B55449` | Alergi / batas medis terlampaui |

### Typography & Spacing Tokens
- **Font UI:** `Plus Jakarta Sans` — Weight `400` (Body), `500` (Label/Button), `600` (Headline/Angka Utama). *Sentence case*, tanpa ALL-CAPS bercelah lebar, tanpa tanda seru.
- **Angka Gizi & SAW:** `tabular-nums` (rata kolom sempurna).
- **Scale:** Caption `12px`, Body `14px`, Card Title `16px`, Page Title `22px`, Hero Figure `32px`.
- **Icons:** **Phosphor Icons (Regular)** atau **Lucide** (`20px`, stroke `1.5px`, tanpa emoji di UI).
- **Touch Targets:** Minimum `48 x 48 px`, jarak antar elemen sentuh minimal `8px`.
- **Radius (Nested):** Bottom Sheet `20px`, Card `16px`, Button/Input `10px`, Chip/Tag `8px`.

---

## 3. Arsitektur Navigasi (Bottom Tab Bar — 5 Item Maksimal)
1. **Beranda** — Sisa kuota gizi, jadwal makan berikut, log harian.
2. **Pola SAW** — Hasil ranking SAW, status *Hard Filter*, Simulator *What-If*.
3. **Scan** *(Tombol Aksen Tengah `#314C3B`)* — Kamera AI pemindai lauk + konfirmasi porsi URT.
4. **Resep** — AI panduan resep berbasis sisa kalori + Tukar Lauk.
5. **Kapi AI** — Chatbot konsultan gizi kontekstual.

*(Progress Mingguan, Export PDF, Pengingat, dan Profil diakses melalui 2 tombol ikon di header kanan-atas Beranda).*

---

## 4. Blueprint Layar Utama (7 Layar)
1. **Onboarding (4 Step Stepper)** — Progress bar tipis, tombol Kembali & Lewati, label eksplisit di atas input, chip Hard Filter, slider bobot SAW 1–5.
2. **Beranda / Dashboard** — Hero Sisa Kalori & 3 Macro Bars, Banner Cheat Recovery (kondisional), Kartu Makan Berikutnya (sinkron Widget 4x2), Log Harian URT.
3. **SPK Pola Makan SAW & Simulator What-If** — Pill Hard Filter, Kartu Ranking #1 dengan 6 Horizontal Bar ($C_1$–$C_6$) berlabel angka langsung, Panel Slider Prioritas Real-Time, daftar Ranking #2–#3.
4. **AI Kamera Pemindai Lauk** — Viewfinder bersih + Bottom Sheet Konfirmasi Porsi per item dengan stepper URT (`-` / `+`) sebelum simpan.
5. **AI Panduan Resep & Tukar Lauk** — Strip konteks sisa gizi, filter Bahan/Alat/Waktu, kartu resep terhitung dari DB, tombol `[Tukar bahan]` dan `[Catat dimakan]`.
6. **Kapi AI (Chatbot Gizi)** — Strip konteks aktif, gelembung chat tenang dengan avatar Kapi, kartu aksi substitusi/resep inline, quick prompt chips.
7. **Progress Mingguan & Export Laporan** — Grafik garis tren BB (1 aksen `#314C3B`), 2 stat card sejajar, kartu saran Re-kalibrasi SAW, CTA Export PDF.
