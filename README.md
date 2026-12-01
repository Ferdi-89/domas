# DOMAS (INISIATOR) · Sistem Pengelolaan Keuangan Mahasiswa

Aplikasi manajemen keuangan berbasis web dan mobile untuk mahasiswa: Budgeting, Shopping List, Split Bill, dan Tagihan Langganan.

## Anggota
1. Ferdiyansyah (2411081009)
2. Alya Dhiya Najla (2411081003)
3. Aprila Maulida (2411083002)

## Tech Stack
- **Framework**: Next.js 15 (App Router) + React 19 + TypeScript
- **Database & Auth**: Supabase (PostgreSQL + Row Level Security + Auth)
- **Styling**: Modern Responsive CSS

## Menjalankan Proyek Secara Lokal

1. **Instalasi Dependensi**:
   ```bash
   npm install
   ```

2. **Konfigurasi Lingkungan (`.env.local`)**:
   Salin `.env.example` ke `.env.local` dan isi kredensial Supabase Anda:
   ```env
   NEXT_PUBLIC_SUPABASE_URL=https://<project-ref>.supabase.co
   NEXT_PUBLIC_SUPABASE_ANON_KEY=<your-anon-key>
   ```

3. **Inisialisasi Database**:
   Jalankan seluruh query dari `supabase.sql` pada SQL Editor di dashboard Supabase Anda.

4. **Jalankan Development Server**:
   ```bash
   npm run dev
   ```
   Buka [http://localhost:3000](http://localhost:3000) di browser Anda.

## Modul Utama (35 Use Cases)
- **Autentikasi**: Registrasi, Login Sesi, Logout.
- **Transaksi**: Catat pemasukan & pengeluaran, riwayat, filter kategori.
- **Budgeting & Alert**: Plafon anggaran bulanan per kategori, indikator 80% & 100% limit.
- **Shopping List**: Rencana belanja, auto-deduct budget & auto-catat transaksi saat barang dicentang dibeli.
- **Split Bill & Piutang**: Kalkulasi itemized patungan, pembagian pajak/diskon, pelacakan piutang, tautan penagihan WhatsApp (`wa.me`), dan Guest Link publik (`/guest/bill/[token]`).
- **Langganan Berkala**: Pengingat jatuh tempo H-3, pelacakan tagihan rutin bulanan/mingguan/tahunan.
- **Laporan Keuangan**: Ringkasan saldo kas, grafik bulanan, breakdown kategori.
