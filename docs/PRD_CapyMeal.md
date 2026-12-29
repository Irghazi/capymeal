# Product Requirements Document (PRD) — CapyMeal
**Versi:** 1.1 (Tech Stack Locked: Flutter + Firebase)  
**Mata Kuliah:** Rekayasa Perangkat Lunak (RPL) — Projek UAS  
**Platform:** Aplikasi Mobile Flutter (Android / iOS) + Firebase (Auth, Cloud Firestore, Storage)  
**Judul Kasus:** Sistem Pendukung Keputusan (SPK) Pemilihan Pola Makan Berdasarkan Kebutuhan Gizi Menggunakan Metode *Simple Additive Weighting* (SAW)

---

## 1. Ringkasan Eksekutif & Tujuan Produk

### 1.1 Latar Belakang Masalah
Mayoritas pengguna di Indonesia gagal menjaga pola makan sehat karena 4 hambatan utama:
1. Tidak mengetahui kebutuhan kalori & makronutrisi hariannya sendiri (BMR/TDEE).
2. Rekomendasi diet umum tidak mempertimbangkan kondisi medis/alergi (seperti GERD, diabetes, alergi seafood), budget lokal, maupun ketersediaan lauk harian (warteg/masakan rumahan).
3. Pencatatan makan manual terasa merepotkan dan menggunakan satuan asing (*ounce/cup*), bukan Takaran Rumah Tangga (URT) lokal Indonesia.
4. Rasa bersalah saat kalori sesekali berlebih (*cheat meal*) membuat pengguna berhenti di tengah jalan.

### 1.2 Solusi Produk (**CapyMeal**)
**CapyMeal** adalah aplikasi mobile pendamping gizi harian yang menggabungkan:
- **Mesin SPK Metode SAW + *Hard Filter* Medis** di balik layar untuk merekomendasikan pola makan paling sesuai secara matematis dan aman, disajikan ke pengguna dengan antarmuka **Clean Bento Grid + Claymorphism** tanpa jargon teknis.
- **Pelacak Gizi Lokal Ber-URT (*Offline-First*)** yang terhubung langsung ke **Home Screen Widget `4x2`**, **Mode Penyeimbang Otomatis (*Cheat Recovery*)**, dan **Tukar Lauk**.
- **Asisten AI Terkendali (Anti-Halusinasi):** Pemindai lauk kamera dengan konfirmasi porsi wajib, panduan resep berbasis sisa kuota yang gizinya dihitung deterministik dari database, serta chatbot **Koki Kapi** yang membaca konteks harian pengguna.

### 1.3 Ruang Lingkup (*Scope*)
- **In-Scope:** Seluruh 10 layar mobile Flutter, Home Screen Widget Layout 1 (`4x2`), Splash Video (`splashcapymeal.mp4`), Audio SFX (`sfx_click.mp3`, `sfx_chat_reply.mp3`), Firebase Auth (Email + Google Sign-In), Cloud Firestore + Offline Persistence + Shared Widget Cache, Mesin SAW + *Audit Trail*, AI Vision/Resep/Chat (via Firebase AI Logic / Gemini dengan *fallback* manual/offline), Smart Local Notification Reminder, dan Export Laporan Ringkas PDF.
- **Out-of-Scope:** Integrasi API konsultasi dokter langsung pihak ketiga (misal Halodoc — digantikan oleh *Hard Filter* keamanan awal + fitur **Export Laporan Ringkas PDF** untuk dibawa ke tenaga medis), pemesanan makanan (*food delivery*), dan integrasi pembayaran.

### 1.4 Target Output & Kriteria Keberhasilan
| Dimensi | Target Output Terukur |
| :--- | :--- |
| **Akurasi SPK SAW** | Perhitungan BMR, TDEE, *Hard Filter*, normalisasi $R_{ij}$, dan skor $V_i$ lolos 100% unit test dan dapat diaudit lewat riwayat evaluasi (`saw_evaluations`). |
| **Keselamatan Gizi** | 0 pola makan atau resep yang melanggar alergi/pantangan aktif user lolos ke rekomendasi; target kalori harian tidak pernah disarankan di bawah BMR. |
| **Anti-Halusinasi AI** | 100% kalori resep dihitung dari `food_items` di database; 100% hasil scan kamera melewati konfirmasi porsi URT (`is_user_confirmed = true`) sebelum masuk log. |
| **UX & Performa Mobile** | UI 10 layar + Widget `4x2` konsisten dengan mockup `design/capymeal_ui.figcraft`, animasi stabil `60fps`, catat makan & widget tetap berjalan saat *offline*. |

---

## 2. Inventaris Aset & Referensi Terkunci

| Aset | Lokasi File | Spesifikasi |
| :--- | :--- | :--- |
| **Logo & Maskot** | `assets/logo/capymeal_logo.jpg` | Kapibara *Toasted Oat* bertopi chef + daun sage di squircle `#314C3B`. |
| **Video Splash** | `assets/splash/splashcapymeal.mp4` | `480 x 864`, 30fps, H.264 + AAC, `2.53 detik`, `486 KB`. |
| **Sound Klik UI** | `assets/audio/sfx_click.mp3` | Diputar saat menekan elemen interaktif (jika toggle *Suara Klik* aktif). |
| **Sound Respon Chat** | `assets/audio/sfx_chat_reply.mp3` | Diputar khusus saat **Koki Kapi** selesai mengirim balasan chat. |
| **Mockup UI FigCraft** | `design/capymeal_ui.figcraft` | V2 Clean Bento Grid + Claymorphism (10 layar `390x844` + Widget `4x2` + Nav). |
| **Preview Visual** | `design/capymeal_ui_showcase.png` | Referensi visual final untuk seluruh implementasi layar. |

---

## 3. Spesifikasi Fitur Fungsional (10 Layar + Widget `4x2`)

### 3.1 Layar `01_Masuk` & `02_Daftar` (Autentikasi)
- **Fungsi:** Registrasi akun baru dan login pengguna (Email + Kata sandi, serta opsi cepat Google OAuth).
- **Aturan Bisnis:**
  - Setiap field wajib memiliki label terlihat di atas input (`Email`, `Kata sandi`, `Nama`, `Ulangi kata sandi`).
  - Password minimal 8 karakter dengan indikator kekuatan 4 segmen + label teks (*Lemah/Sedang/Kuat*) dan tombol `Lihat/Sembunyikan`.
  - Mendukung *paste* dan *password manager* OS.
  - User baru setelah `Buat Akun` otomatis diarahkan ke `03_Preferensi` (Onboarding 4 langkah); user lama langsung ke `04_Beranda`.

### 3.2 Layar `03_Preferensi` (Onboarding 4 Langkah & Kalkulator Gizi)
- **Alur 4 Langkah Singkat:**
  1. **Biometrik & Aktivitas:** Jenis kelamin, tanggal lahir, tinggi (cm), berat sekarang (kg), berat target (kg), tingkat aktivitas harian.
  2. **Tujuan & Pantangan:** Tujuan utama (*Turun BB, Naik Otot, Jaga Berat, Medis*) + chip pantangan/alergi (*Halal, Seafood, GERD, Gula/Diabetes, Rendah Garam, Vegetarian, Laktosa*).
  3. **Gaya Hidup:** Budget makan harian (Rp), kebiasaan (*Masak, Warteg/Beli, Campuran*), alat masak (*Rice cooker, Teflon, Lengkap*), jadwal makan utama.
  4. **Prioritas Utama (Bento `2x2`):** 4 slider prioritas skala `1–5` (*Budget*, *Target Kalori*, *Bahan Lokal*, *Fleksibel*) + ringkasan *Target Harian* + CTA **`Temukan Polaku`**.
- **Guardrail Medis:** Jika user memasukkan target penurunan > `1 kg/minggu` atau target kalori < BMR, sistem menampilkan peringatan batas aman dan menyesuaikan rekomendasi ke rentang sehat.
- **User Freedom:** Tersedia tombol `<` (*Kembali*) dan `Lewati` (menggunakan bobot default).

### 3.3 Layar `04_Beranda` (Dashboard Bento & Pelacak Harian)
- **Struktur Bento Grid:**
  - **Baris 1 (Asymmetric Hero):** Kartu gelap `#314C3B` menampilkan **Sisa Kalori Hari Ini** (bukan total terpakai) + progress bar + rasio terpakai/target; berdampingan dengan 2 kartu tumpuk (**Pola Aktif** & **Mode Penyeimbang** jika aktif).
  - **Baris 2 (3-Col Macro Bento):** Progres `Protein`, `Karbo`, dan `Lemak` (gram aktual vs target).
  - **Baris 3 (Jadwal Berikutnya):** Saran menu terdekat sesuai pola aktif + tombol **`Sudah Makan`** (1-klik catat log) & **`Tukar`** (buka substitusi setara gizi).
  - **Baris 4 (Catatan Hari Ini):** Kartu ringkas log makan hari itu (dengan satuan URT) + akses tambah log manual.
- **Offline-First:** Penambahan log dan aksi `Sudah Makan` langsung ditulis melalui **Cloud Firestore Offline Persistence** (dengan `UUID` klien) sekaligus memperbarui cache `home_widget` secara instan, lalu otomatis tersinkron ke Cloud Firestore ketika koneksi kembali tersedia.

### 3.4 Layar `05_Pola_Pilihan` (SPK Metode SAW & Simulator *Sesuaikan Prioritas*)
- **Struktur Bento Grid:**
  - **Baris 1 (Asymmetric Hero):** Kartu `#314C3B` pola peringkat #1 (`Ekonomis Seimbang`, estimasi biaya/hari, rasio makro) + kartu skor **`89% Kecocokan`** dilengkapi badge **`2 disaring`** (accordion melihat pola yang tereliminasi karena alergi/medis).
  - **Baris 2 (6 Horizontal Breakdown Bars):** Menampilkan skor 6 kriteria dengan label ramah pengguna (`Kalori`, `Makro`, `Budget`, `Bahan`, `Rutinitas`, `Lambung`) beserta nilai angka langsung (`0–100`).
  - **Baris 3 (`Sesuaikan Prioritas`):** Slider interaktif untuk simulasi *What-If*. Menggeser slider langsung menghitung ulang skor SAW secara *real-time* dan menukar posisi kartu peringkat #1, #2, #3 secara mulus (*FLIP animation*).
  - **Baris 4 (Alternatif Lain):** Kartu Bento `#2` & `#3` untuk melihat perbandingan atau langsung mengaktifkan pola lain.
- **Audit Trail:** Setiap kali user menerapkan perubahan pola/bobot, sistem menyimpan snapshot bobot, daftar pola lolos/gugur, dan rincian skor ke `saw_evaluations` & `saw_evaluation_details`.

### 3.5 Layar `06_Scan_Lauk` (AI Pemindai Lauk Kamera + Konfirmasi URT)
- **Alur Kerja:**
  1. User membidik makanan di viewfinder (atau memilih dari `Galeri`).
  2. Foto dikirim ke backend Vision AI $\rightarrow$ mengembalikan daftar item lauk + estimasi gram/URT + tingkat keyakinan (*confidence*).
  3. **Bottom Sheet Konfirmasi** muncul menampilkan total kalori, daftar item dengan **Stepper URT (`-` / `+`)** (misal `1 centong`, `1 potong`, `1 sendok`), serta tombol `+ Item` (jika ada lauk terlewat) dan **`Simpan Log`**.
- **Aturan Wajib:** Data tidak boleh langsung masuk `food_logs` tanpa user menekan `Simpan Log` (`is_user_confirmed = true`). Jika offline/API gagal, tampilkan fallback langsung ke pencarian pangan lokal manual.

### 3.6 Layar `07_Resep` (AI Panduan Resep Cerdas & Tukar Lauk)
- **Constraint-Driven Context:** Otomatis membaca **Sisa Kuota Hari Ini**, **Pola Aktif**, **Pantangan/Alergi**, **Bahan Isi Kulkas**, **Alat Masak**, dan **Batas Waktu/Budget**.
- **Mekanisme Anti-Halusinasi Gizi:**
  - AI hanya menghasilkan struktur JSON berisi judul, langkah masak, dan daftar `{food_item_id / nama_bahan, quantity_g, urt_display}`.
  - Backend memetakan setiap bahan ke tabel `food_items` dan **menghitung total kalori, protein, karbo, lemak secara deterministik** (tidak mengambil angka kalori mentah dari AI).
- **Integrasi Aksi:** Tombol **`Ganti Bahan`** (terhubung ke `food_substitutions`), **`Catat Masakan`** (1-klik masuk `food_logs`), serta kartu **Tukar Hemat** di bawahnya (substitusi lauk lokal setara gizi & lebih ekonomis).

### 3.7 Layar `08_Kapi_Chat` (Koki Kapi — Chatbot Konsultan Gizi Kontekstual)
- **Context Injection:** Setiap permintaan chat otomatis menyertakan snapshot ringkas (pola aktif, sisa kalori/makro hari ini, pantangan medis/alergi) agar jawaban Koki Kapi akurat & personal.
- **Inline Action Card:** Jika Koki Kapi menyarankan menu alternatif, muncul kartu aksi langsung di dalam gelembung chat dengan tombol **`Catat`** untuk langsung menyimpan ke log harian.
- **Audio Trigger:** Tepat saat balasan Koki Kapi selesai diterima, sistem memutar `assets/audio/sfx_chat_reply.mp3` (apabila toggle *Suara Kapi AI* aktif).

### 3.8 Layar `09_Progress` (Evaluasi Mingguan & Export Laporan Medis)
- **Bento Grid:** Kartu gelap perubahan berat badan (`-1.8 kg`), kartu tingkat kepatuhan (`86%`), grafik garis tren berat badan 4 minggu (1 garis aksen `#314C3B`), kartu **`Evaluasi Pola`** (`Sesuaikan Ulang` saat berat stagnan $\ge 2$ minggu atau kepatuhan rendah), dan kartu **`Laporan Medis`** (`Unduh PDF` ringkasan 7/30 hari asupan, makro, pantangan, dan riwayat pola).

### 3.9 Layar `10_Pengaturan` (Bento Settings)
- **Isi Modul:**
  - Kartu Profil Ringkas (`Ubah` data fisik & budget).
  - **Bento `2x2`:** `Target Gizi`, `Pantangan` (*Hard Filter*), `Pengingat` (*Smart Contextual Reminder* jam makan + defisit protein), `Penyeimbang` (*Cheat Meal Recovery* otomatis).
  - **Kartu Suara & Widget:** Toggle `Suara Klik` (`sfx_click.mp3`), Toggle `Suara Kapi AI` (`sfx_chat_reply.mp3`), dan pengaturan `Getar & Widget 4x2`.
  - **Baris Bawah:** Indikator status sinkronisasi offline (`Tersinkron`) & tombol **`Keluar`** (Log out).

### 3.10 Home Screen Widget Layout 1 (`4x2`)
- **Kolom Kiri (Blok Gelap `#314C3B`):** Sisa kalori hari ini, progress bar, dan ringkasan `P / K / L`.
- **Kolom Kanan (`#FCFBF7`):** Jadwal makan berikutnya + tombol cepat **`Makan`** (catat langsung ke SQLite lokal), **`Tukar`** (*deep link* `capymeal://swap`), dan **`Pindai Lauk`** (*deep link* `capymeal://scan`).
- **State Dinamis:** Jika Mode Penyeimbang aktif, aksen bar beralih lembut ke *Warm Amber* `#C88A3B`.

---

## 4. Spesifikasi Logika & Perhitungan Matematis

### 4.1 Kalkulator Kebutuhan Gizi (BMR, TDEE, & Target Makro)
1. **Basal Metabolic Rate (Mifflin-St Jeor):**
   - Laki-laki: $\text{BMR} = (10 \times \text{BB}_{\text{kg}}) + (6.25 \times \text{TB}_{\text{cm}}) - (5 \times \text{Usia}) + 5$
   - Perempuan: $\text{BMR} = (10 \times \text{BB}_{\text{kg}}) + (6.25 \times \text{TB}_{\text{cm}}) - (5 \times \text{Usia}) - 161$
2. **Total Daily Energy Expenditure (TDEE):**
   - $\text{TDEE} = \text{round}(\text{BMR} \times f_{\text{aktivitas}})$
   - $f_{\text{aktivitas}} \in \{1.20\text{ (Sedentari)},\; 1.375\text{ (Ringan)},\; 1.55\text{ (Sedang)},\; 1.725\text{ (Berat)}\}$
3. **Target Kalori Harian ($K_{\text{target}}$):**
   - *Turun BB:* $\max(\text{BMR},\; \text{TDEE} - 300\text{ s.d. }500)$
   - *Jaga BB / Medis:* $\text{TDEE}$
   - *Naik Otot:* $\text{TDEE} + 300$
4. **Target Makro (gram):** Berdasarkan rasio pola makan terpilih $(p_K, p_P, p_L)$ dengan $p_K + p_P + p_L = 100\%$:
   - $\text{Protein (g)} = \text{round}\left(\frac{K_{\text{target}} \times p_P}{4}\right)$, $\text{Karbo (g)} = \text{round}\left(\frac{K_{\text{target}} \times p_K}{4}\right)$, $\text{Lemak (g)} = \text{round}\left(\frac{K_{\text{target}} \times p_L}{9}\right)$

### 4.2 Algoritma SPK Metode SAW (*Simple Additive Weighting*)

#### Tahap 0: *Hard Filter* Keamanan
Sebelum matriks SAW dibentuk, seluruh alternatif $A_i \in \text{diet\_patterns}$ diperiksa terhadap `user_health_constraints` melalui tabel `diet_pattern_exclusions`:
- Alternatif yang memiliki kecocokan larangan ditandai `is_filtered_out = true` beserta `filter_reason` dan **dieliminasi** dari perhitungan normalisasi SAW.
- *Fallback Edge Case:* Jika seluruh pola tereliminasi karena kombinasi medis ekstrem, sistem menampilkan pola dasar `Gizi Seimbang Medis` disertai catatan anjuran konsultasi tenaga gizi.

#### Daftar Alternatif ($A_1 \dots A_7$) & Kriteria ($C_1 \dots C_6$)
- **Alternatif:** `A1` Defisit Kalori Seimbang, `A2` Tinggi Protein Lokal, `A3` Rendah Karbohidrat, `A4` DASH (Rendah Natrium), `A5` Rendah Indeks Glikemik, `A6` Ramah Lambung (GERD), `A7` Ekonomis Gizi Seimbang.
- **Kriteria:**

| Kode Internal | Label di UI | Tipe Atribut | Sumber Nilai Matriks ($x_{ij}$) |
| :--- | :--- | :--- | :--- |
| $C_1$ | `Kalori` | **Benefit** | Skor kedekatan `calorie_delta` pola terhadap tujuan & TDEE user (`1–100`) |
| $C_2$ | `Makro` | **Benefit** | Skor kesesuaian rasio `P/K/L` pola dengan aktivitas & tujuan user (`1–100`) |
| $C_3$ | `Budget` | **Cost** | Estimasi biaya makan harian pola (`estimated_daily_cost_idr`, dalam Rp; semakin murah semakin tinggi nilai normalisasinya) |
| $C_4$ | `Bahan` | **Benefit** | Skor ketersediaan bahan lokal & kesesuaian gaya makan/alat masak user (`1–100`) |
| $C_5$ | `Rutinitas` | **Benefit** | Skor tingkat keberlanjutan (*sustainability*) & fleksibilitas jadwal (`1–100`) |
| $C_6$ | `Lambung` / `Kesehatan` | **Benefit** | Skor dukungan kondisi medis ringan user (serat, rendah asam/pedas, IG, natrium; `1–100`) |

#### Langkah Perhitungan SAW
1. **Normalisasi Bobot Preferensi ($w_j$):** Dari input slider user ($p_j \in [1..5]$) + bobot dasar tujuan:
   $$w_j = \frac{p_j}{\sum_{k=1}^{6} p_k}, \quad \text{sehingga } \sum_{j=1}^{6} w_j = 1$$
2. **Normalisasi Matriks Keputusan ($r_{ij}$)** untuk seluruh alternatif lolos *Hard Filter*:
   - Kriteria **Benefit** ($C_1, C_2, C_4, C_5, C_6$):
     $$r_{ij} = \frac{x_{ij}}{\max_i x_{ij}}$$
   - Kriteria **Cost** ($C_3$):
     $$r_{ij} = \frac{\min_i x_{ij}}{x_{ij}}$$
3. **Nilai Preferensi Akhir ($V_i$):**
   $$V_i = \sum_{j=1}^{6} w_j \cdot r_{ij}$$
4. **Penyajian ke UI:** Diurutkan dari $V_i$ terbesar ke terkecil. Nilai `round(V_i * 100)` ditampilkan sebagai persentase **`Kecocokan`** (contoh: $V_1 = 0.892 \rightarrow \mathbf{89\%}$).

#### Contoh Verifikasi Numerik (Acuan Unit Test)
Misalkan user memiliki bobot ter-normalisasi $W = [0.22, 0.18, 0.25, 0.15, 0.10, 0.10]$ dan 3 kandidat tersisa (`A7 Ekonomis`, `A1 Defisit`, `A2 Tinggi Protein`) dengan biaya $C_3 = [\text{Rp}32.000,\; \text{Rp}45.000,\; \text{Rp}54.000]$:
- Nilai minimum Cost $C_3 = 32.000$.
- Normalisasi $r_{i,3}$: `A7` $= 32000/32000 = 1.000$, `A1` $= 32000/45000 = 0.711$, `A2` $= 32000/54000 = 0.593$.
- Setelah dikalikan bobot $W$ dan dijumlahkan dengan $r_{i,1}, r_{i,2}, r_{i,4}, r_{i,5}, r_{i,6}$, `A7 Ekonomis` menghasilkan $V_{A7} \approx 0.892$ (**89%**, Peringkat #1), `A1` $\approx 0.841$ (**84%**, #2), `A2` $\approx 0.798$ (**80%**, #3).

### 4.3 Logika Mode Penyeimbang (*Cheat Meal Recovery*)
- **Pemicu:** Surplus harian $\Delta = \text{consumed\_calories} - \text{effective\_target\_calories} > 200\text{ kkal}$.
- **Distribusi:** Jika user mengaktifkan penyeimbang otomatis, $\Delta$ dibagi rata ke $N = 2$ hari (atau $N = 3$ jika $\Delta > 500\text{ kkal}$):
  $$\text{deduction\_per\_day} = \min\left(\lceil \Delta / N \rceil,\; K_{\text{target}} - \text{BMR}\right)$$
- **Batas Aman:** `effective_target_calories` hari berikutnya **tidak pernah turun di bawah BMR**.

### 4.4 Logika Penghitungan Gizi Resep (Anti-Halusinasi)
$$\text{Total Gizi} = \sum_{m=1}^{M} \left(\frac{\text{quantity\_g}_m}{\text{urt\_weight\_g}_m}\right) \times \text{nutrition\_per\_urt}_m$$
Diterapkan konsisten untuk kalori, protein, karbohidrat, dan lemak pada seluruh resep di tabel `recipes` + `recipe_ingredients`.

---

## 5. Spesifikasi UI/UX, Motion & Audio

### 5.1 Sistem Visual (V2 Clean Bento Grid + Claymorphism • Palet Holst)
- **Kanvas & Surface:** Background `#F7F3EA`, Clay Card `#FCFBF7`, Raised/Input `#EFECE3`, Sage Tint `#E7ECE4`, Focal Dark `#314C3B`, Accent `#4C6B55`, Kapi Oat `#C49666`, Recovery `#FDF5E8` / `#C88A3B`, Alert `#FAEEEC` / `#B55449`, Divider `#E2DED2`.
- **Claymorphism Elevation Preset:**
  - *Card:* `cornerRadius 24–28px`, `dropShadow (#314C3B1F, 0 10 r20)`, dual `innerShadow` (`#FFFFFFE6` kiri-atas, `#C8C1B055` kanan-bawah).
  - *Recessed Input:* `cornerRadius 15–16px`, `fill #EFECE3`, `innerShadow` dalam kiri-atas (`#C8C1B066`).
  - *Primary CTA / Active Nav Pill:* `fill #314C3B`, `cornerRadius 18–22px`, `dropShadow (#314C3B3D, 0 8 r16)`.
- **Tipografi & Aksesibilitas:** Font `Figtree` (`400/500/600/700`, *Sentence case*, `tabular-nums` pada angka). Kontras teks $\ge 4.5:1$, touch target $\ge 48\text{dp}$, safe area atas `44–54px` & bawah `34px`, 0 emoji pada ikon struktural (gunakan ikon garis seragam).
- **Kamera & Bahasa Produk:** Seluruh label layar bebas dari istilah teknis (`SAW`, `Hard Filter`, `C1–C6`, `.mp3`, `SQLite`) dan minim teks panjang.

### 5.2 Expanding Label Bottom Navbar
- Terpasang konsisten di seluruh layar utama aplikasi (`Beranda`, `Pola`, `Scan`, `Resep`, `Kapi`, serta state `Atur` di Pengaturan).
- Tab aktif melebar mulus (`48px` $\rightarrow$ `122px`, `220ms cubic-bezier(0.22, 1, 0.36, 1)`) menjadi pill clay `#314C3B` berisi ikon + label `#F7F3EA`; 4 tab non-aktif berupa ikon clay `48x48px` `#EFECE3`.

### 5.3 Matriks Animasi, Motion & Audio Feedback
| Momen | Animasi / Motion | Audio & Haptic |
| :--- | :--- | :--- |
| **Cold Start Splash** | Putar `splashcapymeal.mp4` (`2.53s`) $\rightarrow$ cross-fade `220ms` ke layar tujuan (*Warm start* skip langsung). | Audio bawaan video splash. |
| **Tap Tombol / Chip / Tab** | Micro-press `scale(0.97)` (`120ms`) + Expanding Label Pill (`220ms`). | `sfx_click.mp3` + *Light Haptic* (hormati toggle Pengaturan). |
| **Catat Makan / Cek Jadwal** | *Rolling Number Tween* (`320ms`) + bar makro bergerak halus + *Optimistic Check-Off* kartu jadwal. | `sfx_click.mp3` + *Success Haptic* saat target tercapai. |
| **Geser Slider Prioritas** | 6 bar kriteria menyesuaikan live (`180ms`) + **FLIP Layout Re-ranking** (`280ms`) saat urutan pola berubah. | *Selection Haptic Tick* tiap skala. |
| **Mode Penyeimbang Aktif** | Transisi warna lembut `#4C6B55` $\rightarrow$ `#C88A3B` (`350ms`). | Tanpa suara agresif. |
| **Scan Kamera AI** | Corner brackets mengunci + *Spring Bottom Sheet* (`260ms`) + skeleton shimmer `#EFECE3`. | `sfx_click.mp3` saat shutter & stepper URT. |
| **Respon Koki Kapi AI** | 3 titik mengetik halus $\rightarrow$ streaming teks $\rightarrow$ *inline action card* fade-in. | **`sfx_chat_reply.mp3`** tepat saat respon AI selesai. |
| **Grafik Tren Berat Badan** | *SVG Path Draw* 1x dari kiri ke kanan (`450ms`). | — |

*(Seluruh animasi hanya menggunakan `transform`/`opacity`, bersifat cancellable, dan otomatis dimatikan/disederhanakan bila OS mengaktifkan `Reduce Motion`).*

---

## 6. Arsitektur Sistem & Skema Database (Flutter + Firebase)

### 6.1 Arsitektur Teknis
- **Mobile Client (Flutter):** Clean Architecture ringan (`presentation/` $\rightarrow$ `domain/` $\rightarrow$ `data/`), UI Bento Grid Claymorphism, `video_player` Splash, `audioplayers` SFX, `home_widget` untuk Widget `4x2`, `flutter_local_notifications` untuk Smart Reminder, dan `pdf`/`printing` untuk Export Laporan Medis.
- **Backend-as-a-Service (Firebase):**
  - **Firebase Authentication:** Email/Password + Google Sign-In.
  - **Cloud Firestore:** Database NoSQL *real-time* dengan **Offline Persistence aktif** (`persistenceEnabled: true`) serta **Firestore Security Rules** ketat (`request.auth.uid == uid`).
  - **Firebase Storage:** Menyimpan foto hasil pemindaian lauk kamera (opsional/terkompresi).
  - **Layanan AI (Mock-First $\rightarrow$ Firebase AI Logic / Gemini API):** Abstraksi lewat `AIServiceInterface` agar mudah diuji offline/mock dan diganti tanpa menyentuh UI.

### 6.2 Pemetaan ERD Konseptual $\rightarrow$ Struktur Koleksi Cloud Firestore
*(Diagram ERD relasional pada `docs/rancangan_sistem_dan_database.md` tetap menjadi model konseptual laporan UAS RPL, yang diimplementasikan ke struktur koleksi NoSQL berikut agar hemat read & optimal untuk mobile):*

1. **Koleksi Master (Read-Only untuk User, di-seed di Fase 1):**
   - `health_constraints/{constraintId}` — 7 master pantangan/alergi.
   - `diet_patterns/{patternId}` — 7 alternatif pola makan ($A_1$–$A_7$), mencakup `calorie_delta_kcal`, `macro_ratios`, `estimated_daily_cost_idr`, `excluded_constraints[]` (*Hard Filter*), dan `base_criteria_scores`.
   - `saw_criteria/{criterionId}` — 6 kriteria SAW ($C_1$–$C_6$) beserta `ui_label` ramah pengguna, `attribute_type`, dan `default_weight`.
   - `food_items/{foodId}` — 40+ pangan lokal Indonesia ber-URT (TKPI), mencakup `trigger_constraints[]` dan daftar `substitutes[]` untuk fitur Tukar Lauk.
   - `curated_recipes/{recipeId}` — Resep kurasi awal + daftar `ingredients[]` yang merujuk `food_items`.
2. **Koleksi Per Pengguna (`users/{uid}/...`):**
   - `users/{uid}` — Akun, profil biometrik + BMR/TDEE/target makro, `health_constraints[]`, `active_pattern_id`, serta `settings` (`sound_click`, `sound_chat`, `haptic`, `auto_recovery`, `reminders`).
   - `users/{uid}/saw_evaluations/{evalId}` — *Audit trail* setiap perhitungan SAW (`trigger_type`, `weights_snapshot`, `selected_pattern_id`, `results[]`).
   - `users/{uid}/daily_summaries/{yyyy-MM-dd}` — **1-Read dokumen harian** untuk Beranda & Widget `4x2` (target efektif, penyesuaian penyeimbang, total konsumsi P/K/L, serta `meal_schedules[]` hari itu).
   - `users/{uid}/food_logs/{logUuid}` — Log makan aktual (`manual`, `widget_quick`, `ai_camera`, `ai_recipe`, `is_user_confirmed`).
   - `users/{uid}/cheat_recovery_plans/{planId}` — Riwayat aktivasi Mode Penyeimbang.
   - `users/{uid}/saved_recipes/{recipeId}` — Resep tersimpan/hasil AI dengan gizi terhitung deterministik dari `food_items`.
   - `users/{uid}/chat_sessions/{sessionId}/messages/{msgId}` — Riwayat chat Koki Kapi + `context_snapshot` + `inline_action`.
   - `users/{uid}/weekly_progress/{weekId}` — Evaluasi berat badan & kepatuhan mingguan untuk grafik 4 minggu & Export PDF.

### 6.3 Strategi Offline-First & Sinkronisasi Widget `4x2`
- **Firestore Local Cache:** Seluruh master pangan (`food_items`), pola makan (`diet_patterns`), dan dokumen harian user otomatis ter-cache di perangkat oleh SDK Cloud Firestore.
- **Widget `4x2` Bridge (`home_widget`):** Setiap pembaruan `daily_summaries/{today}` langsung menulis JSON ringkas ke penyimpanan bersama native (`SharedPreferences` Android / `UserDefaults` iOS) sehingga widget ter-render `< 100 ms` tanpa membuka aplikasi, dan aksi `[Makan]` dari widget langsung masuk antrean update.

---

## 7. Kebutuhan Non-Fungsional (NFR)
1. **Performa:** Perhitungan ulang SAW *What-If* `< 50 ms` di sisi klien (Dart pure logic); render Widget `4x2` dari cache lokal `< 100 ms`; UI Flutter stabil `60fps`.
2. **Keamanan:** Autentikasi ditangani penuh oleh Firebase Auth; seluruh data user dilindungi oleh `firestore.rules` (`request.auth.uid == uid`); rahasia/API key menggunakan konfigurasi environment aman (`--dart-define` / Firebase AI Logic App Check), tidak di-commit ke Git.
3. **Reliabilitas & Graceful Fallback:** Jika internet mati atau AI API timeout (`> 10 detik`), user tetap bisa mencatat makan manual dari cache pangan lokal Firestore, memakai Tukar Lauk, melihat pola aktif, dan menekan `Makan` di Widget `4x2`.
4. **Maintainability (Siap Modifikasi di Tengah Jalan):** Arsitektur berlapis (`presentation` $\rightarrow$ `domain` $\rightarrow$ `data`) dengan antarmuka `AIService` & `Repository` terpisah agar model AI, kriteria SAW, atau tampilan Bento dapat diubah tanpa merusak modul lain.
