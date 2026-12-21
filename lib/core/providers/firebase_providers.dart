import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';

/// Instans [FirebaseAuth] bila Firebase sudah diinisialisasi, `null` bila
/// konfigurasi `--dart-define` belum tersedia (aplikasi memakai repositori
/// *Unconfigured* per fitur).
final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  if (!AppConfig.isFirebaseConfigured || Firebase.apps.isEmpty) return null;
  return FirebaseAuth.instance;
});

/// Instans [FirebaseFirestore] dengan kriteria yang sama seperti
/// [firebaseAuthProvider].
final firestoreProvider = Provider<FirebaseFirestore?>((ref) {
  if (!AppConfig.isFirebaseConfigured || Firebase.apps.isEmpty) return null;
  return FirebaseFirestore.instance;
});
