# DOMAS (INISIATOR) · Sistem Pengelolaan Keuangan Mahasiswa

Aplikasi manajemen keuangan berbasis mobile dan web untuk mahasiswa: Akun Kas, Transaksi, Budgeting, Shopping List, Split Bill, dan Tagihan Langganan.

## Anggota
1. Ferdiyansyah (2411081009)
2. Alya Dhiya Najla (2411081003)
3. Aprila Maulida (2411083002)

## Tech Stack
- **Framework Utama**: Flutter + Dart (Target Android & Web Adaptive)
- **State Management & Routing**: `flutter_riverpod` + `go_router`
- **Database & Auth**: Firebase project `domas-0110` (`firebase_auth` Email/Password + Google Sign-In, `cloud_firestore`, Security Rules pengganti RLS; lihat `firestore.rules` & `firebase.json`)
- **UI & Visualisasi**: Stitch Swiss-Brutalist Design System (`google_fonts`, `flutter_svg`, `fl_chart`)

## Menjalankan Proyek Flutter Secara Lokal

1. **Instalasi Dependensi**:
   ```bash
   flutter pub get
   ```

2. **Registrasi Aplikasi Flutter ke Firebase (`domas-0110`)**:
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   flutterfire configure --project=domas-0110 --platforms=android,web --android-package-name=id.ac.pnp.inisiator.inisiator --yes
   firebase deploy --only auth,firestore:rules,firestore:indexes
   ```
   Perintah di atas mendaftarkan app Android/Web, membuat `android/app/google-services.json`, men-generate `lib/firebase_options.dart`, mengaktifkan provider Email/Password + Google (lihat blok `auth` di `firebase.json`), dan menerapkan `firestore.rules`/`firestore.indexes.json`. Untuk Google Sign-In di Android, tambahkan SHA-1 debug (`keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`) di Firebase Console > Project settings > Your apps > Android app. Di Web, pastikan `localhost` ada di Authentication > Settings > Authorized domains.

   Alternatif tanpa `flutterfire configure`, isi konfigurasi dari `--dart-define`:
   Salin `.env.example` ke `.env` dan isi kredensial Firebase Anda (Firebase Console > Project settings > Your apps):
   ```env
   FIREBASE_API_KEY=<your-firebase-api-key>
   FIREBASE_APP_ID=<your-firebase-app-id>
   FIREBASE_MESSAGING_SENDER_ID=<your-messaging-sender-id>
   FIREBASE_PROJECT_ID=<your-firebase-project-id>
   FIREBASE_STORAGE_BUCKET=<your-firebase-project-id>.appspot.com
   GUEST_BASE_URL=http://localhost:8080
   ```

3. **Inisialisasi Database**:
   Buat proyek Firebase, aktifkan **Authentication (metode Email/Password)** dan **Cloud Firestore**, lalu terapkan aturan keamanan `firestore.rules` dan indeks `firestore.indexes.json` (mis. `firebase deploy --only firestore:rules,firestore:indexes` atau tempel isi `firestore.rules` di Firebase Console > Firestore Database > Rules).

4. **Jalankan Aplikasi Flutter**:
   ```bash
   flutter run --dart-define-from-file=.env
   ```
   Untuk Web di Windows (menghindari timeout debugger DWDS pada beberapa versi Chrome), gunakan `web-server`:
   ```powershell
   flutter run -d web-server --web-port=8080 --dart-define-from-file=.env
   ```
   Atau gunakan helper [tool/run_flutter.ps1](tool/run_flutter.ps1) (membutuhkan Flutter `3.50.0+` / Dart `3.14.0+`):
   ```powershell
   ./tool/run_flutter.ps1 -Command run -Device web-server
   ```

5. **Analisis, Pengujian & Build Produksi**:
   ```bash
   flutter analyze
   flutter test --dart-define-from-file=.env
   flutter build web --dart-define-from-file=.env
   flutter build apk --debug --dart-define-from-file=.env
   ```

## Modul Utama (35 Use Cases)
- **Autentikasi**: Registrasi, Login Sesi, Logout.
- **Saldo & Akun Kas**: Rekening bank, e-wallet, kas tunai, dan transfer antar akun.
- **Transaksi**: Catat pemasukan & pengeluaran, riwayat, filter kategori.
- **Budgeting & Alert**: Plafon anggaran bulanan per kategori, indikator 80% & 100% limit.
- **Shopping List**: Rencana belanja, auto-deduct budget & auto-catat transaksi saat barang dicentang dibeli.
- **Split Bill & Piutang**: Kalkulasi itemized patungan, pembagian pajak/diskon, pelacakan piutang, tautan penagihan WhatsApp (`wa.me`), dan Guest Link publik (`/guest/bill/[token]`).
- **Langganan Berkala**: Pengingat jatuh tempo H-3, pelacakan tagihan rutin bulanan/mingguan/tahunan.
- **Laporan Keuangan**: Ringkasan saldo kas, grafik bulanan, breakdown kategori.
