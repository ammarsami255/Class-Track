import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_helpers.dart';
import '../../authentication/models/auth_user.dart';
import '../models/class_summary.dart';
import 'class_repository.dart';

/// Cloud Firestore implementation of [ClassRepository].
class FirestoreClassRepository implements ClassRepository {
  final FirebaseFirestore _firestore;
  final math.Random _random = math.Random.secure();

  FirestoreClassRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _classes =>
      _firestore.collection(FirestoreCollections.classes);

  CollectionReference<Map<String, dynamic>> get _joinCodes =>
      _firestore.collection(FirestoreCollections.joinCodes);

  @override
  Stream<List<ClassSummary>> watchTeacherClasses(String teacherId) {
    return _classes
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    ClassSummary.fromMap(doc.data(), documentId: doc.id),
              )
              .toList(growable: false);
        });
  }

  @override
  Future<List<ClassSummary>> fetchTeacherClasses(String teacherId) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _classes
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              ClassSummary.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
  }

  @override
  Stream<ClassSummary?> watchClassById(String classId) {
    return _classes.doc(classId).snapshots().map((
      DocumentSnapshot<Map<String, dynamic>> doc,
    ) {
      if (!doc.exists || doc.data() == null) return null;
      return ClassSummary.fromMap(doc.data()!, documentId: doc.id);
    });
  }

  @override
  Future<ClassSummary?> getClassById(String classId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _classes.doc(classId).get();
    if (!doc.exists || doc.data() == null) return null;
    return ClassSummary.fromMap(doc.data()!, documentId: doc.id);
  }

  @override
  Future<ClassSummary?> findClassByJoinCode(String joinCode) async {
    final String normalized = joinCode.trim().toUpperCase();
    if (normalized.isEmpty) return null;

    final DocumentSnapshot<Map<String, dynamic>> codeDoc =
        await _joinCodes.doc(normalized).get();
    if (!codeDoc.exists || codeDoc.data() == null) return null;

    final Map<String, dynamic> data = codeDoc.data()!;
    final String classId = data['classId'] as String? ?? '';
    if (classId.isEmpty) return null;

    return ClassSummary(
      id: classId,
      courseCode: data['courseCode'] as String? ?? '',
      courseName: data['name'] as String? ?? '',
      section: data['section'] as String? ?? '',
      description: data['section'] as String? ?? '',
      joinCode: normalized,
      enrolledCount: 0,
      isActive: data['isActive'] as bool? ?? true,
      hasActiveSession: false,
      teacherId: data['teacherId'] as String? ?? '',
      teacherName: data['teacherName'] as String? ?? '',
      teacherAcademicId: data['teacherAcademicId'] as String? ?? '',
    );
  }

  @override
  Future<ClassSummary> createClass({
    required AuthUser teacher,
    required String courseCode,
    required String courseName,
    required String section,
  }) async {
    final String normalizedCode = courseCode.trim().toUpperCase();
    final String normalizedName = courseName.trim();
    final String normalizedSection = section.trim();
    final String joinCode = await _allocateUniqueJoinCode();

    final DocumentReference<Map<String, dynamic>> classRef = _classes.doc();
    final DocumentReference<Map<String, dynamic>> joinCodeRef =
        _joinCodes.doc(joinCode);

    final WriteBatch batch = _firestore.batch();
    batch.set(classRef, <String, dynamic>{
      'classId': classRef.id,
      'courseCode': normalizedCode,
      'name': normalizedName,
      'description': normalizedSection,
      'section': normalizedSection,
      'teacherId': teacher.uid,
      'teacherName': teacher.fullName,
      'teacherAcademicId': teacher.academicId,
      'joinCode': joinCode,
      'enrolledCount': 0,
      'isActive': true,
      'activeSessionId': null,
      'activeSessionExpiry': null,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(joinCodeRef, <String, dynamic>{
      'joinCode': joinCode,
      'classId': classRef.id,
      'courseCode': normalizedCode,
      'name': normalizedName,
      'section': normalizedSection,
      'teacherId': teacher.uid,
      'teacherName': teacher.fullName,
      'teacherAcademicId': teacher.academicId,
      'isActive': true,
    });

    await batch.commit();

    return ClassSummary(
      id: classRef.id,
      courseCode: normalizedCode,
      courseName: normalizedName,
      section: normalizedSection,
      description: normalizedSection,
      joinCode: joinCode,
      enrolledCount: 0,
      isActive: true,
      hasActiveSession: false,
      teacherId: teacher.uid,
      teacherName: teacher.fullName,
      teacherAcademicId: teacher.academicId,
      createdAt: DateTime.now(),
    );
  }

  Future<String> _allocateUniqueJoinCode() async {
    for (int attempt = 0; attempt < 8; attempt++) {
      final int digits = 1000 + _random.nextInt(9000);
      final String candidate = 'CT-$digits';
      final DocumentSnapshot<Map<String, dynamic>> existing =
          await _joinCodes.doc(candidate).get();
      if (!existing.exists) return candidate;
    }
    final int fallback =
        1000 + (DateTime.now().millisecondsSinceEpoch % 9000);
    return 'CT-$fallback';
  }
}
