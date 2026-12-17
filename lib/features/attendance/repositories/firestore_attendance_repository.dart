import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_helpers.dart';
import '../../authentication/models/auth_user.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session.dart';
import '../models/geo_point_data.dart';
import 'attendance_repository.dart';

/// Cloud Firestore implementation of [AttendanceRepository].
class FirestoreAttendanceRepository implements AttendanceRepository {
  final FirebaseFirestore _firestore;

  FirestoreAttendanceRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _firestore.collection(FirestoreCollections.attendanceSessions);

  CollectionReference<Map<String, dynamic>> get _records =>
      _firestore.collection(FirestoreCollections.attendanceRecords);

  CollectionReference<Map<String, dynamic>> get _classes =>
      _firestore.collection(FirestoreCollections.classes);

  @override
  Future<AttendanceSession> startSession({
    required String classId,
    required AuthUser teacher,
    required AttendanceSessionMode mode,
    required GeoPointData teacherLocation,
    required double allowedRadius,
    required Duration duration,
    String? quizId,
  }) async {
    final DocumentReference<Map<String, dynamic>> sessionRef = _sessions.doc();
    final DateTime now = DateTime.now();
    final DateTime expiry = now.add(duration);

    final WriteBatch batch = _firestore.batch();
    batch.set(sessionRef, <String, dynamic>{
      'sessionId': sessionRef.id,
      'classId': classId,
      'teacherId': teacher.uid,
      'mode': mode.storageValue,
      'teacherLocation': teacherLocation.toMap(),
      'allowedRadius': allowedRadius,
      'startTime': FieldValue.serverTimestamp(),
      'expiryTime': Timestamp.fromDate(expiry),
      'status': AttendanceSessionStatus.active.name,
      'quizId': ?quizId,
    });

    batch.update(_classes.doc(classId), <String, dynamic>{
      'activeSessionId': sessionRef.id,
      'activeSessionExpiry': Timestamp.fromDate(expiry),
    });

    if (quizId != null && quizId.isNotEmpty) {
      batch.update(
        _firestore.collection(FirestoreCollections.quizzes).doc(quizId),
        <String, dynamic>{'sessionId': sessionRef.id},
      );
    }

    await batch.commit();

    return AttendanceSession(
      sessionId: sessionRef.id,
      classId: classId,
      teacherId: teacher.uid,
      mode: mode,
      teacherLocation: teacherLocation,
      allowedRadius: allowedRadius,
      startTime: now,
      expiryTime: expiry,
      status: AttendanceSessionStatus.active,
      quizId: quizId,
    );
  }

  @override
  Future<void> closeSession({
    required String sessionId,
    required String classId,
  }) async {
    final WriteBatch batch = _firestore.batch();
    batch.update(_sessions.doc(sessionId), <String, dynamic>{
      'status': AttendanceSessionStatus.closed.name,
    });
    batch.update(_classes.doc(classId), <String, dynamic>{
      'activeSessionId': null,
      'activeSessionExpiry': null,
    });
    await batch.commit();
  }

  @override
  Future<AttendanceSession?> getSession(String sessionId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _sessions.doc(sessionId).get();
    if (!doc.exists || doc.data() == null) return null;
    return AttendanceSession.fromMap(doc.data()!, documentId: doc.id);
  }

  @override
  Future<List<AttendanceSession>> fetchClassSessions({
    required String classId,
    required String teacherId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _sessions
        .where('classId', isEqualTo: classId)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('startTime', descending: true)
        .get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              AttendanceSession.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
  }

  @override
  Stream<AttendanceSession?> watchSession(String sessionId) {
    return _sessions.doc(sessionId).snapshots().map((
      DocumentSnapshot<Map<String, dynamic>> doc,
    ) {
      if (!doc.exists || doc.data() == null) return null;
      return AttendanceSession.fromMap(doc.data()!, documentId: doc.id);
    });
  }

  @override
  Stream<List<AttendanceRecord>> watchSessionAttendanceRecords({
    required String sessionId,
    required String teacherId,
  }) {
    return _records
        .where('sessionId', isEqualTo: sessionId)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    AttendanceRecord.fromMap(doc.data(), documentId: doc.id),
              )
              .toList(growable: false);
        });
  }

  @override
  Future<List<AttendanceRecord>> fetchSessionAttendanceRecords({
    required String sessionId,
    required String teacherId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _records
        .where('sessionId', isEqualTo: sessionId)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('timestamp', descending: true)
        .get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              AttendanceRecord.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
  }

  @override
  Future<List<AttendanceRecord>> fetchStudentClassAttendanceRecords({
    required String classId,
    required String studentId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _records
        .where('classId', isEqualTo: classId)
        .where('studentId', isEqualTo: studentId)
        .orderBy('timestamp', descending: true)
        .get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              AttendanceRecord.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
  }

  @override
  Future<AttendanceRecord?> getStudentSessionRecord({
    required String sessionId,
    required String studentId,
  }) async {
    final String recordId = '${sessionId}_$studentId';
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _records.doc(recordId).get();
    if (!doc.exists || doc.data() == null) return null;
    return AttendanceRecord.fromMap(doc.data()!, documentId: doc.id);
  }

  @override
  Future<AttendanceRecord> submitAttendanceRecord({
    required AttendanceSession session,
    required AuthUser student,
    required GeoPointData studentLocation,
    int? quizScore,
    int? quizTotal,
  }) async {
    final String recordId = '${session.sessionId}_${student.uid}';
    final double distance =
        session.teacherLocation.distanceMetersTo(studentLocation);
    final AttendanceRecordStatus status = distance <= session.allowedRadius
        ? AttendanceRecordStatus.present
        : AttendanceRecordStatus.rejected;

    await _records.doc(recordId).set(<String, dynamic>{
      'recordId': recordId,
      'sessionId': session.sessionId,
      'classId': session.classId,
      'teacherId': session.teacherId,
      'studentId': student.uid,
      'studentName': student.fullName,
      'studentAcademicId': student.academicId,
      'timestamp': FieldValue.serverTimestamp(),
      'studentLocation': studentLocation.toMap(),
      'distance': distance,
      'status': status.name,
      'quizScore': ?quizScore,
      'quizTotal': ?quizTotal,
    });

    return AttendanceRecord(
      recordId: recordId,
      sessionId: session.sessionId,
      classId: session.classId,
      teacherId: session.teacherId,
      studentId: student.uid,
      studentName: student.fullName,
      studentAcademicId: student.academicId,
      timestamp: DateTime.now(),
      studentLocation: studentLocation,
      distance: distance,
      status: status,
      quizScore: quizScore,
      quizTotal: quizTotal,
    );
  }

  @override
  Future<void> updateStudentQuizScore({
    required String sessionId,
    required String studentId,
    required int quizScore,
    required int quizTotal,
  }) async {
    final String recordId = '${sessionId}_$studentId';
    final DocumentReference<Map<String, dynamic>> docRef = _records.doc(recordId);
    final DocumentSnapshot<Map<String, dynamic>> snapshot = await docRef.get();
    if (!snapshot.exists) return;
    await docRef.update(<String, dynamic>{
      'quizScore': quizScore,
      'quizTotal': quizTotal,
    });
  }
}
