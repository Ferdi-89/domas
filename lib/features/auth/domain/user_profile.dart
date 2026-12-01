/// Entitas domain profil pengguna mahasiswa INISIATOR (`public.users`).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String email;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Menghasilkan maksimal 2 huruf inisial dari nama pengguna (mis. `RP`).
  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) {
      final fallback = email.trim();
      return fallback.isNotEmpty ? fallback[0].toUpperCase() : 'IN';
    }
    if (parts.length == 1) {
      final single = parts.first;
      return single.length >= 2
          ? single.substring(0, 2).toUpperCase()
          : single.toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfile &&
          id == other.id &&
          name == other.name &&
          email == other.email;

  @override
  int get hashCode => Object.hash(id, name, email);
}

/// Hasil proses registrasi akun (`UC-01`).
class SignUpResult {
  const SignUpResult({
    this.profile,
    required this.requiresEmailConfirmation,
  });

  final UserProfile? profile;
  final bool requiresEmailConfirmation;
}
