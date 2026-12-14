# 📋 PLAN IMPLEMENTASI — INISIATOR (Flutter + Supabase + Stitch UI)

> **Aturan Eksekusi:**
> Proyek dikerjakan **secara bertahap bagian demi bagian**. Setiap bagian **wajib disempurnakan** (implementasi bersih, visual sesuai Stitch Design System, penanganan error/edge-case, `flutter analyze` & pengujian lolos) **sebelum berpindah ke bagian berikutnya**.

---

## Ringkasan Acuan & Aset Desain
- **Framework Klien:** Flutter `3.50.0` (Dart `3.14.0`) — Target **Android** & **Web Adaptive**
- **Backend & Database:** Supabase (PostgreSQL + Auth + Row Level Security + RPC Functions)
- **Dokumen Domain:** [AI manager/01_PROJECT_OVERVIEW.md](AI%20manager/01_PROJECT_OVERVIEW.md) (7 Modul, 35 Use Cases `UC-01` s.d. `UC-35`)
- **Skema Database Awal:** [supabase.sql](supabase.sql)
- **Referensi UI Stitch (Project ID `7599194485336896262`):**
  - **Design System:** [design_reference/stitch/DESIGN_SYSTEM.md](design_reference/stitch/DESIGN_SYSTEM.md)
  - **Aset Maskot SVG:** [design_reference/stitch/mascots/](design_reference/stitch/mascots/) (`07_kucing_tidur.svg`, `08_kucing_pegang_koin.svg`, `09_kucing_peeking.svg`, `10_maskot_kucing_hitam_petak.svg`)
  - **Referensi Layar:** [design_reference/stitch/screens/](design_reference/stitch/screens/)

### Prinsip Visual Wajib (Stitch `INISIATOR` Design System)
- **Estetika:** *Swiss-Brutalist Receipt Aesthetic* — bersih, kontras tinggi, seperti buku kas/struk tercetak.
- **Border Radius:** **Strict `0px`** (`BorderRadius.zero`) di seluruh komponen (tombol, kartu, input, badge, checkbox, progress bar, sheet, drawer).
- **Elevasi:** **Strictly flat** — **tanpa drop shadow/blur**. Hierarki hanya lewat border hairline `1px` (`#E4E4E7`) dan kontras surface (`#FFFFFF`, `#F9F9F9`, `#FAFAFA`, `#F3F3F3`) serta border aktif `#09090B`.
- **Palet Warna:**
  - Canvas / Surface: `#F9F9F9`, `#FFFFFF`, `#FAFAFA`, `#F3F3F3`
  - Ink Utama & CTA: `#09090B` / `#000000`, Ink Sekunder: `#71717A` / `#47464A`
  - Border Hairline: `#E4E4E7` / `#C8C5CA`
  - Semantik Keuangan (hemat penggunaan): Aman/Pemasukan `#15803D`, Waspada/H-3 `#D97706`, Overbudget/Pengeluaran `#DC2626`
- **Tipografi:** `Space Grotesk` (judul & nominal hero dengan `tabular-nums`) + `JetBrains Mono` (label, tabel, struk, metadata, input).
- **Kualitas Layout:** Hindari teks terpotong/wrapping aneh pada badge atau tombol (pastikan padding & `softWrap`/`overflow` tertata rapi baik di Mobile maupun Desktop).

---

## Peta Progres Keseluruhan

| Bagian | Fokus Utama | Referensi Stitch & UC | Status |
| :---: | :--- | :--- | :---: |
| **Bagian 0** | Persiapan Workspace & Penyempurnaan Skema Supabase | Infrastruktur DB (+ Akun Kas) | `[x] Selesai & Disempurnakan` |
| **Bagian 1** | Pondasi Flutter, Clean Architecture, Design System & Shell UI | `DESIGN_SYSTEM.md`, Mascots `07`–`10`, Shell `01` | `[x] Selesai & Disempurnakan` |
| **Bagian 2** | Autentikasi & Profil Pengguna | `UC-01` – `UC-03` | `[x] Selesai & Disempurnakan` |
| **Bagian 3** | Saldo & Akun Kas, Kategori, dan Transaksi Kas + Slide-Over Drawer | `11_saldo_akun_kas`, `02_transaksi_drawer` (`UC-04` – `UC-08`) | `[x] Selesai & Disempurnakan` |
| **Bagian 4** | Beranda Overview, Budgeting & Alert Real-Time (80% & 100%) | `01_beranda_overview`, `03_anggaran_belanja` (`UC-09` – `UC-14`) | `[x] Selesai & Disempurnakan` |
| **Bagian 5** | Shopping List Terhubung & Auto-Deduct Budget | `03_anggaran_belanja` (`UC-15` – `UC-20`) | `[x] Selesai & Disempurnakan` |
| **Bagian 6** | Split Bill, Kalkulasi Itemized, Piutang & WhatsApp | `04_split_bill_piutang` (`UC-21` – `UC-27`) | `[x] Selesai & Disempurnakan` |
| **Bagian 7** | Guest Link Webview Read-Only (Digital Receipt Publik) | `06_guest_webview` (`UC-23` Public Web) | `[x] Selesai & Disempurnakan` |
| **Bagian 8** | Langganan Berkala (H-3) & Laporan Keuangan | `05_langganan_laporan` (`UC-28` – `UC-35`) | `[x] Selesai & Disempurnakan` |
| **Bagian 9** | Hardening, Pengujian Terpadu & Verifikasi Build | QA & Rilis | `[x] Selesai & Disempurnakan` |

---

## Bagian 0 — Persiapan Workspace & Penyempurnaan Skema Supabase
**Tujuan:** Membersihkan sisa Next.js dan menyempurnakan [supabase.sql](supabase.sql) agar mendukung seluruh 35 Use Cases + modul **Saldo & Akun Kas** (Screen 11 Stitch) secara atomik dan aman.

### Daftar Pekerjaan
1. **Pembersihan Workspace (dengan konfirmasi user):**
   - Hapus `node_modules` sisa proyek lama dan perbarui [README.md](README.md) sesuai stack **Flutter + Supabase**.
2. **Audit & Penyempurnaan [supabase.sql](supabase.sql):**
   - Tambahkan trigger `on_auth_user_created` (`auth.users -> public.users`) & trigger `updated_at`.
   - Tambahkan *seed data* kategori default mahasiswa (`user_id IS NULL`).
   - Tambahkan tabel **`accounts`** (rekening bank, e-wallet, kas tunai, instrumen cadangan: `name`, `type`, `account_number`, `balance`, `minimum_threshold`, `is_active`) dan **`account_transfers`** (log mutasi pindah saldo antar akun: `from_account_id`, `to_account_id`, `amount`, `note`, `transferred_at`) lengkap dengan RLS policy owner.
   - Hubungkan `transactions.account_id` (nullable FK ke `accounts`) dan kolom opsional `payment_info` / `account_id` pada `split_bills` untuk instruksi transfer di Guest Receipt (`06_guest_webview`).
   - Perbarui RPC `get_guest_split_bill(uuid)` agar mendukung detail alokasi item & instruksi rekening tujuan (tanpa membocorkan nomor HP peserta maupun data pribadi lain).
   - Tambahkan RPC PostgreSQL atomik untuk: `record_transaction_with_account`, `transfer_between_accounts`, `mark_shopping_item_purchased`, `complete_split_bill`, dan `pay_subscription`.
3. **Konfigurasi Lingkungan:**
   - Siapkan `.env.example` dan mekanisme `--dart-define` untuk `SUPABASE_URL`, `SUPABASE_ANON_KEY`, dan `GUEST_BASE_URL`.

### Kriteria Penyempurnaan (Gate ke Bagian 1)
- [x] Workspace bersih dari sisa Next.js yang tidak diperlukan.
- [x] [supabase.sql](supabase.sql) valid, lengkap dengan RLS + RPC atomik + tabel `accounts`/`account_transfers`, dan siap dijalankan di Supabase SQL Editor.

---

## Bagian 1 — Pondasi Flutter, Clean Architecture, Design System & Shell UI
**Tujuan:** Menginisialisasi proyek Flutter (`android` & `web`), mendaftarkan aset maskot & font (`Space Grotesk`, `JetBrains Mono`), dan membangun shell layout sesuai Stitch (`01_beranda_overview`).

### Daftar Pekerjaan
1. **Inisialisasi Flutter & Dependensi:**
   - Setup proyek Flutter di workspace (`pubspec.yaml`: `supabase_flutter`, `flutter_riverpod` atau `flutter_bloc`, `go_router`, `google_fonts`, `flutter_svg`, `intl`, `fl_chart`, `url_launcher`).
   - Copy 4 SVG maskot dari [design_reference/stitch/mascots/](design_reference/stitch/mascots/) ke `assets/mascots/` dan daftarkan di `pubspec.yaml`.
2. **Implementasi Design System (`lib/core/theme/`):**
   - `AppColors`, `AppTypography` (`Space Grotesk` + `JetBrains Mono` dengan `tabularFigures`), `AppSpacing`, `AppBorders` (`BorderRadius.zero`, `1px` `#E4E4E7` / `#09090B`, nol elevasi/shadow).
   - Komponen dasar Swiss-brutalist: `BrutalistCard`, `BrutalistButton` (Primary `#09090B` / Secondary `#FFFFFF`), `BrutalistBadge` (`AMAN`, `WASPADA`, `OVERBUDGET`, `H-3`), `BrutalistInput` (prefix `Rp`), `BrutalistCheckbox` (`18x18` tajam), `BrutalistProgressBar` (`8px` tajam), `MascotWidget`.
3. **Adaptive Navigation Shell (Ref: `01_beranda_overview`):**
   - Desktop/Web: Sidebar kiri (`INISIATOR` + maskot `10_maskot_kucing_hitam_petak.svg`, CTA `+ CATAT TRANSAKSI [N]`, menu `Beranda`, `Saldo & Akun Kas`, `Transaksi`, `Anggaran & Belanja`, `Split Bill`, `Langganan`, `Laporan`, profil footer) + Topbar (pemilih bulan `< NOVEMBER 2026 >`, `LEDGER STATUS`, pencarian, notifikasi).
   - Mobile: AppBar ringkas + Bottom Navigation + tombol cepat `+ Catat Transaksi`.
   - Utilitas formatter IDR (`Rp 2.450.000`) dan tanggal Indonesia (`id_ID`).

### Kriteria Penyempurnaan (Gate ke Bagian 2)
- [x] `flutter analyze` bersih (0 error/warning).
- [x] Shell adaptive berjalan mulus di ukuran layar Desktop dan Mobile tanpa overflow/text-clipping.
- [x] Unit test formatter Rupiah & tanggal lokal lulus.

---

## Bagian 2 — Autentikasi & Profil Pengguna (`UC-01` – `UC-03`)
**Tujuan:** Implementasi registrasi, login, persistensi sesi Supabase Auth, logout, dan route guard.

### Daftar Pekerjaan
1. **Domain & Data (`features/auth`):**
   - `UserProfile`, `AuthRepository`, `SupabaseAuthRepository`.
2. **Presentation (Gaya Swiss-Brutalist + Maskot `08_kucing_pegang_koin.svg` / `10`):**
   - Layar **Login**, **Registrasi**, dan **Profil/Pengaturan Akun** dengan style tajam 0px radius, border 1px, validasi jelas.
   - `GoRouter` redirect guard: user belum login diarahkan ke `/login`, **kecuali** route publik `/guest/bill/:token`.

### Kriteria Penyempurnaan (Gate ke Bagian 3)
- [x] `UC-01`, `UC-02`, `UC-03` terimplementasi lengkap dengan Supabase Auth + `public.users` (terverifikasi via unit & widget test `FakeAuthRepository`; siap diuji live saat `.env` terisi).
- [x] Route `/guest/bill/:token` tetap bebas diakses tanpa sesi login.
- [x] Unit & widget test auth lulus + `flutter analyze` bersih.

---

## Bagian 3 — Saldo & Akun Kas, Kategori, dan Transaksi Kas (`UC-04` – `UC-08`)
**Tujuan:** Membangun modul **Saldo & Sumber Dana** (Screen 11) dan **Transaksi & Slide-Over Drawer** (Screen 02) secara terintegrasi.

### Daftar Pekerjaan
1. **Saldo & Akun Kas (Ref: `11_saldo_akun_kas`):**
   - CRUD Sumber Dana (`Bank`, `E-Wallet`, `Kas Tunai`, `Investasi/Cadangan`), ringkasan Total Likuiditas Kas, filter tab (`Semua`, `Rekening Bank`, `E-Wallet`, `Kas Tunai & Investasi`), distribusi alokasi kas, indikator kesehatan saldo & batas minimum darurat.
   - Fitur **Pindah Saldo Cepat (Transfer Antar Akun)** & **Log Mutasi Internal** via RPC atomik.
2. **Transaksi Kas & Slide-Over Drawer (Ref: `02_transaksi_drawer`, `UC-04`–`UC-08`):**
   - Buku Kas Harian dengan filter tipe (`Pemasukan`/`Pengeluaran`), kategori, sumber dana, rentang tanggal, pencarian, serta ringkasan Debit/Kredit.
   - **Catat / Ubah Transaksi Slide-Over Drawer** (desktop) & Bottom Sheet (mobile): toggle `PENGELUARAN` / `PEMASUKAN`, nominal besar dengan shortcut `+10RB`, `+50RB`, `+100RB`, grid chip kategori, waktu transaksi, pemilih sumber dana/dompet, catatan, preview sisa budget kategori, dan maskot `09_kucing_peeking.svg`.
   - Manajemen kategori kustom user (dengan proteksi kategori sistem).

### Kriteria Penyempurnaan (Gate ke Bagian 4)
- [x] Saldo tiap akun & total likuiditas otomatis akurat saat transaksi atau transfer internal dicatat/diubah/dihapus.
- [x] Validasi nominal `> 0` dan kesesuaian tipe kategori terpenuhi.
- [x] Unit test kalkulasi saldo/transfer + widget test drawer transaksi lulus.

---

## Bagian 4 — Beranda Overview, Budgeting & Alert Real-Time (`UC-09` – `UC-14`)
**Tujuan:** Membangun layar **Beranda Overview** (`01_beranda_overview`) serta modul **Budgeting & Alert** (`03_anggaran_belanja` panel kiri).

### Daftar Pekerjaan
1. **`BudgetAlertEvaluator` (Pure Domain Logic):**
   - Evaluasi `< 80%` (`AMAN` Hijau), `80%–99%` (`WASPADA` Kuning), `>= 100%` (`OVERBUDGET` Merah).
2. **Modul Budgeting (`UC-09`–`UC-14`, Ref: `03_anggaran_belanja`):**
   - KPI Header (`Total Budget Bulan Ini`, `Total Terpakai`, `Sisa Budget Tersedia`), daftar progress bar tajam 8px per kategori, CRUD budget bulanan (tangani `uq_user_category_period`).
   - Dialog konfirmasi peringatan saat mencatat pengeluaran yang menembus `>= 100%` limit (`UC-14`).
3. **Beranda Overview (`01_beranda_overview`):**
   - Banner peringatan sistem dinamis (budget `>=80%` / overbudget + langganan H-3).
   - 4 KPI Card (`Saldo Kas Aktif`, `Pemasukan Bulan Ini`, `Pengeluaran Bulan Ini`, `Piutang Patungan`).
   - Tabel `Transaksi Terbaru` + filter kelompok cepat, `Ringkasan Budget`, dan widget `Tagihan Berkala`.

### Kriteria Penyempurnaan (Gate ke Bagian 5)
- [x] Unit test `BudgetAlertEvaluator` pada seluruh boundary (`79.9%`, `80%`, `99.9%`, `100%`, `>100%`) lulus.
- [x] Banner peringatan & status budget langsung ter-update saat transaksi baru masuk.
- [x] Tidak ada wrapping badge/tombol terpotong di desktop maupun mobile.

---

## Bagian 5 — Shopping List Terhubung & Auto-Deduct Budget (`UC-15` – `UC-20`)
**Tujuan:** Membangun panel **Daftar Belanja** terhubung kategori budget (`03_anggaran_belanja` panel kanan).

### Daftar Pekerjaan
1. **Shopping List & Items (`features/shopping_lists`):**
   - CRUD Daftar Belanja (terkait `category_id` & opsi `account_id` default) dan item belanja (`estimated_price`, `actual_price`).
   - Input cepat inline (`+ Ketik item belanja baru` + `Rp Estimasi` + `SIMPAN`).
2. **Auto-Deduct saat `is_purchased = true` (`UC-19`, `UC-20`):**
   - Konfirmasi/input harga aktual (default ke estimasi) saat mencentang item.
   - Panggil RPC atomik untuk menandai `is_purchased = true`, mencatat transaksi pengeluaran (`source = 'shopping_list'`), memotong saldo akun (jika dipilih), dan memperbarui kuota budget kategori terkait + toast konfirmasi dengan badge `TERCATAT DI TRANSAKSI`.
   - Gunakan `07_kucing_tidur.svg` pada empty state daftar belanja.

### Kriteria Penyempurnaan (Gate ke Bagian 6)
- [x] Centang dibeli bersifat idempoten (tidak membuat transaksi ganda).
- [x] Sisa budget kategori dan saldo akun langsung sinkron.
- [x] Unit & widget test alur auto-deduct lulus.

---

## Bagian 6 — Split Bill, Kalkulasi Itemized, Piutang & WhatsApp (`UC-21` – `UC-27`)
**Tujuan:** Membangun modul **Split Bill & Piutang** sesuai `04_split_bill_piutang` dengan akurasi kalkulasi 100%.

### Daftar Pekerjaan
1. **`BillCalculationService` (Pure Domain Service):**
   - Hitung porsi per item berdasarkan `split_ratio`, distribusikan pajak & diskon proporsional terhadap subtotal masing-masing peserta, dan alokasikan selisih pembulatan ke porsi pemilik tagihan sehingga total seluruh porsi = 100% `total_amount`.
2. **UI Split Bill & Piutang (Ref: `04_split_bill_piutang`):**
   - KPI Header (`Total Piutang Belum Lunas`, `Total Sudah Dilunasi`, `Acara Patungan Aktif`) + filter `Semua` / `Belum Lunas` / `Selesai`.
   - Split-pane master-detail (desktop) & navigasi bertahap (mobile): daftar acara patungan di kiri, detail struk digital + kotak **Tautan Struk Digital Tamu (Salin Tautan & QR)**, **Daftar Penagihan Peserta** (konfirmasi lunas + tombol `wa.me`), dan **Rincian Pesanan & Pembagian Item** di kanan.
   - Form/Wizard **Buat Split Bill Baru** (`UC-21`, `UC-22`) dengan matriks alokasi item ke peserta.
   - Normalisasi nomor WA (`08xx` -> `628xx`) dan generator draft pesan penagihan `wa.me` (`UC-26`).
   - Aksi **Tutup Acara / Selesaikan Split Bill** (`UC-27`) dengan auto-catat pemasukan (`source = 'split_bill'`).

### Kriteria Penyempurnaan (Gate ke Bagian 7)
- [x] Unit test komprehensif `BillCalculationService` (pembagian ganjil, pajak + diskon, sharing multi-orang, nol pajak/diskon) memastikan total rekonsiliasi = 100%.
- [x] Tautan `wa.me` dan salin link berfungsi normal.
- [x] Status lunas peserta & penutupan split bill tersimpan konsisten di Supabase.

---

## Bagian 7 — Guest Link Webview Read-Only (`UC-23` Public Web)
**Tujuan:** Membangun halaman struk digital publik `/guest/bill/:token` sesuai `06_guest_webview` tanpa memerlukan akun maupun login.

### Daftar Pekerjaan
1. **Guest Webview UI (Ref: `06_guest_webview`):**
   - Layout struk terpusat (`max-width: 512px`), header maskot `10_maskot_kucing_hitam_petak.svg` + `INISIATOR // DIGITAL RECEIPT`, badge status (`BELUM LUNAS` / `LUNAS`).
   - Blok ringkasan tagihan, rincian item + pajak + diskon + `TOTAL AKHIR` (divider putus-putus), dan kotak **Instruksi Pembayaran Transfer / QRIS** dengan maskot `09_kucing_peeking.svg` di tepi atas kotak.
   - Tombol `Salin Nomor Rekening` dan `Kirim Bukti Transfer via WhatsApp` (`wa.me`).
   - Footer verifikasi `STRUK RESMI INISIATOR • TANPA PERLU LOGIN`.
2. **Keamanan & Edge Cases:**
   - Hanya memanggil RPC `get_guest_split_bill(p_guest_token)` dengan akses `anon` read-only.
   - Pastikan nomor telepon peserta dan data keuangan pribadi pemilik akun tidak terekspos.
   - Tampilan ramah bila token tidak ditemukan atau tidak valid (dengan maskot `07_kucing_tidur.svg`).

### Kriteria Penyempurnaan (Gate ke Bagian 8)
- [x] URL `/guest/bill/<valid-uuid>` dapat dibuka di tab incognito tanpa login.
- [x] Token invalid ditangani bersih tanpa error runtime.
- [x] Audit payload RPC mengonfirmasi tidak ada kebocoran data sensitif.

---

## Bagian 8 — Langganan Berkala (H-3) & Laporan Keuangan (`UC-28` – `UC-35`)
**Tujuan:** Membangun modul **Langganan Berkala** (pengingat H-3) dan **Laporan Keuangan & Analitik** sesuai `05_langganan_laporan`.

### Daftar Pekerjaan
1. **Modul Langganan Berkala (`UC-28`–`UC-34`):**
   - Tab switcher bergaya Stitch (`TAMPILAN GABUNGAN` | `LANGGANAN BERKALA` | `LAPORAN & ANALITIK`).
   - CRUD langganan (`service_name`, `amount`, `billing_cycle`: `monthly`/`weekly`/`yearly`, `due_day`, `next_due_date`, `reminder_days_before`, `is_active`).
   - Evaluator jatuh tempo H-3 (`CURRENT_DATE >= next_due_date - reminder_days_before`) yang memunculkan badge `H-3` Amber di daftar langganan & banner Beranda.
   - Aksi **Bayar** (`UC-34`) via RPC atomik: catat transaksi pengeluaran (`source = 'subscription'`), update `last_paid_at`, dan majukan `next_due_date` ke siklus berikutnya (akurat untuk tanggal 29/30/31).
2. **Modul Laporan Keuangan & Analitik (`UC-35`, Ref: `05_langganan_laporan`):**
   - Pemilih rentang tanggal (`< 01 NOV 2026 - 30 NOV 2026 >`) + fitur ekspor ringkasan CSV.
   - **Chart 01 — Arus Kas Mingguan** (Bar chart Pemasukan `#15803D` vs Pengeluaran `#DC2626` M1–M4 + total masuk/keluar/surplus bersih + rasio tabungan).
   - **Chart 02 — Porsi Pengeluaran per Kategori** (Stacked horizontal proportional bar + tabel ranking `#1..#n` dengan persentase, nominal, dan perbandingan vs bulan lalu).

### Kriteria Penyempurnaan (Gate ke Bagian 9)
- [x] Unit test kalkulasi `next_due_date` dan evaluator H-3 lulus.
- [x] Grafik arus kas & breakdown kategori akurat dengan data transaksi riil + filter tanggal responsif.
- [x] Ekspor CSV laporan berfungsi di Web dan Mobile.

---

## Bagian 9 — Hardening, Pengujian Terpadu & Verifikasi Build
**Tujuan:** Memastikan seluruh aplikasi stabil, setia pada Stitch Design System, aman secara RLS, dan siap build Android & Web.

### Daftar Pekerjaan
1. **Audit Visual & Konsistensi Stitch:**
   - Cek semua halaman terhadap [DESIGN_SYSTEM.md](design_reference/stitch/DESIGN_SYSTEM.md) (strict `0px` radius, nol shadow, font `Space Grotesk` + `JetBrains Mono`, konsistensi bahasa Indonesia, penggunaan keempat maskot SVG).
   - Uji responsivitas di viewport Mobile (`375px`), Tablet (`768px`), dan Desktop (`1280px`).
2. **Audit Keamanan & Kualitas Kode:**
   - `flutter analyze` -> `0 issues`.
   - Audit ulang seluruh RLS policy & RPC di [supabase.sql](supabase.sql).
   - Pastikan tidak ada secret/API key tertinggal di repo.
3. **Suite Tes & Verifikasi Build:**
   - `flutter test` lulus 100% (unit + widget + flow tests).
   - Verifikasi `flutter build web` dan `flutter build apk --debug`.
   - Perbarui dokumentasi di `AI manager/` dan [README.md](README.md).

### Kriteria Penyempurnaan Akhir
- [x] `flutter analyze` dan `flutter test` lulus 100%.
- [x] Build Android & Web sukses tanpa error.
- [x] Seluruh 35 Use Cases + modul Saldo & Akun Kas + Guest Webview terverifikasi berjalan end-to-end.
