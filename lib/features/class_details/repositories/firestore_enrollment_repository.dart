import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_helpers.dart';
import '../../authentication/models/auth_user.dart';
import '../models/enrolled_student.dart';
import 'enrollment_repository.dart';

/// Cloud Firestore implementation of [EnrollmentRepository].
class FirestoreEnrollmentRepository implements EnrollmentRepository {
  final FirebaseFirestore _firestore;

  FirestoreEnrollmentRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _enrollments =>
      _firestore.collection(FirestoreCollections.enrollments);

  CollectionReference<Map<String, dynamic>> get _joinCodes =>
      _firestore.collection(FirestoreCollections.joinCodes);

  CollectionReference<Map<String, dynamic>> get _classes =>
      _firestore.collection(FirestoreCollections.classes);

  @override
  Stream<List<EnrolledStudent>> watchClassEnrollments({
    required String classId,
    required String teacherId,
  }) {
    return _enrollments
        .where('classId', isEqualTo: classId)
        .where('teacherId', isEqualTo: teacherId)
        .where('status', isEqualTo: EnrollmentStatus.active.name)
        .orderBy('enrolledAt', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    EnrolledStudent.fromMap(doc.data(), documentId: doc.id),
              )
              .toList(growable: false);
        });
  }

  @override
  Future<List<EnrolledStudent>> fetchClassEnrollments({
    required String classId,
    required String teacherId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _enrollments
        .where('classId', isEqualTo: classId)
        .where('teacherId', isEqualTo: teacherId)
        .where('status', isEqualTo: EnrollmentStatus.active.name)
        .orderBy('enrolledAt', descending: true)
        .get();

    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              EnrolledStudent.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
  }

  @override
  Future<List<String>> fetchStudentEnrolledClassIds(String studentId) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _enrollments
        .where('studentId', isEqualTo: studentId)
        .where('status', isEqualTo: EnrollmentStatus.active.name)
        .orderBy('enrolledAt', descending: true)
        .get();

    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              doc.data()['classId'] as String? ?? '',
        )
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Stream<List<EnrolledStudent>> watchStudentEnrollments(String studentId) {
    return _enrollments
        .where('studentId', isEqualTo: studentId)
        .where('status', isEqualTo: EnrollmentStatus.active.name)
        .orderBy('enrolledAt', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    EnrolledStudent.fromMap(doc.data(), documentId: doc.id),
              )
              .toList(growable: false);
        });
  }

  @override
  Future<EnrolledStudent> joinClassByCode({
    required AuthUser student,
    required String joinCode,
  }) async {
    final String normalizedCode = joinCode.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      throw ArgumentError('Join code is required.');
    }

    final DocumentSnapshot<Map<String, dynamic>> codeSnap =
        await _joinCodes.doc(normalizedCode).get();
    if (!codeSnap.exists || codeSnap.data() == null) {
      throw StateError('No active class found for join code $normalizedCode.');
    }

    final Map<String, dynamic> codeData = codeSnap.data()!;
    final bool isActive = codeData['isActive'] as bool? ?? false;
    final String classId = codeData['classId'] as String? ?? '';
    final String teacherId = codeData['teacherId'] as String? ?? '';
    if (!isActive || classId.isEmpty || teacherId.isEmpty) {
      throw StateError('This class is not accepting enrollments.');
    }

    final String enrollmentId = '${classId}_${student.uid}';
    final DocumentReference<Map<String, dynamic>> enrollmentRef =
        _enrollments.doc(enrollmentId);
    try {
      final DocumentSnapshot<Map<String, dynamic>> existing =
          await enrollmentRef.get();
      if (existing.exists) {
        throw StateError('You are already enrolled in this class.');
      }

      final WriteBatch batch = _firestore.batch();
      batch.set(enrollmentRef, <String, dynamic>{
        'enrollmentId': enrollmentId,
        'classId': classId,
        'studentId': student.uid,
        'studentName': student.fullName,
        'studentAcademicId': student.academicId,
        'teacherId': teacherId,
        'joinCode': normalizedCode,
        'attendancePercent': 100,
        'status': EnrollmentStatus.active.name,
        'enrolledAt': FieldValue.serverTimestamp(),
      });
      batch.update(_classes.doc(classId), <String, dynamic>{
        'enrolledCount': FieldValue.increment(1),
      });

      await batch.commit();
    } on FirebaseException catch (e) {
      switch (e.code) {
        case 'already-exists':
          throw StateError('You are already enrolled in this class.');
        case 'permission-denied':
          throw StateError(
            'Enrollment denied. Confirm your student account is active and try again.',
          );
        case 'unavailable':
          throw StateError(
            'Network unavailable. Check your connection and try again.',
          );
        default:
          throw StateError('Unable to enroll (${e.code}). Please try again.');
      }
    }

    return EnrolledStudent(
      id: enrollmentId,
      classId: classId,
      userId: student.uid,
      fullName: student.fullName,
      studentId: student.academicId,
      attendancePercent: 100,
      status: EnrollmentStatus.active,
      enrolledAt: DateTime.now(),
    );
  }
}
