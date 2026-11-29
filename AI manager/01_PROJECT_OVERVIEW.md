# 📋 01. RINGKASAN & ANALISIS SISTEM INISIATOR
## Analisis Komprehensif Domain Bisnis, Persyaratan, dan Arsitektur
**Dokumen Acuan:** `Project Charter Done1.docx`, `SRS_INISIATOR.docx`, `CLASS_DIAGRAM_INISIATOR.md`, `ERD_INISIATOR.md`, `PROSEDUR_PEMBUATAN_DIAGRAM.md`

---

## 1. LATAR BELAKANG & TUJUAN PROYEK

### A. Identitas Proyek
* **Nama Resmi**: INISIATOR (Sistem Pengelolaan Keuangan Mahasiswa Berbasis Mobile: Budgeting, Shopping List, dan Split Bill)
* **Alias dalam Dokumen Awal**: DOMAS
* **Program Studi**: D4 Teknologi Rekayasa Perangkat Lunak (TRPL), Jurusan Teknologi Informasi, Politeknik Negeri Padang
* **Pengembang**:
  * **Ferdiyansyah (2411081009)**: Project Manager & Lead Programmer (Frontend & Backend)
  * **Alya Dhiya Najla (2411081003)**: Product Owner & System Analyst
  * **Aprila Maulida (2411083002)**: Quality Assurance & Technical Writer
* **Dosen Pengampu**: Humaira, S.T., M.T. & Aldo Erianda, S.ST., M.T.

### B. Urgensi & Konteks SDGs
Berdasarkan data kuesioner terhadap 33 responden dan wawancara mendalam mahasiswa PNP:
1. **93,9%** responden mahasiswa mengalami masalah uang cepat habis sebelum akhir bulan tanpa disadari.
2. **51,5%** mahasiswa mengandalkan ingatan tanpa mencatat arus kas pemasukan dan pengeluaran.
3. **54,5%** mahasiswa sering melakukan patungan makan/kegiatan (*split bill*), namun mengalami kendala penagihan, kalkulasi per item yang rumit, dan rasa segan/canggung untuk menagih.
4. **Target SDGs**:
   * **SDG 8 (Pekerjaan Layak & Pertumbuhan Ekonomi)**: Peningkatan literasi finansial generasi muda.
   * **SDG 12 (Konsumsi dan Produksi yang Bertanggung Jawab)**: Pengendalian perilaku konsumtif dan pengeluaran impulsif melalui sistem batasan anggaran (*budget limit*).

---

## 2. RUANG LINGKUP & 7 KELOMPOK FITUR UTAMA (35 USE CASES)

Sistem dirancang dengan 1 aktor utama (**Mahasiswa**) dan 1 entitas luar (**Guest / Teman Patungan** yang hanya mengakses webview tanpa akun).

```mermaid
mindmap
  root((INISIATOR Sistem))
    1. Autentikasi
      UC-01 Registrasi Akun
      UC-02 Login Sesi JWT
      UC-03 Logout Sistem
    2. Transaksi Kas
      UC-04 Kelola Transaksi
      UC-05 Catat Pemasukan
      UC-06 Catat Pengeluaran
      UC-07 Ubah Transaksi
      UC-08 Hapus Transaksi
    3. Budgeting
      UC-09 Kelola Budget
      UC-10 Buat Budget
      UC-11 Ubah Budget
      UC-12 Hapus Budget
      UC-13 Pantau Budget
      UC-14 Peringatan 80% & 100%
    4. Shopping List
      UC-15 Kelola Shopping List
      UC-16 Tambah Item
      UC-17 Ubah Item
      UC-18 Hapus Item
      UC-19 Tandai Dibeli
      UC-20 Auto-Deduct Budget
    5. Split Bill
      UC-21 Buat Tagihan
      UC-22 Bagi Biaya per Item
      UC-23 Bagikan Guest Link
      UC-24 Pantau Piutang
      UC-25 Konfirmasi Bayar
      UC-26 Pengingat wa.me
      UC-27 Selesaikan Split Bill
    6. Langganan
      UC-28 Kelola Langganan
      UC-29 Tambah Langganan
      UC-30 Ubah Langganan
      UC-31 Hapus Langganan
      UC-32 Pantau Tagihan
      UC-33 Pengingat Jatuh Tempo H-3
      UC-34 Konfirmasi Bayar
    7. Laporan Keuangan
      UC-35 Laporan & Grafik Bulanan
```

### Tabel Rincian 7 Modul Sistem:
| No | Modul | Use Cases | Deskripsi Fungsional & Keterkaitan Logika |
| :---: | :--- | :--- | :--- |
| **1** | **Autentikasi & Akun** | UC-01 s.d. UC-03 | Registrasi akun, hash password (bcrypt), verifikasi login, penerbitan JWT session token, logout/revokasi sesi. |
| **2** | **Manajemen Transaksi** | UC-04 s.d. UC-08 | Pencatatan arus kas masuk & keluar, validasi nominal > 0, filter per kategori, sinkronisasi otomatis saldo kas. |
| **3** | **Budgeting & Alert** | UC-09 s.d. UC-14 | Alokasi plafon belanja per kategori per bulan/hari. Real-time alert: Hijau (<80%), Kuning (80-99%), Merah (>=100% / overbudget). |
| **4** | **Shopping List Terhubung** | UC-15 s.d. UC-20 | Daftar belanja terencana. Saat barang dicentang `is_purchased = true`, sistem otomatis mencatat pengeluaran (UC-06) dan memotong sisa budget kategori (UC-20). |
| **5** | **Split Bill & Piutang** | UC-21 s.d. UC-27 | Pembagian tagihan itemized, proporsi pajak & diskon, pembuatan Guest Link (token UUID), daftar pelacakan piutang, tombol kirim WA template (`wa.me`), dan auto-catat pemasukan saat lunas. |
| **6** | **Langganan Berkala** | UC-28 s.d. UC-34 | Manajemen tagihan rutin bulanan (WiFi, Netflix, Kos, Spotify). Evaluasi background scheduler untuk pengingat jatuh tempo H-3. Auto-catat pengeluaran saat ditandai lunas. |
| **7** | **Laporan Keuangan** | UC-35 | Ringkasan dashboard kas, diagram arus kas bulanan, breakdown persentase pengeluaran per kategori, filter rentang tanggal. |

---

## 3. ARSITEKTUR TEKNOLOGI (TECH STACK)

| Komponen | Pilihan Teknologi | Alasan Pemilihan & Karakteristik |
| :--- | :--- | :--- |
| **Mobile & Web Client** | **Flutter (Dart)** | Single codebase untuk aplikasi Android (.apk) dan Website Adaptive responsif. Performa native, visual konsisten. |
| **Backend Runtime** | **Node.js (TypeScript / Express)** | Non-blocking I/O, ekosistem kaya, modular berbasis RESTful API, mudah di-deploy pada VPS. |
| **Database** | **PostgreSQL (v14+)** | Basis data relasional enterprise, dukungan tipe data UUID native, integritas relasi foreign key ketat, kepatuhan ACID. |
| **Guest View** | **Node.js / Express Webview (EJS / Tailwind)** | Halaman web responsif ultra-ringan untuk rekan patungan membuka Guest Link tanpa instalasi dan tanpa login. |
| **Keamanan** | **JWT & Bcrypt/Argon2** | Stateless authentication, enkripsi hashing password satu arah dengan salt cost tinggi. |
| **Pesan Penagihan** | **WhatsApp URL Scheme (`wa.me`)** | Menghindari biaya API resmi WhatsApp Business; aplikasi membuka deep-link WA dengan prefilled draft teks pesan secara aman. |
| **Infrastruktur** | **Linux VPS (Ubuntu) + Nginx + SSL Certbot** | Reverse proxy, kompresi Gzip/Brotli, enkripsi TLS/HTTPS wajib (NFR-06). |

---

## 4. DESAIN ARSITEKTUR PERANGKAT LUNAK (CLEAN ARCHITECTURE)

Sistem mengadopsi 4 lapisan pemisahan tanggung jawab (*Separation of Concerns*):

1. **Lapisan Presentasi (*Presentation Layer*)**:
   * Klien Mobile (Flutter BLoC / Riverpod) & Controller REST API.
   * `AuthController`, `TransactionController`, `BudgetController`, `ShoppingListController`, `SplitBillController`, `SubscriptionController`, `ReportController`, `GuestWebController`.
2. **Lapisan Logika Bisnis (*Application / Domain Service Layer*)**:
   * Menampung aturan bisnis inti murni:
   * `BackendAuthService`, `TransactionBackendService`, `BudgetBackendService`, `BudgetAlertEvaluator`, `ShoppingListBackendService`, `SplitBillBackendService`, `BillCalculationService`, `SubscriptionSchedulerWorker`, `ReportBackendService`.
3. **Lapisan Model Entitas (*Domain Entities Layer*)**:
   * Objek domain independen: `User`, `Category`, `Budget`, `Transaction`, `ShoppingList`, `ShoppingItem`, `SplitBill`, `SplitBillMember`, `SplitBillItem`, `Subscription`.
4. **Lapisan Persistensi Data (*Data Access / Repository Layer*)**:
   * Mengisolasi query SQL dan ORM:
   * `UserRepository`, `TransactionRepository`, `BudgetRepository`, `ShoppingListRepository`, `SplitBillRepository`, `SubscriptionRepository`.

---

## 5. SKEMA DATABASE RELASIONAL (POSTGRESQL 3NF)

Database telah dinormalisasi hingga bentuk normal ketiga (3NF) dengan 12 tabel saling berelasi:

```mermaid
erDiagram
    users ||--o{ user_sessions : has
    users ||--o{ categories : defines
    users ||--o{ transactions : logs
    users ||--o{ budgets : sets
    users ||--o{ shopping_lists : creates
    users ||--o{ split_bills : organizes
    users ||--o{ subscriptions : manages

    categories ||--o{ transactions : classifies
    categories ||--o{ budgets : limits
    categories ||--o{ shopping_lists : links
    categories ||--o{ subscriptions : categorizes

    shopping_lists ||--o{ shopping_items : contains

    split_bills ||--o{ split_bill_members : includes
    split_bills ||--o{ split_bill_items : itemizes

    split_bill_items ||--o{ split_bill_item_assignments : divided_into
    split_bill_members ||--o{ split_bill_item_assignments : assigned_to
```

### Ringkasan 12 Tabel Inti:
1. `users`: Menyimpan data akun utama mahasiswa (`id`, `name`, `email`, `password_hash`).
2. `user_sessions`: Pelacakan sesi aktif dan revokasi token sesi JWT (`token_hash`, `expires_at`, `is_revoked`).
3. `categories`: Kategori default sistem dan kategori custom pengguna (`income` / `expense`, ikon, warna).
4. `transactions`: Seluruh mutasi kas masuk dan keluar (`amount`, `transaction_date`, `source`, `reference_id`).
5. `budgets`: Alokasi plafon anggaran per kategori dan per periode bulan/tahun (`limit_amount`, `month`, `year`).
6. `shopping_lists`: Rencana daftar belanja kebutuhan bulanan/mingguan (`title`, `category_id`).
7. `shopping_items`: Barang belanjaan (`name`, `estimated_price`, `actual_price`, `is_purchased`).
8. `split_bills`: Sesi patungan bersama (`total_amount`, `tax_amount`, `discount_amount`, `guest_token`, `status`).
9. `split_bill_members`: Anggota rekan patungan (`name`, `phone_number`, `amount_owed`, `is_paid`).
10. `split_bill_items`: Rincian item menu makanan/barang patungan (`name`, `price`, `quantity`).
11. `split_bill_item_assignments`: Matriks pembagian konsumsi per item ke anggota (`split_ratio`).
12. `subscriptions`: Tagihan berkala berulang (`service_name`, `amount`, `due_day`, `next_due_date`, `is_active`).

---

## 6. KARAKTERISTIK TEKNIS & ATURAN LOGIKA BISNIS KHUSUS

1. **Guest Link Bertoken Acak**:
   * Token dibuat menggunakan cryptographically secure UUIDv4 (32 karakter acak).
   * URL format: `https://inisiator.id/guest/bill/{guest_token}`.
   * Halaman web hanya merender data tagihan bersangkutan secara *read-only*. Penerima tagihan tidak dapat mengubah status lunas maupun mengintip data keuangan pribadi pemilik akun (NFR-08).
2. **Kalkulasi Akurat Split Bill (NFR-15 & ISS-05)**:
   * Setiap item dapat dibagi ke 1 atau banyak anggota. Biaya per orang dihitung proporsional terhadap `split_ratio`.
   * Pajak dan diskon didistribusikan secara proporsional sesuai rasio subtotal pesanan masing-masing terhadap total tagihan dasar.
   * Toleransi pembulatan desimal dialokasikan ke porsi pemilik tagihan sehingga total porsi sama persis 100% dengan total tagihan.
3. **Budget Alert Thresholds**:
   * `Pemakaian < 80%`: Status `Aman` (Indikator Hijau).
   * `80% <= Pemakaian < 100%`: Status `Peringatan Mendekati Limit` (Indikator Kuning, memicu banner peringatan).
   * `Pemakaian >= 100%`: Status `Overbudget / Melebihi Batas` (Indikator Merah, konfirmasi peringatan saat transaksi dicatat).
4. **Auto-Deduct Shopping List**:
   * Ketika item belanja dicentang `is_purchased`, sistem otomatis:
     1. Menyimpan transaksi pengeluaran baru di tabel `transactions` (`source = 'shopping_list'`).
     2. Menghitung pemotongan sisa kuota budget kategori terkait.
5. **Scheduler Langganan (Cron Background Worker)**:
   * Proses latar belakang memeriksa tabel `subscriptions` setiap hari pukul 00:01 WIB.
   * Jika `CURRENT_DATE >= (next_due_date - reminder_days_before)` dan `is_active = TRUE`, sistem memicu notifikasi peringatan jatuh tempo (H-3).
