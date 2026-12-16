import '../../../core/utils/firestore_helpers.dart';

/// Academic role supported across ClassTrack authentication and identity views.
enum UserRole {
  student,
  teacher;

  String get displayLabel => switch (this) {
    UserRole.student => 'Student',
    UserRole.teacher => 'Teacher',
  };

  String get academicIdLabel => switch (this) {
    UserRole.student => 'Student ID',
    UserRole.teacher => 'Staff ID',
  };

  String get academicIdHint => switch (this) {
    UserRole.student => '20231408',
    UserRole.teacher => 'FAC-1042',
  };

  String get emailHint => switch (this) {
    UserRole.student => 'tariq.mansour@nctu.edu.eg',
    UserRole.teacher => 'karim.elsayed@nctu.edu.eg',
  };

  static UserRole fromStorage(String? value) {
    return value == 'teacher' ? UserRole.teacher : UserRole.student;
  }
}

/// Authenticated user identity model matching the Firestore `users/{uid}` schema.
class AuthUser {
  final String uid;
  final String fullName;
  final UserRole role;
  final String academicId;
  final String email;
  final DateTime? createdAt;

  const AuthUser({
    required this.uid,
    required this.fullName,
    required this.role,
    required this.academicId,
    required this.email,
    this.createdAt,
  });

  /// Two-letter avatar initials derived cleanly from [fullName], skipping academic prefixes.
  String get initials {
    const Set<String> prefixes = <String>{
      'dr.',
      'dr',
      'prof.',
      'prof',
      'eng.',
      'eng',
    };
    final List<String> tokens = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();

    final List<String> filtered = tokens
        .where((String part) => !prefixes.contains(part.toLowerCase()))
        .toList();
    final List<String> parts = filtered.isNotEmpty ? filtered : tokens;

    if (parts.isEmpty) return 'CT';
    if (parts.length == 1) {
      final String word = parts.first;
      return word.length >= 2
          ? word.substring(0, 2).toUpperCase()
          : word.toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Compact subtitle shown in Profile (`Student · 20231408`) and Teacher header.
  String get roleAndIdSummary => '${role.displayLabel} · $academicId';

  /// Full header line shown in Teacher Classes Home (`Dr. Karim El-Sayed · Teacher · FAC-1042`).
  String get fullIdentityLine => '$fullName · ${role.displayLabel} · $academicId';

  /// Compact contextual header line shown in Class Details (`Dr. Karim El-Sayed · FAC-1042`).
  String get compactIdentityLine => '$fullName · $academicId';

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'fullName': fullName,
      'role': role.name,
      'academicId': academicId,
      'email': email,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  factory AuthUser.fromMap(Map<String, dynamic> map) {
    return AuthUser(
      uid: map['uid'] as String? ?? '',
      fullName: map['fullName'] as String? ?? '',
      role: UserRole.fromStorage(map['role'] as String?),
      academicId: map['academicId'] as String? ?? '',
      email: map['email'] as String? ?? '',
      createdAt: parseFirestoreDateTime(map['createdAt']),
    );
  }

  AuthUser copyWith({
    String? uid,
    String? fullName,
    UserRole? role,
    String? academicId,
    String? email,
    DateTime? createdAt,
  }) {
    return AuthUser(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      academicId: academicId ?? this.academicId,
      email: email ?? this.email,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
