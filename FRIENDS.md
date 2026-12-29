# Teman dan pengingat Split Bill

## Sebelum merilis

1. Cocokkan skema Supabase tujuan dengan supabase.sql. Pastikan public.users.id terhubung ke auth.users, ID tagihan bertipe uuid, ID peserta bertipe bigint, serta relasi item dan peserta tersedia. Pastikan data pengguna lama memiliki baris public.users. Gunakan salinan untuk uji migrasi dan siapkan cadangan sebelum rilis.
2. Jalankan supabase_friends_migration.sql sekali di SQL Editor pada proyek uji. Jangan menjalankan ulang supabase.sql di proyek yang sudah berisi data. Pastikan domas_inbox terdaftar dalam publikasi supabase_realtime. Fungsi domas_social hanya untuk authenticated. Jangan menanam kunci service role di aplikasi.
3. Uji fungsi profile sebagai pengguna yang sudah masuk sebelum merilis klien. Tanpa fungsi ini, layar username akan menahan semua pengguna akun. Username terdiri dari 3–24 huruf Latin, angka atau garis bawah, dinormalisasi menjadi huruf kecil. Akun dengan email yang belum terdaftar di DOMAS tidak menerima undangan email.
4. Siapkan SUPABASE_URL, SUPABASE_ANON_KEY dan GUEST_BASE_URL melalui konfigurasi Flutter yang sudah ada. Gunakan domain HTTPS untuk kamera Web. Arahkan /teman/* ke index.html seperti /guest/bill/*. Android dapat memindai QR atau menempelkan tautan. Tanpa URL Web, Android membagikan kode. Membuat undangan baru mengganti kode sebelumnya.
5. Jalankan flutter pub get, flutter test, flutter build web dan flutter build apk dengan konfigurasi proyek. Untuk pengujian SQL terpisah, pasang @electric-sql/pglite di direktori sementara dan arahkan NODE_PATH ke node_modules di sana. Jalankan node tool/test_friends.cjs dari akar repo. Tes ini hanya menyentuh database dalam memori.

## Uji penerimaan

- Masuk dengan akun lama dan akun baru di Android dan Web. Coba klaim username sama secara bersamaan. Pastikan hanya satu yang berhasil. Pastikan tautan undangan bertahan setelah login dan klaim username.
- Coba email, username, QR, dan tautan. Uji izin kamera ditolak. Uji terima, tolak, batalkan, blokir, lalu buka blokir. Buka blokir tidak memulihkan pertemanan otomatis.
- Buat tagihan berisi teman, peserta lunas dan tamu. Kirim ke satu teman lalu semua. Pastikan hanya teman belum lunas yang menerima. Periksa juga penautan peserta lama dan berbagi WhatsApp.
- Periksa lonceng saat kedua akun terhubung, setelah offline dan masuk kembali, lalu setelah berganti akun. Pastikan status baca konsisten dan akun ketiga tidak bisa menggunakan ID pengingat untuk membaca tagihan.
- Jika pengujian gagal, pertahankan versi klien lama dan data. Untuk menghentikan pengiriman darurat tanpa memutus fungsi profile, kembalikan klien lama sebelum mencabut akses RPC. Jangan menghapus tabel atau kolom baru yang sudah berisi data.
