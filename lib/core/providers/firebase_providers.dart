import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Instans [FirebaseAuth] bila Firebase sudah diinisialisasi, `null` bila
/// belum (aplikasi memakai repositori *Unconfigured* per fitur). Sumber
/// konfigurasi boleh `--dart-define` (.env) maupun hasil `flutterfire
/// configure` (`firebase_options.dart`), jadi cukup cek `Firebase.apps`.
final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  if (Firebase.apps.isEmpty) return null;
  return FirebaseAuth.instance;
});

/// Instans [FirebaseFirestore] dengan kriteria yang sama seperti
/// [firebaseAuthProvider].
final firestoreProvider = Provider<FirebaseFirestore?>((ref) {
  if (Firebase.apps.isEmpty) return null;
  return FirebaseFirestore.instance;
});
