# Brand, UI/UX, Widget, Logo, dan Animasi Splash — CapyMeal

## 1. Identitas Brand
- **Nama Aplikasi:** CapyMeal
- **Maskot & Logo:** Kapibara (*Toasted Oat*) memakai topi chef (*Warm Cream*) dengan aksen daun sage kecil, gaya *flat vector* mengintip (*peek*) dari sudut kanan-bawah di dalam squircle `#314C3B`.
- **Palet Warna Utama ("Holst" — Warm Sage & Oat):**
  - Canvas Background: `#F7F3EA`
  - Card / Surface Utama: `#FCFBF7`
  - Surface Sekunder & Border Halus: `#E2DED2`
  - Primary Text & CTA: `#314C3B`
  - Primary Accent: `#4C6B55` / `#6D8C73`
  - Muted Text / Effects: `#92AA97` / `#BDC9B8`
  - Maskot Fur & Snout: `#C49666` & `#A4764B` (Mata/Garis: `#223629`)
  - Semantik Diredam: `#C88A3B` (*Cheat Recovery / Amber*), `#B55449` (*Terracotta Warning*)

## 2. Tipografi & Ikonografi
- **UI & Konten App:** `Plus Jakarta Sans` (400, 500, 600; *Sentence case*) + `tabular-nums` untuk angka kalori, gramasi URT, dan skor SAW.
- **Wordmark Splash (Claymorphism):** `Fredoka` (600/700) atau `Nunito` (800) agar sudut huruf membulat dan kenyal (*pillowy*).
- **Ikon:** *Line icons* seragam (Lucide, `18px`, stroke `1.5px`), tanpa emoji di label UI.

## 3. Home Screen Widget — Layout 1 (`4x2`)
- **Kolom Kiri (Baterai Gizi):** Sisa kalori hari ini + progress bar, serta 3 mini bar Protein, Karbo, Lemak (mode normal `#4C6B55`, mode recovery `#C88A3B`).
- **Kolom Kanan (Aksi Makan Berikutnya):** Jadwal & menu rekomendasi SAW terdekat + tombol cepat `[ ✓ Makan ]`, `[ ⇄ Tukar ]`, dan `[ 📷 Scan Lauk AI ]`.

## 4. Storyboard Animasi Splash Screen (`~2.3 Detik`, Cold Start)
1. **`0.0s – 0.55s` (Mengintip & Turun):** Kapibara muncul serong dari sudut kanan-bawah (sesuai logo), menahan pose mengintip `0.2s`, lalu turun ke bawah.
2. **`0.55s – 1.10s` (Lari Masuk):** Kapibara 2D berlari dari sisi kanan ke tengah layar sambil memegang spatula di tangan kanan, lalu lompat kecil menghadap ke depan (diikuti *follow-through* topi chef).
3. **`1.05s – 1.45s` (`Capy` Claymorphism Masuk & Rem):** Teks clay `Capy` melaju dari kiri ke tengah-kiri dengan *speed lines* `#92AA97`, lalu rem depan mendadak (sisi kiri terangkat `+7°`, memantul `-2°`, lalu rata `0°`).
4. **`1.30s – 1.75s` (`Meal` Claymorphism Menabrak):** Teks clay `Meal` meluncur dari kanan, menabrak sisi kanan `Capy` dengan efek kenyal *squash in* (`scaleX: 0.88, scaleY: 1.1`) lalu *stretch out* (`scaleX: 1.06` $\rightarrow$ `1.0`) hingga menyatu di bawah kaki kapibara.
5. **`1.75s – 2.30s` (Lambaian Spatula):** Kapibara mengangkat tangan kanan yang memegang spatula dan melambai 2 kali, lalu transisi mulus ke Dashboard / Onboarding.
- *Warm Start Optimization:* Pembukaan harian berulang menggunakan versi cepat (`~0.5s`) agar tidak mengganggu kecepatan user mencatat makan.
- **Aset Video Final Splash:** `assets/splash/splashcapymeal.mp4` (`480x864`, 30fps, H.264 + AAC, durasi `2.53s`, ukuran `486 KB`).

## 5. Sistem Motion & Micro-Interaction di Dalam App (Premium & Anti-Slop)
- **Motion Tokens Global:**
  - `duration-fast`: `120–160ms` (tap feedback, chip toggle, exit)
  - `duration-base`: `220–280ms` (sheet, tab switch, FLIP card reorder)
  - `duration-data`: `320–450ms` (rolling number tween, progress bar fill, SVG line draw)
  - `easing-enter`: `cubic-bezier(0.22, 1, 0.36, 1)` (ease-out halus); `easing-exit`: `ease-in` lebih cepat.
  - **Aturan Wajib:** GPU-only (`transform`, `opacity`), *cancellable* saat tap cepat, maksimal 1–2 momen gerak per layar, padukan dengan *haptic feedback* ringan, dan hormati `prefers-reduced-motion`.
- **10 Momen Motion Utama:**
  1. **Splash $\rightarrow$ App Cross-Fade (`220ms`)** tanpa kedipan latar putih.
  2. **Onboarding Shared-Axis Slide** + garis progress kontinu + micro-press chip (`scale 0.97`).
  3. **Bottom Nav Active Indicator** + **Container Morph** pada tombol tengah `[Scan]` ke viewfinder kamera.
  4. **Rolling Number Tween (`tabular-nums`)** + pergerakan halus bar kalori & makro (`P/K/L`) saat catat makan.
  5. **Optimistic Check-Off** kartu jadwal berikutnya (centang $\rightarrow$ collapse halus $\rightarrow$ muncul jadwal selanjutnya).
  6. **Cheat Meal Recovery Color Morph (`350ms`)** dari `#4C6B55` ke `#C88A3B` (tenang, tanpa kedip merah).
  7. **Live SAW Re-Ranking (FLIP Layout Animation)** saat slider *What-If* digeser (kartu #1/#2/#3 bertukar posisi mulus + 6 bar kriteria menyesuaikan live + *selection haptic*).
  8. **Accordion Smooth** pada pill *Hard Filter* + rotasi ikon panah `180°`.
  9. **AI Camera Corner Lock + Spring Bottom Sheet** + skeleton shimmer `#EFECE3`/`#E2DED2` + stepper URT *live total*.
  10. **Vertical Cross-Fade Swap** di Tukar Lauk, **Streaming Text + Inline Card Reveal** di Kapi AI, serta **1x Path Draw** pada grafik tren berat badan mingguan.

## 6. Audio Feedback (SFX), Expanding Bottom Nav & Aset Desain FigCraft
- **Aset Audio Terdaftar:**
  - `assets/audio/sfx_click.mp3` — Diputar saat user menekan elemen interaktif (tombol CTA, chip, stepper URT, tab navbar).
  - `assets/audio/sfx_chat_reply.mp3` — Diputar khusus saat **Koki Kapi AI** selesai memberikan respon di halaman chatbot.
- **Aset Logo:** `assets/logo/capymeal_logo.jpg`
- **Style UI & Bottom Navbar (V2 — Clean Bento Grid + Claymorphism):**
  - **Layout:** Modular **Bento Grid** (asymmetric hero tiles + 2-col & 3-col cards) dengan copy ultra-minimal tanpa jargon teknis (`SAW`, `Hard Filter`, `C1–C6`, atau nama file `.mp3` disembunyikan di balik istilah ramah user: *Pola Pilihan*, *89% Kecocokan*, *Sesuaikan Prioritas*, *Pantangan*, *Evaluasi Pola*).
  - **Style:** Tactile Matte **Claymorphism** berbasis Palet 1 ("Holst") (`#F7F3EA`, `#FCFBF7`, `#EFECE3`, `#E7ECE4`, `#314C3B`, `#4C6B55`, `#C49666`).
  - **Bottom Navbar:** Floating clay dock pada seluruh layar utama aplikasi dengan animasi **Expanding Label Pill** (`Beranda`, `Pola`, `Scan`, `Resep`, `Kapi`, `Atur` — `220ms cubic-bezier(0.22, 1, 0.36, 1)`).
- **File Mockup FigCraft (V2 Bento Final):**
  - Sumber editabel: `design/capymeal_ui.figcraft` (10 layar `390x844`: Masuk, Daftar, Preferensi Makan, Beranda, Pola Pilihan, Pindai Lauk, Resep, Koki Kapi, Progress, Pengaturan + Bento Widget `4x2` + 6 komponen Expanding Bottom Nav + Panel Sistem).
  - Preview gambar: `design/capymeal_ui_showcase.png`.
