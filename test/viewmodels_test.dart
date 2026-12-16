import 'package:classtrack/core/services/device_permissions_service.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/features/attendance/models/attendance_record.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/authentication/repositories/mock_auth_repository.dart';
import 'package:classtrack/features/authentication/viewmodels/authentication_viewmodel.dart';
import 'package:classtrack/features/class_details/models/enrolled_student.dart';
import 'package:classtrack/features/class_details/repositories/enrollment_repository.dart';
import 'package:classtrack/features/class_details/repositories/mock_enrollment_repository.dart';
import 'package:classtrack/features/class_details/viewmodels/class_details_viewmodel.dart';
import 'package:classtrack/features/profile_identity/models/device_permission_item.dart';
import 'package:classtrack/features/profile_identity/repositories/mock_profile_repository.dart';
import 'package:classtrack/features/profile_identity/viewmodels/profile_viewmodel.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/models/quiz_submission.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/teacher_classes/models/class_summary.dart';
import 'package:classtrack/features/teacher_classes/repositories/class_repository.dart';
import 'package:classtrack/features/teacher_classes/repositories/mock_class_repository.dart';
import 'package:classtrack/features/teacher_classes/viewmodels/teacher_classes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingClassRepository implements ClassRepository {
  @override
  Future<ClassSummary> createClass({
    required AuthUser teacher,
    required String courseCode,
    required String courseName,
    required String section,
  }) {
    throw Exception('network error');
  }

  @override
  Future<List<ClassSummary>> fetchTeacherClasses(String teacherId) {
    throw Exception('network error');
  }

  @override
  Future<ClassSummary?> findClassByJoinCode(String joinCode) async => null;

  @override
  Future<ClassSummary?> getClassById(String classId) {
    throw Exception('load error');
  }

  @override
  Stream<ClassSummary?> watchClassById(String classId) =>
      const Stream<ClassSummary?>.empty();

  @override
  Stream<List<ClassSummary>> watchTeacherClasses(String teacherId) =>
      const Stream<List<ClassSummary>>.empty();
}

class _FailingEnrollmentRepository implements EnrollmentRepository {
  @override
  Future<List<EnrolledStudent>> fetchClassEnrollments({
    required String classId,
    required String teacherId,
  }) {
    throw Exception('load error');
  }

  @override
  Future<List<String>> fetchStudentEnrolledClassIds(String studentId) async =>
      const <String>[];

  @override
  Future<EnrolledStudent> joinClassByCode({
    required AuthUser student,
    required String joinCode,
  }) {
    throw Exception('join error');
  }

  @override
  Stream<List<EnrolledStudent>> watchClassEnrollments({
    required String classId,
    required String teacherId,
  }) => const Stream<List<EnrolledStudent>>.empty();
}

class _MutablePermissionsService implements DevicePermissionsService {
  DevicePermissionStatus locationStatus = DevicePermissionStatus.denied;
  DevicePermissionStatus cameraStatus = DevicePermissionStatus.granted;

  @override
  Future<List<DevicePermissionItem>> getPermissions() async {
    return <DevicePermissionItem>[
      DevicePermissionItem(
        type: DevicePermissionType.location,
        title: 'Location Services',
        subtitle: 'Required for GPS attendance',
        status: locationStatus,
      ),
      DevicePermissionItem(
        type: DevicePermissionType.camera,
        title: 'Camera Access',
        subtitle: 'Used for class QR scanning',
        status: cameraStatus,
      ),
    ];
  }

  @override
  Future<DevicePermissionItem> requestPermission(
    DevicePermissionType type,
  ) async {
    if (type == DevicePermissionType.location) {
      locationStatus = DevicePermissionStatus.granted;
    } else {
      cameraStatus = DevicePermissionStatus.granted;
    }
    final List<DevicePermissionItem> list = await getPermissions();
    return list.firstWhere((DevicePermissionItem e) => e.type == type);
  }
}

void main() {
  group('AuthenticationViewModel', () {
    late MockClassTrackStore store;
    late MockAuthRepository authRepo;
    late AuthenticationViewModel viewModel;

    setUp(() {
      store = MockClassTrackStore();
      authRepo = MockAuthRepository(store, simulatedLatency: Duration.zero);
      viewModel = AuthenticationViewModel(authRepo);
    });

    test('validates inputs based on auth mode and selected role', () {
      expect(viewModel.validateEmail(''), isNotNull);
      expect(viewModel.validateEmail('not-an-email'), isNotNull);
      expect(viewModel.validateEmail('tariq.mansour@nctu.edu.eg'), isNull);

      expect(viewModel.validatePassword('123'), isNotNull);
      expect(viewModel.validatePassword('123456'), isNull);

      expect(viewModel.validateFullName(''), isNull);
      expect(viewModel.validateAcademicId(''), isNull);

      viewModel.switchMode(AuthMode.signUp);
      expect(viewModel.validateFullName(''), isNotNull);
      expect(viewModel.validateAcademicId(''), contains('Student ID'));

      viewModel.selectRole(UserRole.teacher);
      expect(viewModel.validateAcademicId(''), contains('Staff ID'));
    });

    test('toggles password visibility and authenticates seeded and new users', () async {
      expect(viewModel.isPasswordObscured, isTrue);
      viewModel.togglePasswordVisibility();
      expect(viewModel.isPasswordObscured, isFalse);

      final AuthUser? missing = await viewModel.signIn(
        email: 'unknown@nctu.edu.eg',
        password: 'password123',
      );
      expect(missing, isNull);
      expect(viewModel.errorMessage, contains('No ClassTrack account'));

      viewModel.switchMode(AuthMode.signUp);
      viewModel.selectRole(UserRole.student);
      final AuthUser? registered = await viewModel.signUp(
        fullName: 'Amina Farouk',
        academicId: '20240091',
        email: 'amina.farouk@nctu.edu.eg',
        password: 'secret123',
      );
      expect(registered, isNotNull);
      expect(registered!.fullName, 'Amina Farouk');
      expect(registered.academicId, '20240091');
      expect(registered.role, UserRole.student);

      await viewModel.signOut();
      viewModel.switchMode(AuthMode.signIn);
      final AuthUser? wrongPw = await viewModel.signIn(
        email: 'amina.farouk@nctu.edu.eg',
        password: 'wrongpassword',
      );
      expect(wrongPw, isNull);
      expect(viewModel.errorMessage, contains('Incorrect password'));

      final bool resetSent = await viewModel.sendPasswordReset(
        'amina.farouk@nctu.edu.eg',
      );
      expect(resetSent, isTrue);
      expect(viewModel.infoMessage, contains('amina.farouk@nctu.edu.eg'));
    });
  });

  group('ProfileViewModel', () {
    test('loads authenticated user dynamically and updates device permissions', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAuthRepository authRepo = MockAuthRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final _MutablePermissionsService perms = _MutablePermissionsService();
      final MockProfileRepository profileRepo = MockProfileRepository(
        store,
        authRepo,
        perms,
      );
      final ProfileViewModel viewModel = ProfileViewModel(profileRepo);

      await authRepo.signIn(
        email: 'tariq.mansour@nctu.edu.eg',
        password: 'password123',
      );
      await viewModel.loadProfile();

      expect(viewModel.user?.fullName, 'Tariq Mansour');
      expect(viewModel.user?.academicId, '20231408');
      expect(viewModel.permissions.first.status, DevicePermissionStatus.denied);

      await viewModel.requestPermission(DevicePermissionType.location);
      expect(viewModel.permissions.first.status, DevicePermissionStatus.granted);

      final bool signedOut = await viewModel.signOut();
      expect(signedOut, isTrue);
      expect(viewModel.user, isNull);
    });
  });

  group('TeacherClassesViewModel', () {
    test('loads seeded classes, creates new class, and surfaces repository errors', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockClassRepository repo = MockClassRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final TeacherClassesViewModel viewModel = TeacherClassesViewModel(repo);

      const AuthUser teacher = AuthUser(
        uid: 'teacher_fac_1042',
        fullName: 'Dr. Karim El-Sayed',
        role: UserRole.teacher,
        academicId: 'FAC-1042',
        email: 'karim.elsayed@nctu.edu.eg',
      );

      await viewModel.loadClasses(teacher.uid);
      expect(viewModel.classes.length, 3);
      expect(viewModel.classes.first.courseCode, 'CS402');
      expect(viewModel.classes.first.formattedRemainingTime, '01:18');

      final ClassSummary? created = await viewModel.createClass(
        teacher: teacher,
        courseCode: 'ai405',
        courseName: 'Applied Machine Learning',
        section: 'Section A',
      );
      expect(created, isNotNull);
      expect(created!.courseCode, 'AI405');
      expect(created.joinCode, startsWith('CT-'));
      expect(viewModel.classes.length, 4);
      expect(viewModel.classes.first.courseCode, 'AI405');

      final TeacherClassesViewModel failingVm = TeacherClassesViewModel(
        _FailingClassRepository(),
      );
      await failingVm.loadClasses(teacher.uid);
      expect(failingVm.errorMessage, isNotNull);
      viewModel.dispose();
    });
  });

  group('ClassDetailsViewModel', () {
    test('loads class detail, tracks copy state timer, and handles errors', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockClassRepository classRepo = MockClassRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final MockEnrollmentRepository enrollmentRepo = MockEnrollmentRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final ClassDetailsViewModel viewModel = ClassDetailsViewModel(
        classRepo,
        enrollmentRepo,
      );

      await viewModel.loadClassDetail('class_cs402');
      expect(viewModel.detail?.summary.joinCode, 'CT-8492');
      expect(viewModel.detail?.enrolledStudents.length, 4);

      expect(viewModel.codeCopied, isFalse);
      viewModel.markCodeCopied();
      expect(viewModel.codeCopied, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 1600));
      expect(viewModel.codeCopied, isFalse);

      final ClassDetailsViewModel failingVm = ClassDetailsViewModel(
        _FailingClassRepository(),
        _FailingEnrollmentRepository(),
      );
      await failingVm.loadClassDetail('bad');
      expect(failingVm.errorMessage, isNotNull);
      viewModel.dispose();
    });
  });

  group('AttendanceRepository & QuizRepository', () {
    test('computes GPS radius check, prevents duplicate attendance, and grades 5-question quiz', () async {
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository();
      final MockQuizRepository quizRepo = MockQuizRepository();

      const AuthUser teacher = AuthUser(
        uid: 'teacher_1',
        fullName: 'Dr. Karim El-Sayed',
        role: UserRole.teacher,
        academicId: 'FAC-1042',
        email: 'karim.elsayed@nctu.edu.eg',
      );
      const AuthUser student = AuthUser(
        uid: 'student_1',
        fullName: 'Tariq Mansour',
        role: UserRole.student,
        academicId: '20231408',
        email: 'tariq.mansour@nctu.edu.eg',
      );

      const GeoPointData nctuRoom = GeoPointData(
        latitude: 30.0285,
        longitude: 31.4912,
      );
      final AttendanceSession session = await attendanceRepo.startSession(
        classId: 'class_cs402',
        teacher: teacher,
        mode: AttendanceSessionMode.locationRestrictedQuiz,
        teacherLocation: nctuRoom,
        allowedRadius: 50.0,
        duration: const Duration(minutes: 2),
        quizId: 'quiz_1',
      );

      final List<QuizQuestion> questions = List<QuizQuestion>.generate(
        5,
        (int i) => QuizQuestion(
          questionId: 'q_$i',
          order: i,
          prompt: 'Question ${i + 1}',
          options: const <String>['A', 'B', 'C', 'D'],
          correctOptionIndex: 1,
        ),
      );
      final Quiz quiz = await quizRepo.createQuizWithQuestions(
        quiz: Quiz(
          quizId: 'quiz_1',
          sessionId: session.sessionId,
          classId: 'class_cs402',
          teacherId: teacher.uid,
          title: 'Lecture Check',
        ),
        questions: questions,
      );

      final QuizSubmission submission = await quizRepo.submitQuizAnswers(
        quiz: quiz,
        questions: questions,
        student: student,
        selectedAnswers: const <int>[1, 1, 0, 1, 2],
      );
      expect(submission.score, 3);
      expect(submission.totalQuestions, 5);

      final AttendanceRecord record = await attendanceRepo.submitAttendanceRecord(
        session: session,
        student: student,
        studentLocation: const GeoPointData(
          latitude: 30.02855,
          longitude: 31.49125,
        ),
        quizScore: submission.score,
        quizTotal: submission.totalQuestions,
      );
      expect(record.status, AttendanceRecordStatus.present);
      expect(record.distance, lessThan(50.0));
      expect(record.quizScore, 3);

      await expectLater(
        attendanceRepo.submitAttendanceRecord(
          session: session,
          student: student,
          studentLocation: nctuRoom,
        ),
        throwsStateError,
      );
    });
  });
}
