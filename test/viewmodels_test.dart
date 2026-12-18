import 'package:classtrack/core/services/device_permissions_service.dart';
import 'package:classtrack/core/services/location_service.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/features/attendance/models/attendance_record.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/attendance/viewmodels/live_dashboard_viewmodel.dart';
import 'package:classtrack/features/attendance/viewmodels/mode_1_punch_in_viewmodel.dart';
import 'package:classtrack/features/attendance/viewmodels/start_session_viewmodel.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/authentication/repositories/mock_auth_repository.dart';
import 'package:classtrack/features/authentication/viewmodels/authentication_viewmodel.dart';
import 'package:classtrack/features/class_details/models/enrolled_student.dart';
import 'package:classtrack/features/class_details/repositories/enrollment_repository.dart';
import 'package:classtrack/features/class_details/repositories/mock_enrollment_repository.dart';
import 'package:classtrack/features/class_details/viewmodels/class_details_viewmodel.dart';
import 'package:classtrack/features/class_history/models/class_history_models.dart';
import 'package:classtrack/features/class_history/viewmodels/student_class_history_viewmodel.dart';
import 'package:classtrack/features/class_history/viewmodels/teacher_class_history_viewmodel.dart';
import 'package:classtrack/features/error_edge_cases/models/system_error_case.dart';
import 'package:classtrack/features/error_edge_cases/viewmodels/error_edge_case_viewmodel.dart';
import 'package:classtrack/features/profile_identity/models/device_permission_item.dart';
import 'package:classtrack/features/profile_identity/repositories/mock_profile_repository.dart';
import 'package:classtrack/features/profile_identity/viewmodels/profile_viewmodel.dart';
import 'package:classtrack/features/qr_scanner/viewmodels/qr_scanner_viewmodel.dart';
import 'package:classtrack/features/quiz/models/ai_essay_evaluation.dart';
import 'package:classtrack/features/quiz/models/essay_rubric.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_draft.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/models/quiz_submission.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/quiz/repositories/quiz_repository.dart';
import 'package:classtrack/features/quiz/viewmodels/location_quiz_viewmodel.dart';
import 'package:classtrack/features/quiz/viewmodels/quiz_editor_viewmodel.dart';
import 'package:classtrack/features/quiz/viewmodels/quiz_result_viewmodel.dart';
import 'package:classtrack/features/quiz/viewmodels/submission_review_viewmodel.dart';
import 'package:classtrack/features/student_classes/models/student_enrolled_class_item.dart';
import 'package:classtrack/features/student_classes/viewmodels/student_classes_viewmodel.dart';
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
  Stream<List<EnrolledStudent>> watchStudentEnrollments(String studentId) =>
      const Stream<List<EnrolledStudent>>.empty();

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

  @override
  Future<bool> openSettings() async => true;
}

class _ThrowingPermissionsService implements DevicePermissionsService {
  @override
  Future<List<DevicePermissionItem>> getPermissions() {
    throw UnimplementedError('locationWhenInUse not implemented on web');
  }

  @override
  Future<DevicePermissionItem> requestPermission(DevicePermissionType type) {
    throw UnimplementedError('not supported');
  }

  @override
  Future<bool> openSettings() async => false;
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

    test('rejects sign-in when selected role does not match account role', () async {
      viewModel.selectRole(UserRole.student);
      final AuthUser? teacherAsStudent = await viewModel.signIn(
        email: 'karim.elsayed@nctu.edu.eg',
        password: 'nctu2026',
      );
      expect(teacherAsStudent, isNull);
      expect(viewModel.currentUser, isNull);
      expect(store.currentUser, isNull);
      expect(
        viewModel.errorMessage,
        'Incorrect email for student sign-in. This account is registered as a teacher.',
      );

      viewModel.selectRole(UserRole.teacher);
      final AuthUser? studentAsTeacher = await viewModel.signIn(
        email: 'tariq.mansour@nctu.edu.eg',
        password: 'nctu2026',
      );
      expect(studentAsTeacher, isNull);
      expect(viewModel.currentUser, isNull);
      expect(store.currentUser, isNull);
      expect(
        viewModel.errorMessage,
        'Incorrect email for teacher sign-in. This account is registered as a student.',
      );

      viewModel.selectRole(UserRole.student);
      final AuthUser? matched = await viewModel.signIn(
        email: 'tariq.mansour@nctu.edu.eg',
        password: 'nctu2026',
      );
      expect(matched, isNotNull);
      expect(matched!.role, UserRole.student);
      expect(viewModel.errorMessage, isNull);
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

    test('preserves loaded user profile even when device permissions plugin throws', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAuthRepository authRepo = MockAuthRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final MockProfileRepository profileRepo = MockProfileRepository(
        store,
        authRepo,
        _ThrowingPermissionsService(),
      );
      final ProfileViewModel viewModel = ProfileViewModel(profileRepo);

      await authRepo.signIn(
        email: 'karim.elsayed@nctu.edu.eg',
        password: 'password123',
      );
      await viewModel.loadProfile();

      expect(viewModel.user?.fullName, 'Dr. Karim El-Sayed');
      expect(viewModel.user?.role, UserRole.teacher);
      expect(viewModel.errorMessage, isNull);
      expect(viewModel.permissions, isEmpty);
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

    test('ticks active session countdown every second and flips to inactive on expiry', () async {
      final MockClassTrackStore store = MockClassTrackStore(
        seedInitialData: false,
      );
      final DateTime expiry = DateTime.now().add(
        const Duration(milliseconds: 2200),
      );
      store.classes.add(
        ClassSummary(
          id: 'class_live',
          courseCode: 'IT-123',
          courseName: 'Osama',
          section: '3',
          joinCode: 'CT-8179',
          enrolledCount: 0,
          hasActiveSession: true,
          activeSessionId: 'sess_live',
          activeSessionExpiry: expiry,
          teacherId: 'teacher_live',
          teacherName: 'Ammar Sami',
          teacherAcademicId: '123456',
        ),
      );

      final TeacherClassesViewModel viewModel = TeacherClassesViewModel(
        MockClassRepository(store, simulatedLatency: Duration.zero),
      );
      int notifications = 0;
      viewModel.addListener(() => notifications++);

      await viewModel.loadClasses('teacher_live');
      final String? initialLabel = viewModel.classes.first.formattedRemainingTime;
      expect(viewModel.classes.first.isSessionCurrentlyActive, isTrue);
      expect(initialLabel, anyOf('00:03', '00:02'));

      final int notificationsBeforeTick = notifications;
      await Future<void>.delayed(const Duration(milliseconds: 1150));
      expect(notifications, greaterThan(notificationsBeforeTick));
      final String? tickedLabel = viewModel.classes.first.formattedRemainingTime;
      expect(tickedLabel, isNot(equals(initialLabel)));

      await Future<void>.delayed(const Duration(milliseconds: 1400));
      expect(viewModel.classes.first.isSessionCurrentlyActive, isFalse);
      expect(viewModel.classes.first.formattedRemainingTime, isNull);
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
          questionCount: questions.length,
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

  group('QuizEditorViewModel', () {
    const ClassSummary sampleClass = ClassSummary(
      id: 'class_cs402',
      courseCode: 'CS402',
      courseName: 'Mobile Programming II',
      section: 'Section A',
      joinCode: 'CT-8492',
      enrolledCount: 34,
      hasActiveSession: false,
      teacherId: 'teacher_1',
      teacherName: 'Dr. Karim El-Sayed',
      teacherAcademicId: 'FAC-1042',
    );

    test(
      'supports dynamic question count, all 6 types, settings, and saves cleanly',
      () async {
        final MockQuizRepository quizRepo = MockQuizRepository();
        final QuizEditorViewModel viewModel = QuizEditorViewModel(quizRepo);
        viewModel.initialize(const QuizEditorArgs(classSummary: sampleClass));

        expect(viewModel.questionCount, 3);
        expect(viewModel.completedCount, 0);
        expect(viewModel.completionLabel, '0/3 complete');
        expect(viewModel.isAllComplete, isFalse);

        // Rejects save and jumps to first incomplete question (Q1)
        expect(await viewModel.saveQuiz(), isNull);
        expect(viewModel.activeQuestionIndex, 0);
        expect(viewModel.errorMessage, contains('Q1'));

        // Q1: MCQ Multi-correct with 5 options, custom title, attachment, explanation, 2.0 pts
        viewModel.updateQuestionTitle(0, 'Architecture Basics');
        viewModel.updatePrompt(0, 'Select core ClassTrack patterns:');
        viewModel.setAllowMultipleAnswers(0, true);
        viewModel.addMcqOption(0);
        expect(viewModel.questions[0].options.length, 5);
        viewModel.updateOption(0, 0, 'MVVM');
        viewModel.updateOption(0, 1, 'Repository');
        viewModel.updateOption(0, 2, 'Global Singletons Only');
        viewModel.updateOption(0, 3, 'Constructor DI');
        viewModel.updateOption(0, 4, 'Direct SQL in Widget');
        while (viewModel.questions[0].correctOptionIndices.length > 1) {
          viewModel.toggleCorrectOption(
            0,
            viewModel.questions[0].correctOptionIndices.last,
          );
        }
        viewModel.toggleCorrectOption(0, 1);
        viewModel.toggleCorrectOption(0, 3);
        if (!viewModel.questions[0].correctOptionIndices.contains(0)) {
          viewModel.toggleCorrectOption(0, 0);
        }
        viewModel.setQuestionPoints(0, 2.0);
        viewModel.updateAttachmentUrl(0, 'https://example.com/arch.png');
        viewModel.updateExplanation(
          0,
          'ClassTrack separates UI via MVVM and Repository abstraction.',
        );

        // Q2: True/False (1.5 pts)
        viewModel.setQuestionType(1, QuizQuestionType.trueFalse);
        viewModel.updatePrompt(1, 'Widgets should call Firestore directly.');
        viewModel.toggleCorrectOption(1, 1);
        viewModel.setQuestionPoints(1, 1.5);

        // Q3: Short Answer (1.0 pt)
        viewModel.setQuestionType(2, QuizQuestionType.shortAnswer);
        viewModel.updatePrompt(
          2,
          'Which ChangeNotifier method notifies listeners?',
        );
        viewModel.updateAcceptedAnswer(2, 0, 'notifyListeners');
        viewModel.addAcceptedAnswer(2);
        viewModel.updateAcceptedAnswer(2, 1, 'notifyListeners()');
        viewModel.setCaseSensitive(2, false);

        // Q4: Fill in the Blanks
        viewModel.addQuestion(type: QuizQuestionType.fillInTheBlank);
        viewModel.updatePrompt(3, 'In MVVM, Views observe ___ using ___.');
        viewModel.updateAcceptedAnswer(3, 0, 'ViewModel');
        viewModel.updateAcceptedAnswer(3, 1, 'Provider');

        // Q5: Matching (3 pairs)
        viewModel.addQuestion(type: QuizQuestionType.matching);
        viewModel.updatePrompt(4, 'Match each layer to its responsibility');
        viewModel.updateMatchingPair(4, 0, leftItem: 'Model', rightItem: 'Data');
        viewModel.updateMatchingPair(4, 1, leftItem: 'View', rightItem: 'Widgets');
        viewModel.addMatchingPair(4);
        viewModel.updateMatchingPair(
          4,
          2,
          leftItem: 'Repository',
          rightItem: 'Firestore',
        );

        // Test duplicate + reorder + Essay configuration
        viewModel.duplicateQuestion(4);
        expect(viewModel.questionCount, 6);
        viewModel.setQuestionType(5, QuizQuestionType.essay);
        viewModel.updatePrompt(
          5,
          'Explain how GPS geofencing works in Mode 2.',
        );
        viewModel.updateSampleAnswer(
          5,
          'Compares Haversine distance to allowed radius.',
        );
        viewModel.setQuestionPoints(5, 3.0);

        viewModel.reorderQuestion(5, 4);
        expect(viewModel.questions[4].type, QuizQuestionType.essay);
        expect(viewModel.questions[5].type, QuizQuestionType.matching);

        viewModel.updateQuizSettings(
          title: 'CS402 Midterm Quiz',
          description: 'Covers all dynamic formats',
          timeLimitSeconds: 180,
          passingScorePercent: 70.0,
          randomizeQuestions: true,
          randomizeOptions: true,
        );

        expect(viewModel.completedCount, 6);
        expect(viewModel.isAllComplete, isTrue);
        expect(viewModel.totalMarks, closeTo(9.5, 0.001));

        final QuizEditorResult? result = await viewModel.saveQuiz();
        expect(result, isNotNull);
        expect(result!.quiz.title, 'CS402 Midterm Quiz');
        expect(result.quiz.questionCount, 6);
        expect(result.quiz.totalMarks, closeTo(9.5, 0.001));
        expect(result.quiz.timeLimitSeconds, 180);
        expect(result.quiz.passingScorePercent, 70.0);
        expect(result.quiz.randomizeQuestions, isTrue);
        expect(result.quiz.randomizeOptions, isTrue);
        expect(result.questions.length, 6);
        expect(result.questions[0].options.length, 5);
        expect(result.questions[0].allowMultipleAnswers, isTrue);
        expect(result.questions[0].correctOptionIndices, <int>[0, 1, 3]);
        expect(
          result.questions[3].acceptedAnswers,
          <String>['ViewModel', 'Provider'],
        );
        expect(result.questions[4].type, QuizQuestionType.essay);
        expect(result.questions[5].matchingPairs.length, 3);

        final Quiz? stored = await quizRepo.getQuiz(result.quiz.quizId);
        expect(stored, isNotNull);
        final List<QuizQuestion> fetched = await quizRepo.fetchQuizQuestions(
          result.quiz.quizId,
        );
        expect(fetched.length, 6);

        // Shrinking saved quiz deletes stale questions cleanly
        viewModel.setQuestionCount(2);
        final QuizEditorResult? shrunk = await viewModel.saveQuiz();
        expect(shrunk, isNotNull);
        final List<QuizQuestion> shrunkFetched = await quizRepo
            .fetchQuizQuestions(shrunk!.quiz.quizId);
        expect(shrunkFetched.length, 2);
      },
    );

    test('surfaces calm error when QuizRepository save fails', () async {
      final QuizEditorViewModel viewModel = QuizEditorViewModel(
        _FailingQuizRepository(),
      );
      viewModel.initialize(const QuizEditorArgs(classSummary: sampleClass));
      for (int q = 0; q < viewModel.questionCount; q++) {
        viewModel.updatePrompt(q, 'Q$q');
        for (int o = 0; o < 4; o++) {
          viewModel.updateOption(q, o, 'O$o');
        }
      }

      expect(await viewModel.saveQuiz(), isNull);
      expect(viewModel.errorMessage, isNotNull);
      expect(viewModel.isSaving, isFalse);
    });
  });

  group('StartSessionViewModel', () {
    const AuthUser teacher = AuthUser(
      uid: 'teacher_1',
      fullName: 'Dr. Karim El-Sayed',
      role: UserRole.teacher,
      academicId: 'FAC-1042',
      email: 'karim.elsayed@nctu.edu.eg',
    );
    const ClassSummary sampleClass = ClassSummary(
      id: 'class_cs402',
      courseCode: 'CS402',
      courseName: 'Mobile Programming II',
      section: 'Section A',
      joinCode: 'CT-8492',
      enrolledCount: 34,
      hasActiveSession: false,
      teacherId: 'teacher_1',
      teacherName: 'Dr. Karim El-Sayed',
      teacherAcademicId: 'FAC-1042',
    );

    test('captures teacher GPS, enforces Mode 2 quiz readiness, and starts 120s session', () async {
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository();
      final MockLocationService locationService = MockLocationService();
      final StartSessionViewModel viewModel = StartSessionViewModel(
        attendanceRepo,
        locationService,
      );

      await viewModel.initialize(sampleClass);
      expect(viewModel.gpsAccuracyStatusText, '±4m · Ready');
      expect(viewModel.selectedMode, AttendanceSessionMode.locationRestrictedQuiz);
      expect(viewModel.selectedRadiusMeters, 25);

      // Mode 2 blocked without a saved quiz
      expect(await viewModel.startSession(teacher), isNull);
      expect(viewModel.errorMessage, contains('Create and save a quiz'));

      // Mode 1 succeeds without a quiz and sets 120s expiry
      viewModel.selectMode(AttendanceSessionMode.locationPunchIn);
      viewModel.selectRadius(50);
      final AttendanceSession? m1Session = await viewModel.startSession(teacher);
      expect(m1Session, isNotNull);
      expect(m1Session!.mode, AttendanceSessionMode.locationPunchIn);
      expect(m1Session.allowedRadius, 50.0);
      expect(
        m1Session.expiryTime.difference(m1Session.startTime).inSeconds,
        120,
      );

      // Mode 2 succeeds once QuizEditorResult is applied
      final MockQuizRepository quizRepo = MockQuizRepository();
      final List<QuizQuestion> questions = List<QuizQuestion>.generate(
        5,
        (int i) => QuizQuestion(
          questionId: 'q_$i',
          order: i,
          prompt: 'Q${i + 1}',
          options: const <String>['A', 'B', 'C', 'D'],
          correctOptionIndex: 1,
        ),
      );
      final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
        quiz: Quiz(
          quizId: 'quiz_cs402',
          sessionId: '',
          classId: 'class_cs402',
          teacherId: 'teacher_1',
          title: 'CS402 Quick Check',
          questionCount: questions.length,
          timeLimitSeconds: 180,
        ),
        questions: questions,
      );
      viewModel.selectMode(AttendanceSessionMode.locationRestrictedQuiz);
      viewModel.applySavedQuiz(
        QuizEditorResult(
          quiz: savedQuiz,
          questions: questions,
          draft: QuizDraft.fromSaved(quiz: savedQuiz, questions: questions),
        ),
      );

      final AttendanceSession? m2Session = await viewModel.startSession(teacher);
      expect(m2Session, isNotNull);
      expect(m2Session!.mode, AttendanceSessionMode.locationRestrictedQuiz);
      expect(m2Session.quizId, 'quiz_cs402');
      expect(
        m2Session.expiryTime.difference(m2Session.startTime).inSeconds,
        180,
      );
    });

    test('handles disabled GPS, permission deniedForever, and mock GPS cleanly', () async {
      final MockLocationService locationService = MockLocationService(
        nextError: const LocationException(
          LocationErrorType.serviceDisabled,
          'GPS disabled',
        ),
      );
      final StartSessionViewModel viewModel = StartSessionViewModel(
        MockAttendanceRepository(),
        locationService,
      );

      await viewModel.initialize(sampleClass);
      expect(viewModel.gpsAccuracyStatusText, 'Location Off');
      expect(viewModel.locationErrorType, LocationErrorType.serviceDisabled);

      await viewModel.openRecoverySettings();
      expect(locationService.openedLocationSettings, isTrue);

      locationService.nextError = const LocationException(
        LocationErrorType.permissionDeniedForever,
        'Denied forever',
      );
      await viewModel.captureTeacherLocation();
      expect(viewModel.gpsAccuracyStatusText, 'Permission Required');
      await viewModel.openRecoverySettings();
      expect(locationService.openedAppSettings, isTrue);

      locationService.nextError = const LocationException(
        LocationErrorType.mockedLocation,
        'Mock GPS detected',
      );
      await viewModel.captureTeacherLocation();
      expect(viewModel.gpsAccuracyStatusText, 'Mock GPS Blocked');
    });
  });

  group('LocationQuizViewModel & Dynamic Grading', () {
    const AuthUser student = AuthUser(
      uid: 'student_1',
      fullName: 'Nourhan Tarek',
      role: UserRole.student,
      academicId: '20240119',
      email: 'nourhan.tarek@nctu.edu.eg',
    );
    const ClassSummary sampleClass = ClassSummary(
      id: 'class_cs402',
      courseCode: 'CS402',
      courseName: 'Mobile Programming II',
      section: 'Section A',
      joinCode: 'CT-8492',
      enrolledCount: 34,
      hasActiveSession: true,
      teacherId: 'teacher_1',
      teacherName: 'Dr. Karim El-Sayed',
      teacherAcademicId: 'FAC-1042',
    );

    final List<QuizQuestion> mixedQuestions = <QuizQuestion>[
      const QuizQuestion(
        questionId: 'q_1',
        order: 0,
        prompt: 'Select MVVM layers',
        type: QuizQuestionType.mcq,
        options: <String>['View', 'ViewModel', 'HTTP Raw SQL'],
        allowMultipleAnswers: true,
        correctOptionIndices: <int>[0, 1],
        points: 2.0,
      ),
      const QuizQuestion(
        questionId: 'q_2',
        order: 1,
        prompt: 'Flutter uses Dart.',
        type: QuizQuestionType.trueFalse,
        options: <String>['True', 'False'],
        correctOptionIndices: <int>[0],
        points: 1.0,
      ),
      const QuizQuestion(
        questionId: 'q_3',
        order: 2,
        prompt: 'State management method in ChangeNotifier?',
        type: QuizQuestionType.shortAnswer,
        acceptedAnswers: <String>['notifyListeners'],
        caseSensitive: false,
        points: 1.0,
      ),
      const QuizQuestion(
        questionId: 'q_4',
        order: 3,
        prompt: 'Dart supports ___ and ___.',
        type: QuizQuestionType.fillInTheBlank,
        acceptedAnswers: <String>['AOT', 'JIT'],
        points: 2.0,
      ),
      const QuizQuestion(
        questionId: 'q_5',
        order: 4,
        prompt: 'Match tool to purpose',
        type: QuizQuestionType.matching,
        matchingPairs: <QuizMatchingPair>[
          QuizMatchingPair(leftItem: 'Provider', rightItem: 'DI'),
          QuizMatchingPair(leftItem: 'Firestore', rightItem: 'Database'),
        ],
        points: 2.0,
      ),
      const QuizQuestion(
        questionId: 'q_6',
        order: 5,
        prompt: 'Discuss offline resilience.',
        type: QuizQuestionType.essay,
        sampleAnswer: 'Cache and retry cleanly.',
        points: 2.0,
      ),
    ];

    test('evaluates all 6 types, records manual-review flag, and saves attendance', () async {
      final MockQuizRepository quizRepo = MockQuizRepository();
      final MockAttendanceRepository attendanceRepo = MockAttendanceRepository();
      final MockLocationService locationService = MockLocationService(
        initialReading: LocationReading(
          coordinates: const GeoPointData(latitude: 30.0444, longitude: 31.2357),
          accuracyMeters: 5.0,
          capturedAt: DateTime.now(),
        ),
      );
      final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
        quiz: const Quiz(
          quizId: 'quiz_mixed',
          sessionId: 'sess_mixed',
          classId: 'class_cs402',
          teacherId: 'teacher_1',
          title: 'Mixed Dynamic Quiz',
          questionCount: 6,
          totalMarks: 10.0,
          passingScorePercent: 60.0,
        ),
        questions: mixedQuestions,
      );
      final AttendanceSession session = AttendanceSession(
        sessionId: 'sess_mixed',
        classId: 'class_cs402',
        teacherId: 'teacher_1',
        mode: AttendanceSessionMode.locationRestrictedQuiz,
        quizId: 'quiz_mixed',
        teacherLocation: const GeoPointData(
          latitude: 30.0444,
          longitude: 31.2357,
        ),
        allowedRadius: 25,
        startTime: DateTime.now(),
        expiryTime: DateTime.now().add(const Duration(seconds: 120)),
        status: AttendanceSessionStatus.active,
      );

      final LocationQuizViewModel vm = LocationQuizViewModel(
        quizRepo,
        attendanceRepo,
        locationService,
      );
      await vm.initialize(
        LocationQuizArgs(
          classSummary: sampleClass,
          quiz: savedQuiz,
          preloadedQuestions: mixedQuestions,
          session: session,
          student: student,
        ),
      );

      expect(vm.isWithinAllowedRadius, isTrue);
      expect(vm.isAllAnswered, isFalse);

      vm.selectOption(mixedQuestions[0], 0);
      vm.selectOption(mixedQuestions[0], 1);
      vm.selectOption(mixedQuestions[1], 0);
      vm.updateTextAnswer(mixedQuestions[2], 'NOTIFYLisTeners');
      vm.updateBlankAnswer(mixedQuestions[3], 0, 'aot');
      vm.updateBlankAnswer(mixedQuestions[3], 1, 'JIT');
      vm.updateMatchingSelection(mixedQuestions[4], 'Provider', 'DI');
      vm.updateMatchingSelection(mixedQuestions[4], 'Firestore', 'Database');
      vm.updateTextAnswer(mixedQuestions[5], 'Use local state and retries.');

      expect(vm.isAllAnswered, isTrue);
      final QuizResultArgs? result = await vm.submitQuiz();
      vm.dispose();

      expect(result, isNotNull);
      expect(result!.submission.earnedMarks, closeTo(8.0, 0.001));
      expect(result.submission.totalMarks, closeTo(10.0, 0.001));
      expect(result.submission.hasPendingManualReview, isTrue);
      expect(result.submission.score, 5);
      expect(result.submission.passed, isTrue);
      expect(
        await quizRepo.getStudentSubmission(
          sessionId: 'sess_mixed',
          studentId: student.uid,
        ),
        isNotNull,
      );
      final List<AttendanceRecord> records = await attendanceRepo
          .watchSessionAttendanceRecords(
            sessionId: 'sess_mixed',
            teacherId: 'teacher_1',
          )
          .first;
      expect(records.length, 1);
      expect(records.first.status, AttendanceRecordStatus.present);
    });

    test('preserves grading under randomization and parses legacy 5-int submissions', () async {
      final MockQuizRepository quizRepo = MockQuizRepository();
      final LocationQuizViewModel vm = LocationQuizViewModel(
        quizRepo,
        MockAttendanceRepository(),
        MockLocationService(),
      );
      const Quiz randomizedQuiz = Quiz(
        quizId: 'quiz_rand',
        sessionId: 'sess_rand',
        classId: 'class_cs402',
        teacherId: 'teacher_1',
        title: 'Randomized Quiz',
        questionCount: 2,
        totalMarks: 3.0,
        randomizeQuestions: true,
        randomizeOptions: true,
      );
      final List<QuizQuestion> qSubset = mixedQuestions.take(2).toList();
      await vm.initialize(
        LocationQuizArgs(
          classSummary: sampleClass,
          quiz: randomizedQuiz,
          preloadedQuestions: qSubset,
          student: student,
          isPreviewMode: true,
        ),
      );

      for (final QuizQuestion displayed in vm.displayedQuestions) {
        final List<DisplayedMcqOption> opts = vm.optionsFor(displayed);
        if (displayed.questionId == 'q_1') {
          for (final DisplayedMcqOption opt in opts) {
            if (opt.originalIndex == 0 || opt.originalIndex == 1) {
              vm.selectOption(displayed, opt.originalIndex);
            }
          }
        } else if (displayed.questionId == 'q_2') {
          vm.selectOption(displayed, 0);
        }
      }

      final QuizResultArgs? previewResult = await vm.submitQuiz();
      vm.dispose();

      expect(previewResult, isNotNull);
      expect(previewResult!.submission.score, 2);
      expect(previewResult.submission.earnedMarks, closeTo(3.0, 0.001));

      final QuizSubmission legacy = QuizSubmission.fromMap(<String, dynamic>{
        'submissionId': 'sess_legacy_stu_1',
        'quizId': 'quiz_legacy',
        'sessionId': 'sess_legacy',
        'classId': 'class_cs402',
        'teacherId': 'teacher_1',
        'studentId': 'stu_1',
        'studentName': 'Legacy Student',
        'studentAcademicId': '20249999',
        'answers': <int>[1, 0, 2, 1, 0],
        'score': 4,
        'totalQuestions': 5,
        'submittedAt': '2026-01-01T10:00:00.000Z',
      });
      expect(legacy.answers, <int>[1, 0, 2, 1, 0]);
      expect(legacy.questionAnswers.length, 5);
      expect(legacy.earnedMarks, 4.0);
      expect(legacy.totalMarks, 5.0);
    });

    test('blocks live submission when student is outside allowed GPS radius', () async {
      final MockLocationService farLocation = MockLocationService(
        initialReading: LocationReading(
          coordinates: const GeoPointData(latitude: 30.0550, longitude: 31.2357),
          accuracyMeters: 6.0,
          capturedAt: DateTime.now(),
        ),
      );
      final LocationQuizViewModel vm = LocationQuizViewModel(
        MockQuizRepository(),
        MockAttendanceRepository(),
        farLocation,
      );
      final AttendanceSession session = AttendanceSession(
        sessionId: 'sess_geo',
        classId: 'class_cs402',
        teacherId: 'teacher_1',
        mode: AttendanceSessionMode.locationRestrictedQuiz,
        quizId: 'quiz_geo',
        teacherLocation: const GeoPointData(
          latitude: 30.0444,
          longitude: 31.2357,
        ),
        allowedRadius: 25,
        startTime: DateTime.now(),
        expiryTime: DateTime.now().add(const Duration(seconds: 120)),
        status: AttendanceSessionStatus.active,
      );
      await vm.initialize(
        LocationQuizArgs(
          classSummary: sampleClass,
          quiz: const Quiz(
            quizId: 'quiz_geo',
            sessionId: 'sess_geo',
            classId: 'class_cs402',
            teacherId: 'teacher_1',
            title: 'Geo Quiz',
            questionCount: 1,
          ),
          preloadedQuestions: <QuizQuestion>[mixedQuestions[1]],
          session: session,
          student: student,
        ),
      );
      expect(vm.isWithinAllowedRadius, isFalse);
      vm.selectOption(mixedQuestions[1], 0);
      expect(await vm.submitQuiz(), isNull);
      expect(vm.errorMessage, contains('Outside allowed area'));
      vm.dispose();
    });
  });

  group('LiveDashboardViewModel', () {
    const AuthUser teacher = AuthUser(
      uid: 'teacher_fac_1042',
      fullName: 'Dr. Karim El-Sayed',
      role: UserRole.teacher,
      academicId: 'FAC-1042',
      email: 'karim.elsayed@nctu.edu.eg',
    );
    const AuthUser studentTariq = AuthUser(
      uid: 'student_20231408',
      fullName: 'Tariq Mansour',
      role: UserRole.student,
      academicId: '20231408',
      email: 'tariq.mansour@nctu.edu.eg',
    );
    const AuthUser studentNourhan = AuthUser(
      uid: 'student_20231192',
      fullName: 'Nourhan Adel',
      role: UserRole.student,
      academicId: '20231192',
      email: 'nourhan.adel@nctu.edu.eg',
    );
    const ClassSummary sampleClass = ClassSummary(
      id: 'class_cs402',
      courseCode: 'CS402',
      courseName: 'Mobile Programming II',
      section: 'Section A',
      joinCode: 'CT-8492',
      enrolledCount: 4,
      hasActiveSession: true,
      teacherId: 'teacher_fac_1042',
      teacherName: 'Dr. Karim El-Sayed',
      teacherAcademicId: 'FAC-1042',
    );

    test('streams live PRESENT/REJECTED/ABSENT counts, quiz results, and enforces FR8 unlock on close', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockEnrollmentRepository enrollmentRepo = MockEnrollmentRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final MockAttendanceRepository attendanceRepo = MockAttendanceRepository();
      final MockQuizRepository quizRepo = MockQuizRepository();

      final List<QuizQuestion> questions = List<QuizQuestion>.generate(
        5,
        (int i) => QuizQuestion(
          questionId: 'q_$i',
          order: i,
          prompt: 'Q${i + 1}',
          options: const <String>['A', 'B', 'C', 'D'],
          correctOptionIndex: 1,
        ),
      );
      final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
        quiz: const Quiz(
          quizId: 'quiz_dash',
          sessionId: '',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          title: 'Dash Quiz',
          questionCount: 5,
        ),
        questions: questions,
      );

      final AttendanceSession session = await attendanceRepo.startSession(
        classId: 'class_cs402',
        teacher: teacher,
        mode: AttendanceSessionMode.locationRestrictedQuiz,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 25.0,
        duration: const Duration(seconds: 120),
        quizId: savedQuiz.quizId,
      );

      final LiveDashboardViewModel vm = LiveDashboardViewModel(
        attendanceRepo,
        enrollmentRepo,
        quizRepo,
      );
      await vm.initialize(
        LiveDashboardArgs(
          classSummary: sampleClass,
          session: session,
          teacher: teacher,
        ),
      );

      // Initially 0 check-ins, all 4 enrolled students absent
      expect(vm.isSessionActive, isTrue);
      expect(vm.canViewQuizResults, isFalse);
      expect(vm.presentCount, 0);
      expect(vm.rejectedCount, 0);
      expect(vm.absentCount, 4);

      // Student 1 inside radius + scores 4/5
      final Quiz quizWithSession = savedQuiz.copyWith(sessionId: session.sessionId);
      await quizRepo.submitQuizAnswers(
        quiz: quizWithSession,
        questions: questions,
        student: studentTariq,
        selectedAnswers: const <int>[1, 1, 1, 1, 0],
      );
      await attendanceRepo.submitAttendanceRecord(
        session: session,
        student: studentTariq,
        studentLocation: const GeoPointData(
          latitude: 30.02852,
          longitude: 31.49121,
        ),
        quizScore: 4,
        quizTotal: 5,
      );

      // Student 2 outside radius -> REJECTED
      await attendanceRepo.submitAttendanceRecord(
        session: session,
        student: studentNourhan,
        studentLocation: const GeoPointData(
          latitude: 30.0350,
          longitude: 31.4912,
        ),
      );

      await Future<void>.delayed(Duration.zero);
      expect(vm.presentCount, 1);
      expect(vm.rejectedCount, 1);
      expect(vm.absentCount, 2);
      expect(vm.canViewQuizResults, isFalse);

      // Teacher closes session -> FR8 unlocks Quiz Results & distribution
      await vm.closeSession();
      expect(vm.isSessionActive, isFalse);
      expect(vm.sessionStatusLabel, 'SESSION CLOSED');
      expect(vm.canViewQuizResults, isTrue);
      expect(vm.submissions.length, 1);
      expect(vm.averageQuizMarks, 4.0);
      expect(vm.averageQuizPercent, 80.0);
      expect(vm.scoreDistribution[1].label, '4/5');
      expect(vm.scoreDistribution[1].count, 1);
      vm.dispose();
    });

    test('surfaces clean error when session cannot be found', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final LiveDashboardViewModel vm = LiveDashboardViewModel(
        MockAttendanceRepository(),
        MockEnrollmentRepository(store, simulatedLatency: Duration.zero),
        MockQuizRepository(),
      );
      await vm.initialize(
        const LiveDashboardArgs(
          classSummary: sampleClass,
          sessionId: 'missing_session',
        ),
      );
      expect(vm.errorMessage, isNotNull);
      expect(vm.session, isNull);
      vm.dispose();
    });

    test('does not duplicate student into ABSENT when roster doc uses composite classId_uid ID', () async {
      final MockClassTrackStore store = MockClassTrackStore(seedInitialData: false);
      const AuthUser enrolledUser = AuthUser(
        uid: 'Rr3YLAiexEaZpwyfNVzc87220YC2',
        fullName: 'ammar sami',
        role: UserRole.student,
        academicId: '123456',
        email: 'ammarsami2555@gmail.com',
      );
      store.classes.add(sampleClass);
      store.rosterByClassId['class_cs402'] = <EnrolledStudent>[
        EnrolledStudent.fromMap(
          const <String, dynamic>{
            'enrollmentId': 'class_cs402_Rr3YLAiexEaZpwyfNVzc87220YC2',
            'classId': 'class_cs402',
            'studentId': 'Rr3YLAiexEaZpwyfNVzc87220YC2',
            'studentName': 'ammar sami',
            'studentAcademicId': '123456',
          },
          documentId: 'class_cs402_Rr3YLAiexEaZpwyfNVzc87220YC2',
        ),
      ];

      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final MockEnrollmentRepository enrollmentRepo = MockEnrollmentRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final AttendanceSession session = await attendanceRepo.startSession(
        classId: 'class_cs402',
        teacher: teacher,
        mode: AttendanceSessionMode.locationRestrictedQuiz,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
      );

      final LiveDashboardViewModel vm = LiveDashboardViewModel(
        attendanceRepo,
        enrollmentRepo,
        MockQuizRepository(),
      );
      await vm.initialize(
        LiveDashboardArgs(
          classSummary: sampleClass,
          session: session,
          teacher: teacher,
        ),
      );
      expect(vm.absentCount, 1);

      await attendanceRepo.submitAttendanceRecord(
        session: session,
        student: enrolledUser,
        studentLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        quizScore: 1,
        quizTotal: 1,
      );
      await Future<void>.delayed(Duration.zero);

      expect(vm.presentCount, 1);
      expect(vm.absentCount, 0);
      expect(vm.absentStudents, isEmpty);
      vm.dispose();
    });
  });

  group('StudentClassesViewModel', () {
    const AuthUser student = AuthUser(
      uid: 'student_20231408',
      fullName: 'Tariq Mansour',
      role: UserRole.student,
      academicId: '20231408',
      email: 'tariq.mansour@nctu.edu.eg',
    );
    const AuthUser teacher = AuthUser(
      uid: 'teacher_fac_1042',
      fullName: 'Dr. Karim El-Sayed',
      role: UserRole.teacher,
      academicId: 'FAC-1042',
      email: 'karim.elsayed@nctu.edu.eg',
    );

    test('loads enrolled classes, validates manual join, and reflects active session stream', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockClassRepository classRepo = MockClassRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final MockEnrollmentRepository enrollmentRepo = MockEnrollmentRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final StudentClassesViewModel vm = StudentClassesViewModel(
        classRepo,
        enrollmentRepo,
        attendanceRepo,
      );

      await vm.loadEnrolledClasses(student.uid);
      expect(vm.errorMessage, isNull);
      expect(vm.enrolledClasses.length, 1);
      expect(vm.enrolledClasses.first.summary.courseCode, 'CS402');

      // Empty code triggers validation feedback
      final EnrolledStudent? emptyResult = await vm.joinClassByCode(
        student: student,
        rawCode: '   ',
      );
      expect(emptyResult, isNull);
      expect(vm.joinErrorMessage, isNotNull);

      // Unknown code surfaces clean error
      final EnrolledStudent? unknownResult = await vm.joinClassByCode(
        student: student,
        rawCode: 'CT-0000',
      );
      expect(unknownResult, isNull);
      expect(vm.joinErrorMessage, contains('No active class'));

      // Valid code enrolls IT310 and starts an active Mode 1 session
      final EnrolledStudent? joined = await vm.joinClassByCode(
        student: student,
        rawCode: 'ct-5120',
      );
      expect(joined, isNotNull);
      expect(vm.joinErrorMessage, isNull);
      expect(vm.enrolledClasses.length, 2);

      await attendanceRepo.startSession(
        classId: 'class_it310',
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
      );
      await Future<void>.delayed(Duration.zero);

      final StudentEnrolledClassItem it310 = vm.enrolledClasses.firstWhere(
        (StudentEnrolledClassItem i) => i.summary.id == 'class_it310',
      );
      expect(it310.isSessionActive, isTrue);
      expect(it310.sessionModeAndRadiusLabel, 'Mode 1 · 50m');
      vm.dispose();
    });
  });

  group('QrScannerViewModel', () {
    const AuthUser student = AuthUser(
      uid: 'student_20231408',
      fullName: 'Tariq Mansour',
      role: UserRole.student,
      academicId: '20231408',
      email: 'tariq.mansour@nctu.edu.eg',
    );

    test('extractJoinCode parses plain and URL payloads accurately', () {
      expect(QrScannerViewModel.extractJoinCode('ct-8492'), 'CT-8492');
      expect(
        QrScannerViewModel.extractJoinCode('https://classtrack.nctu/join?code=CT-5120'),
        'CT-5120',
      );
      expect(QrScannerViewModel.extractJoinCode('   '), '');
    });

    test('handles camera permission denial, settings recovery, QR resolution, and enrollment', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockClassRepository classRepo = MockClassRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final MockEnrollmentRepository enrollmentRepo = MockEnrollmentRepository(
        store,
        simulatedLatency: Duration.zero,
      );
      final _MutablePermissionsService perms = _MutablePermissionsService()
        ..cameraStatus = DevicePermissionStatus.denied;

      final QrScannerViewModel vm = QrScannerViewModel(
        classRepo,
        enrollmentRepo,
        perms,
      );

      // Initially denied -> requestPermission grants camera -> scanning
      await vm.initialize(const QrScannerArgs(student: student));
      expect(vm.stage, QrScanStage.scanning);

      // Unknown QR transitions to error and resetScan recovers
      await vm.handleBarcodeValue('CT-9999');
      expect(vm.stage, QrScanStage.error);
      expect(vm.errorMessage, contains('CT-9999'));

      vm.resetScan();
      expect(vm.stage, QrScanStage.scanning);

      // Valid QR resolves IT310 -> confirmJoinClass enrolls student
      await vm.handleBarcodeValue('https://classtrack.nctu/join?code=CT-5120');
      expect(vm.stage, QrScanStage.detected);
      expect(vm.detectedClass?.courseCode, 'IT310');

      final EnrolledStudent? enrolled = await vm.confirmJoinClass();
      expect(enrolled, isNotNull);
      expect(
        await enrollmentRepo.fetchStudentEnrolledClassIds(student.uid),
        contains('class_it310'),
      );

      // Re-submitting the same join code surfaces StateError clarity cleanly
      vm.resetScan();
      await vm.handleBarcodeValue('CT-5120');
      final EnrolledStudent? duplicate = await vm.confirmJoinClass();
      expect(duplicate, isNull);
      expect(vm.stage, QrScanStage.error);
      expect(vm.errorMessage, contains('already enrolled'));
      vm.dispose();
    });
  });

  group('Mode1PunchInViewModel', () {
    const AuthUser teacher = AuthUser(
      uid: 'teacher_fac_1042',
      fullName: 'Dr. Karim El-Sayed',
      role: UserRole.teacher,
      academicId: 'FAC-1042',
      email: 'karim.elsayed@nctu.edu.eg',
    );
    const AuthUser student = AuthUser(
      uid: 'student_20231408',
      fullName: 'Tariq Mansour',
      role: UserRole.student,
      academicId: '20231408',
      email: 'tariq.mansour@nctu.edu.eg',
    );
    const ClassSummary sampleClass = ClassSummary(
      id: 'class_cs402',
      courseCode: 'CS402',
      courseName: 'Mobile Programming II',
      section: 'Section A',
      joinCode: 'CT-8492',
      enrolledCount: 34,
      hasActiveSession: true,
      teacherId: 'teacher_fac_1042',
      teacherName: 'Dr. Karim El-Sayed',
      teacherAcademicId: 'FAC-1042',
    );

    test('isWithinRadius enforces inclusive exact-radius boundary (distance == allowedRadius)', () {
      expect(Mode1PunchInViewModel.isWithinRadius(0, 50), isTrue);
      expect(Mode1PunchInViewModel.isWithinRadius(49.9, 50), isTrue);
      expect(Mode1PunchInViewModel.isWithinRadius(50.0, 50.0), isTrue);
      expect(Mode1PunchInViewModel.isWithinRadius(50.01, 50.0), isFalse);
      expect(Mode1PunchInViewModel.isWithinRadius(-1, 50.0), isFalse);
      expect(Mode1PunchInViewModel.isWithinRadius(double.nan, 50.0), isFalse);
      expect(Mode1PunchInViewModel.isWithinRadius(10, 0), isFalse);
    });

    test('accepts punch-in inside radius and prevents duplicate punch-in afterwards', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final MockLocationService locationService = MockLocationService();
      final AttendanceSession session = await attendanceRepo.startSession(
        classId: sampleClass.id,
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
      );

      final Mode1PunchInViewModel vm = Mode1PunchInViewModel(
        attendanceRepo,
        locationService,
      );
      await vm.initialize(
        Mode1PunchInArgs(
          classSummary: sampleClass,
          session: session,
          student: student,
        ),
      );
      expect(vm.uiState, PunchInUiState.ready);
      expect(vm.isDistanceWithinRadius, isTrue);

      final AttendanceRecord? record = await vm.punchIn();
      expect(record, isNotNull);
      expect(record!.status, AttendanceRecordStatus.present);
      expect(vm.uiState, PunchInUiState.accepted);
      expect(vm.buttonLabel, 'ACCEPTED · PRESENT');

      // Re-opening the same session enters alreadyRecorded state
      final Mode1PunchInViewModel reopenedVm = Mode1PunchInViewModel(
        attendanceRepo,
        locationService,
      );
      await reopenedVm.initialize(
        Mode1PunchInArgs(
          classSummary: sampleClass,
          session: session,
          student: student,
        ),
      );
      expect(reopenedVm.uiState, PunchInUiState.alreadyRecorded);
      expect(reopenedVm.buttonLabel, 'ALREADY RECORDED');
      vm.dispose();
      reopenedVm.dispose();
    });

    test('marks rejected when outside radius, surfaces GPS recovery, and expires cleanly', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final MockLocationService locationService = MockLocationService(
        initialReading: LocationReading(
          coordinates: const GeoPointData(
            latitude: 30.0305, // ~222m north of teacher
            longitude: 31.4912,
          ),
          accuracyMeters: 6.0,
          capturedAt: DateTime.utc(2026, 12, 16),
        ),
      );
      final AttendanceSession session = await attendanceRepo.startSession(
        classId: sampleClass.id,
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
      );

      final Mode1PunchInViewModel vm = Mode1PunchInViewModel(
        attendanceRepo,
        locationService,
      );
      await vm.initialize(
        Mode1PunchInArgs(
          classSummary: sampleClass,
          session: session,
          student: student,
        ),
      );
      expect(vm.isDistanceWithinRadius, isFalse);

      final AttendanceRecord? record = await vm.punchIn();
      expect(record?.status, AttendanceRecordStatus.rejected);
      expect(vm.uiState, PunchInUiState.rejected);
      expect(vm.buttonLabel, 'OUTSIDE ALLOWED AREA');
      expect(vm.errorMessage, contains('Outside allowed area'));

      // Duplicate rejection via failing repository maps to alreadyRecorded
      final Mode1PunchInViewModel failingVm = Mode1PunchInViewModel(
        _FailingAttendanceRepository(
          session: session,
          throwDuplicateOnSubmit: true,
        ),
        locationService,
      );
      await failingVm.initialize(
        Mode1PunchInArgs(
          classSummary: sampleClass,
          session: session,
          student: student,
        ),
      );
      await failingVm.punchIn();
      expect(failingVm.uiState, PunchInUiState.alreadyRecorded);

      // GPS disabled surfaces recovery action + opens settings
      final MockLocationService gpsOffService = MockLocationService(
        nextError: const LocationException(
          LocationErrorType.serviceDisabled,
          'GPS disabled',
        ),
      );
      final Mode1PunchInViewModel gpsVm = Mode1PunchInViewModel(
        attendanceRepo,
        gpsOffService,
      );
      await gpsVm.initialize(
        Mode1PunchInArgs(
          classSummary: sampleClass,
          session: session,
          student: student,
        ),
      );
      expect(gpsVm.recoveryActionLabel, 'Enable GPS');
      await gpsVm.openRecoverySettings();
      expect(gpsOffService.openedLocationSettings, isTrue);

      vm.dispose();
      failingVm.dispose();
      gpsVm.dispose();
    });
  });

  group('TeacherClassHistoryViewModel & ClassDetails history summary', () {
    test(
      'computes metrics, breakdowns, filtering, accordion state, and Screen 04 summary',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockClassRepository classRepo = MockClassRepository(store);
        final MockEnrollmentRepository enrollmentRepo = MockEnrollmentRepository(
          store,
        );
        final MockAttendanceRepository attendanceRepo = MockAttendanceRepository(
          store,
        );
        final MockQuizRepository quizRepo = MockQuizRepository();

        const AuthUser teacher = AuthUser(
          uid: 'teacher_fac_1042',
          fullName: 'Dr. Karim El-Sayed',
          role: UserRole.teacher,
          academicId: 'FAC-1042',
          email: 'karim.elsayed@nctu.edu.eg',
        );
        final ClassSummary cs402 = store.classes.first;

        final Quiz quiz = await quizRepo.createQuizWithQuestions(
          quiz: const Quiz(
            quizId: 'quiz_hist_1',
            sessionId: 'sess_hist_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'Lecture 7 Quick Check',
            questionCount: 5,
            totalMarks: 5.0,
          ),
          questions: const <QuizQuestion>[
            QuizQuestion(
              questionId: 'q_0',
              order: 0,
              prompt: 'Question 1',
              options: <String>['A', 'B', 'C', 'D'],
              correctOptionIndices: <int>[0],
              points: 5.0,
            ),
          ],
        );

        final DateTime now = DateTime.now();
        attendanceRepo.seedSession(
          AttendanceSession(
            sessionId: 'sess_hist_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            mode: AttendanceSessionMode.locationRestrictedQuiz,
            teacherLocation: const GeoPointData(
              latitude: 30.0,
              longitude: 31.0,
            ),
            allowedRadius: 25,
            startTime: now.subtract(const Duration(days: 2)),
            expiryTime: now.subtract(
              const Duration(days: 2) - const Duration(minutes: 2),
            ),
            status: AttendanceSessionStatus.closed,
            quizId: quiz.quizId,
          ),
        );
        attendanceRepo.seedSession(
          AttendanceSession(
            sessionId: 'sess_hist_punch',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            mode: AttendanceSessionMode.locationPunchIn,
            teacherLocation: const GeoPointData(
              latitude: 30.0,
              longitude: 31.0,
            ),
            allowedRadius: 15,
            startTime: now.subtract(const Duration(days: 5)),
            expiryTime: now.subtract(
              const Duration(days: 5) - const Duration(minutes: 2),
            ),
            status: AttendanceSessionStatus.closed,
          ),
        );

        attendanceRepo.seedRecord(
          AttendanceRecord(
            recordId: 'sess_hist_quiz_stu_1',
            sessionId: 'sess_hist_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            studentId: 'stu_1',
            studentName: 'Tariq Mansour',
            studentAcademicId: '20231408',
            timestamp: now.subtract(const Duration(days: 2)),
            studentLocation: const GeoPointData(
              latitude: 30.0,
              longitude: 31.0,
            ),
            distance: 9,
            status: AttendanceRecordStatus.present,
            quizScore: 4,
            quizTotal: 5,
          ),
        );
        quizRepo.seedSubmission(
          QuizSubmission(
            submissionId: 'sess_hist_quiz_stu_1',
            quizId: quiz.quizId,
            sessionId: 'sess_hist_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            studentId: 'stu_1',
            studentName: 'Tariq Mansour',
            studentAcademicId: '20231408',
            score: 4,
            totalQuestions: 5,
            earnedMarks: 4.0,
            totalMarks: 5.0,
            submittedAt: now.subtract(const Duration(days: 2)),
          ),
        );

        final List<EnrolledStudent> roster = <EnrolledStudent>[
          const EnrolledStudent(
            id: 'class_cs402_stu_1',
            classId: 'class_cs402',
            userId: 'stu_1',
            fullName: 'Tariq Mansour',
            studentId: '20231408',
            attendancePercent: 100,
          ),
          const EnrolledStudent(
            id: 'class_cs402_stu_2',
            classId: 'class_cs402',
            userId: 'stu_2',
            fullName: 'Omar Farouk',
            studentId: '20231820',
            attendancePercent: 50,
          ),
        ];

        final TeacherClassHistoryViewModel vm = TeacherClassHistoryViewModel(
          attendanceRepo,
          quizRepo,
          enrollmentRepo,
        );
        await vm.loadHistory(
          TeacherClassHistoryArgs(
            classSummary: cs402,
            enrolledRoster: roster,
            teacher: teacher,
          ),
        );

        expect(vm.errorMessage, isNull);
        expect(vm.totalSessionsCount, 2);
        expect(vm.quizSessionsCount, 1);
        expect(vm.punchInSessionsCount, 1);
        // Across 2 sessions x 2 roster students: 1 present / 4 total = 25%
        expect(vm.overallAttendanceLabel, '25%');
        expect(vm.overallQuizAvgLabel, '4 / 5');
        expect(vm.isSessionExpanded('sess_hist_quiz'), isTrue);
        expect(vm.isSessionExpanded('sess_hist_punch'), isFalse);

        vm.toggleSessionExpanded('sess_hist_punch');
        expect(vm.isSessionExpanded('sess_hist_punch'), isTrue);

        vm.setFilter(ClassHistoryFilter.quiz);
        expect(vm.filteredSessions.length, 1);
        expect(vm.filteredSessions.first.title, 'Lecture 7 Quick Check');

        vm.setFilter(ClassHistoryFilter.punchIn);
        expect(vm.filteredSessions.length, 1);
        expect(vm.filteredSessions.first.title, 'Location Punch-In');

        // Screen 04 optional summary check
        final ClassDetailsViewModel detailsVm = ClassDetailsViewModel(
          classRepo,
          enrollmentRepo,
          attendanceRepo,
        );
        await detailsVm.loadClassDetail('class_cs402');
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(detailsVm.pastSessionCount, 2);
        expect(detailsVm.historySummarySubtitle, contains('2 past sessions'));

        vm.dispose();
        detailsVm.dispose();
      },
    );
  });

  group('StudentClassHistoryViewModel', () {
    test(
      'computes personal attendance, quiz average, status mapping, and quiz review',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo = MockAttendanceRepository(
          store,
        );
        final MockQuizRepository quizRepo = MockQuizRepository();

        const AuthUser student = AuthUser(
          uid: 'student_20231408',
          fullName: 'Tariq Mansour',
          role: UserRole.student,
          academicId: '20231408',
          email: 'tariq.mansour@nctu.edu.eg',
        );
        final ClassSummary cs402 = store.classes.first;

        final Quiz quiz = await quizRepo.createQuizWithQuestions(
          quiz: const Quiz(
            quizId: 'quiz_s_1',
            sessionId: 'sess_s_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'Sprint Quiz 1',
            questionCount: 1,
            totalMarks: 5.0,
          ),
          questions: const <QuizQuestion>[
            QuizQuestion(
              questionId: 'q_0',
              order: 0,
              prompt: 'What is State?',
              options: <String>['Widget data', 'Nothing'],
              correctOptionIndices: <int>[0],
              points: 5.0,
            ),
          ],
        );

        final DateTime now = DateTime.now();
        attendanceRepo.seedSession(
          AttendanceSession(
            sessionId: 'sess_s_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            mode: AttendanceSessionMode.locationRestrictedQuiz,
            teacherLocation: const GeoPointData(
              latitude: 30.0,
              longitude: 31.0,
            ),
            allowedRadius: 25,
            startTime: now.subtract(const Duration(days: 1)),
            expiryTime: now.subtract(
              const Duration(days: 1) - const Duration(minutes: 2),
            ),
            status: AttendanceSessionStatus.closed,
            quizId: quiz.quizId,
          ),
        );
        attendanceRepo.seedSession(
          AttendanceSession(
            sessionId: 'sess_s_absent',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            mode: AttendanceSessionMode.locationPunchIn,
            teacherLocation: const GeoPointData(
              latitude: 30.0,
              longitude: 31.0,
            ),
            allowedRadius: 25,
            startTime: now.subtract(const Duration(days: 3)),
            expiryTime: now.subtract(
              const Duration(days: 3) - const Duration(minutes: 2),
            ),
            status: AttendanceSessionStatus.closed,
          ),
        );

        attendanceRepo.seedRecord(
          AttendanceRecord(
            recordId: 'sess_s_quiz_${student.uid}',
            sessionId: 'sess_s_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            studentId: student.uid,
            studentName: student.fullName,
            studentAcademicId: student.academicId,
            timestamp: now.subtract(const Duration(days: 1)),
            studentLocation: const GeoPointData(
              latitude: 30.0,
              longitude: 31.0,
            ),
            distance: 14,
            status: AttendanceRecordStatus.present,
            quizScore: 1,
            quizTotal: 1,
          ),
        );
        quizRepo.seedSubmission(
          QuizSubmission(
            submissionId: 'sess_s_quiz_${student.uid}',
            quizId: quiz.quizId,
            sessionId: 'sess_s_quiz',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            studentId: student.uid,
            studentName: student.fullName,
            studentAcademicId: student.academicId,
            score: 1,
            totalQuestions: 1,
            earnedMarks: 4.0,
            totalMarks: 5.0,
            submittedAt: now.subtract(const Duration(days: 1)),
          ),
        );

        final StudentClassHistoryViewModel vm = StudentClassHistoryViewModel(
          attendanceRepo,
          quizRepo,
        );
        await vm.loadHistory(
          StudentClassHistoryArgs(classSummary: cs402, student: student),
        );

        expect(vm.errorMessage, isNull);
        expect(vm.totalSessionsCount, 2);
        expect(vm.quizSessionsCount, 1);
        expect(vm.punchInSessionsCount, 1);
        expect(vm.attendanceSummaryLabel, '1 / 2 · 50%');
        expect(vm.quizAverageSummaryLabel, '4 / 5 · 80%');
        expect(vm.filteredItems.first.badgeLabel, 'PRESENT');
        expect(vm.filteredItems.last.badgeLabel, 'ABSENT');

        final reviewArgs = await vm.prepareQuizReview(vm.filteredItems.first);
        expect(reviewArgs, isNotNull);
        expect(reviewArgs!.questions.length, 1);
        expect(reviewArgs.submission.earnedMarks, 4.0);

        vm.setFilter(ClassHistoryFilter.punchIn);
        expect(vm.filteredItems.length, 1);
        expect(vm.filteredItems.first.title, 'Location Punch-In');

        vm.dispose();
      },
    );
  });

  group('ErrorEdgeCaseViewModel & LocationQuizViewModel edge cases', () {
    test('ErrorEdgeCaseViewModel dispatches all 6 OS recovery actions via DI', () async {
      final MockLocationService locationService = MockLocationService();
      final _MutablePermissionsService permsService =
          _MutablePermissionsService();
      final ErrorEdgeCaseViewModel vm = ErrorEdgeCaseViewModel(
        locationService,
        permsService,
      );

      expect(
        SystemErrorCase.fromLocationError(LocationErrorType.serviceDisabled),
        SystemErrorCase.gpsOff,
      );
      expect(
        SystemErrorCase.fromLocationError(
          LocationErrorType.permissionDeniedForever,
        ),
        SystemErrorCase.gpsPermanent,
      );

      vm.initialize(
        const ErrorEdgeCaseArgs(
          initialCase: SystemErrorCase.gpsOff,
          courseCode: 'CS402',
        ),
      );
      expect(await vm.performPrimaryAction(), isFalse);
      expect(locationService.openedLocationSettings, isTrue);

      vm.selectCase(SystemErrorCase.gpsDenied);
      expect(await vm.performPrimaryAction(), isTrue);
      expect(permsService.locationStatus, DevicePermissionStatus.granted);

      vm.selectCase(SystemErrorCase.cameraDenied);
      expect(await vm.performPrimaryAction(), isFalse);
      expect(locationService.openedAppSettings, isTrue);

      bool retried = false;
      vm.selectCase(SystemErrorCase.noInternet);
      await vm.performPrimaryAction(
        onRetry: () async {
          retried = true;
        },
      );
      expect(retried, isTrue);

      vm.selectCase(SystemErrorCase.sessionExpired);
      expect(await vm.performPrimaryAction(), isTrue);

      vm.dispose();
    });

    test(
      'LocationQuizViewModel enforces duplicate guard, watchSession close, and GPS recovery',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository(store);
        final MockQuizRepository quizRepo = MockQuizRepository();
        final MockLocationService locationService = MockLocationService();

        const AuthUser teacher = AuthUser(
          uid: 'teacher_fac_1042',
          fullName: 'Dr. Karim El-Sayed',
          role: UserRole.teacher,
          academicId: 'FAC-1042',
          email: 'karim.elsayed@nctu.edu.eg',
        );
        const AuthUser student = AuthUser(
          uid: 'student_20231408',
          fullName: 'Tariq Mansour',
          role: UserRole.student,
          academicId: '20231408',
          email: 'tariq.mansour@nctu.edu.eg',
        );
        final ClassSummary cs402 = store.classes.first;

        final Quiz quiz = await quizRepo.createQuizWithQuestions(
          quiz: const Quiz(
            quizId: 'quiz_edge_1',
            sessionId: '',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'Edge Quiz',
            questionCount: 1,
            totalMarks: 5.0,
          ),
          questions: const <QuizQuestion>[
            QuizQuestion(
              questionId: 'q_0',
              order: 0,
              prompt: 'What is Provider?',
              options: <String>['DI/State tool', 'Router'],
              correctOptionIndices: <int>[0],
              points: 5.0,
            ),
          ],
        );

        final AttendanceSession session = await attendanceRepo.startSession(
          classId: 'class_cs402',
          teacher: teacher,
          mode: AttendanceSessionMode.locationRestrictedQuiz,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 25,
          duration: const Duration(minutes: 2),
          quizId: quiz.quizId,
        );
        final Quiz boundQuiz = quiz.copyWith(sessionId: session.sessionId);

        // Live session close transitions isExpired immediately via watchSession
        final LocationQuizViewModel watchVm = LocationQuizViewModel(
          quizRepo,
          attendanceRepo,
          locationService,
        );
        await watchVm.initialize(
          LocationQuizArgs(
            classSummary: cs402,
            quiz: boundQuiz,
            preloadedQuestions: await quizRepo.fetchQuizQuestions(
              quiz.quizId,
            ),
            session: session,
            student: student,
          ),
        );
        expect(watchVm.isExpired, isFalse);
        await attendanceRepo.closeSession(
          sessionId: session.sessionId,
          classId: cs402.id,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(watchVm.isExpired, isTrue);

        // Duplicate submission detected on re-open (`FR6`)
        quizRepo.seedSubmission(
          QuizSubmission(
            submissionId: '${session.sessionId}_${student.uid}',
            quizId: boundQuiz.quizId,
            sessionId: session.sessionId,
            classId: cs402.id,
            teacherId: teacher.uid,
            studentId: student.uid,
            studentName: student.fullName,
            studentAcademicId: student.academicId,
            score: 1,
            totalQuestions: 1,
            earnedMarks: 5.0,
            totalMarks: 5.0,
            submittedAt: DateTime.now(),
          ),
        );

        final LocationQuizViewModel duplicateVm = LocationQuizViewModel(
          quizRepo,
          attendanceRepo,
          locationService,
        );
        await duplicateVm.initialize(
          LocationQuizArgs(
            classSummary: cs402,
            quiz: boundQuiz,
            preloadedQuestions: await quizRepo.fetchQuizQuestions(
              quiz.quizId,
            ),
            session: session,
            student: student,
          ),
        );
        expect(duplicateVm.isAlreadySubmitted, isTrue);
        expect(duplicateVm.buildExistingResultArgs()?.submission.earnedMarks, 5.0);

        // GPS error maps recovery action & opens location settings
        final MockLocationService gpsOff = MockLocationService(
          nextError: const LocationException(
            LocationErrorType.serviceDisabled,
            'GPS off',
          ),
        );
        final AttendanceSession session2 = await attendanceRepo.startSession(
          classId: 'class_cs402',
          teacher: teacher,
          mode: AttendanceSessionMode.locationRestrictedQuiz,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 25,
          duration: const Duration(minutes: 2),
          quizId: quiz.quizId,
        );
        final LocationQuizViewModel gpsVm = LocationQuizViewModel(
          quizRepo,
          attendanceRepo,
          gpsOff,
        );
        await gpsVm.initialize(
          LocationQuizArgs(
            classSummary: cs402,
            quiz: boundQuiz.copyWith(sessionId: session2.sessionId),
            preloadedQuestions: await quizRepo.fetchQuizQuestions(
              quiz.quizId,
            ),
            session: session2,
            student: student,
          ),
        );
        expect(gpsVm.recoveryActionLabel, 'Enable Location');
        await gpsVm.openRecoverySettings();
        expect(gpsOff.openedLocationSettings, isTrue);

        watchVm.dispose();
        duplicateVm.dispose();
        gpsVm.dispose();
      },
    );

    test(
      'SubmissionReviewViewModel grades essay answers Right or False and syncs attendance quizScore',
      () async {
        final MockQuizRepository quizRepo = MockQuizRepository();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository();
        const AuthUser teacher = AuthUser(
          uid: 'teacher_fac_1042',
          fullName: 'Dr. Karim El-Sayed',
          role: UserRole.teacher,
          academicId: 'FAC-1042',
          email: 'karim.elsayed@nctu.edu.eg',
        );
        const AuthUser student = AuthUser(
          uid: 'student_20231408',
          fullName: 'Tariq Mansour',
          role: UserRole.student,
          academicId: '20231408',
          email: 'tariq.mansour@nctu.edu.eg',
        );
        const ClassSummary cs402 = ClassSummary(
          id: 'class_cs402',
          courseCode: 'CS402',
          courseName: 'Mobile Programming II',
          section: 'Section A',
          joinCode: 'CT-8492',
          enrolledCount: 1,
          hasActiveSession: false,
          teacherId: 'teacher_fac_1042',
          teacherName: 'Dr. Karim El-Sayed',
          teacherAcademicId: 'FAC-1042',
        );

        final List<QuizQuestion> questions = const <QuizQuestion>[
          QuizQuestion(
            questionId: 'q_essay_1',
            order: 0,
            prompt: 'Explain why MVVM separates UI from repositories.',
            type: QuizQuestionType.essay,
            sampleAnswer: 'Testable state management and clear layering.',
            points: 2.0,
          ),
        ];
        final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
          quiz: const Quiz(
            quizId: 'quiz_essay',
            sessionId: '',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'Architecture Essay',
            questionCount: 1,
            totalMarks: 2.0,
          ),
          questions: questions,
        );
        final AttendanceSession session = await attendanceRepo.startSession(
          classId: 'class_cs402',
          teacher: teacher,
          mode: AttendanceSessionMode.locationRestrictedQuiz,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 50,
          duration: const Duration(minutes: 2),
          quizId: savedQuiz.quizId,
        );
        final Quiz boundQuiz = savedQuiz.copyWith(sessionId: session.sessionId);
        final QuizSubmission initial = await quizRepo.submitQuizAnswers(
          quiz: boundQuiz,
          questions: questions,
          student: student,
          questionAnswers: const <QuizQuestionAnswer>[
            QuizQuestionAnswer(
              questionId: 'q_essay_1',
              type: QuizQuestionType.essay,
              textAnswer: 'ViewModels own UI state; repositories abstract data.',
            ),
          ],
        );
        await attendanceRepo.submitAttendanceRecord(
          session: session,
          student: student,
          studentLocation: const GeoPointData(
            latitude: 30.02851,
            longitude: 31.49121,
          ),
          quizScore: initial.score,
          quizTotal: initial.totalQuestions,
        );

        expect(initial.hasPendingManualReview, isTrue);
        expect(initial.score, 0);
        expect(initial.earnedMarks, 0.0);

        final SubmissionReviewViewModel reviewVm = SubmissionReviewViewModel(
          quizRepo,
          attendanceRepo,
        );
        await reviewVm.initialize(
          SubmissionReviewArgs(
            classSummary: cs402,
            submission: initial,
            quiz: boundQuiz,
            teacher: teacher,
          ),
        );
        expect(reviewVm.questions.length, 1);

        // Mark Essay Right -> full marks, not pending, Attendance quizScore = 1
        await reviewVm.gradeQuestion(questionId: 'q_essay_1', isCorrect: true);
        expect(reviewVm.errorMessage, isNull);
        expect(reviewVm.submission?.hasPendingManualReview, isFalse);
        expect(reviewVm.submission?.score, 1);
        expect(reviewVm.submission?.earnedMarks, 2.0);
        expect(reviewVm.submission?.passed, isTrue);
        final AttendanceRecord? syncedRight =
            await attendanceRepo.getStudentSessionRecord(
              sessionId: session.sessionId,
              studentId: student.uid,
            );
        expect(syncedRight?.quizScore, 1);

        // Re-grade Essay False -> 0 marks, not pending, failed, Attendance quizScore = 0
        await reviewVm.gradeQuestion(questionId: 'q_essay_1', isCorrect: false);
        expect(reviewVm.submission?.hasPendingManualReview, isFalse);
        expect(reviewVm.submission?.score, 0);
        expect(reviewVm.submission?.earnedMarks, 0.0);
        expect(reviewVm.submission?.passed, isFalse);
        final AttendanceRecord? syncedFalse =
            await attendanceRepo.getStudentSessionRecord(
              sessionId: session.sessionId,
              studentId: student.uid,
            );
        expect(syncedFalse?.quizScore, 0);

        reviewVm.dispose();
      },
    );
  });

  group('Real-time GPS & Location Services Monitoring (Tests 1-6)', () {
    const AuthUser teacher = AuthUser(
      uid: 'teacher_fac_1042',
      fullName: 'Dr. Karim El-Sayed',
      role: UserRole.teacher,
      academicId: 'FAC-1042',
      email: 'karim.elsayed@nctu.edu.eg',
    );
    const AuthUser student = AuthUser(
      uid: 'student_20231408',
      fullName: 'Tariq Mansour',
      role: UserRole.student,
      academicId: '20231408',
      email: 'tariq.mansour@nctu.edu.eg',
    );

    test(
      'StartSessionViewModel detects live GPS off/on, blocks stale startSession, distinguishes permission errors, and checks resume',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository(store);
        final MockLocationService locationService = MockLocationService();
        final ClassSummary cs402 = store.classes.first;

        final StartSessionViewModel vm = StartSessionViewModel(
          attendanceRepo,
          locationService,
        );

        // Test 1: Starts normally with GPS enabled
        await vm.initialize(cs402);
        vm.selectMode(AttendanceSessionMode.locationPunchIn);
        expect(vm.locationReading, isNotNull);
        expect(vm.isLocationServiceDisabled, isFalse);

        // Test 2: Turning GPS off live clears cached coordinates & surfaces exact message
        locationService.emitServiceStatus(false);
        await Future<void>.delayed(Duration.zero);
        expect(vm.locationReading, isNull);
        expect(vm.gpsAccuracyStatusText, 'Location Off');
        expect(vm.locationErrorType, LocationErrorType.serviceDisabled);
        expect(
          vm.locationErrorMessage,
          LocationService.serviceDisabledMessage,
        );
        expect(vm.isLocationServiceDisabled, isTrue);

        // Test 3: Attempting action while GPS disabled is blocked (no stale cache fallback)
        final AttendanceSession? blocked = await vm.startSession(teacher);
        expect(blocked, isNull);
        expect(vm.errorMessage, LocationService.serviceDisabledMessage);

        // Test 5 variant during recovery: GPS returns while permission is denied -> distinct message
        locationService.permissionAccessError =
            LocationErrorType.permissionDenied;
        locationService.emitServiceStatus(true);
        await Future<void>.delayed(Duration.zero);
        expect(vm.locationReading, isNull);
        expect(vm.locationErrorType, LocationErrorType.permissionDenied);
        expect(vm.gpsAccuracyStatusText, 'Permission Denied');
        expect(
          vm.locationErrorMessage,
          LocationService.permissionDeniedMessage,
        );
        expect(
          vm.locationErrorMessage,
          isNot(LocationService.serviceDisabledMessage),
        );

        // Test 4 & Resume: Permission granted + foreground resume recovers automatically
        locationService.permissionAccessError = null;
        await locationService.handleAppResumed();
        await Future<void>.delayed(Duration.zero);
        expect(vm.locationReading, isNotNull);
        expect(vm.locationErrorType, isNull);
        expect(vm.isLocationServiceDisabled, isFalse);

        // Background permission revocation check on resume
        locationService.permissionAccessError =
            LocationErrorType.permissionDeniedForever;
        await locationService.handleAppResumed();
        await Future<void>.delayed(Duration.zero);
        expect(vm.locationReading, isNull);
        expect(vm.locationErrorType, LocationErrorType.permissionDeniedForever);
        expect(
          vm.locationErrorMessage,
          LocationService.permissionDeniedForeverMessage,
        );

        // Restore permission, resume, and start session successfully
        locationService.permissionAccessError = null;
        await locationService.handleAppResumed();
        await Future<void>.delayed(Duration.zero);
        final AttendanceSession? started = await vm.startSession(teacher);
        expect(started, isNotNull);

        // Background GPS off while already ready -> silent state change detected on resume
        locationService.setServiceEnabledSilent(false);
        await locationService.handleAppResumed();
        await Future<void>.delayed(Duration.zero);
        expect(vm.locationReading, isNull);
        expect(vm.locationErrorType, LocationErrorType.serviceDisabled);

        vm.dispose();
        expect(locationService.hasServiceStatusListeners, isFalse);
        expect(locationService.hasForegroundResumeListeners, isFalse);
      },
    );

    test(
      'Mode1PunchInViewModel and LocationQuizViewModel react live to GPS off/on, block actions, and release subscriptions',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository(store);
        final MockQuizRepository quizRepo = MockQuizRepository();
        final MockLocationService locationService = MockLocationService();
        final ClassSummary cs402 = store.classes.first;

        final AttendanceSession mode1Session = await attendanceRepo.startSession(
          classId: cs402.id,
          teacher: teacher,
          mode: AttendanceSessionMode.locationPunchIn,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 25,
          duration: const Duration(seconds: 120),
        );

        final Mode1PunchInViewModel punchVm = Mode1PunchInViewModel(
          attendanceRepo,
          locationService,
        );
        await punchVm.initialize(
          Mode1PunchInArgs(
            classSummary: cs402,
            session: mode1Session,
            student: student,
          ),
        );
        expect(punchVm.distanceMeters, isNotNull);
        expect(punchVm.accuracyDisplayText, '±4m');

        // Turn GPS off live -> clears cached distance & accuracy, blocks punchIn
        locationService.emitServiceStatus(false);
        await Future<void>.delayed(Duration.zero);
        expect(punchVm.distanceMeters, isNull);
        expect(punchVm.distanceDisplayText, 'Unavailable');
        expect(punchVm.accuracyDisplayText, '--');
        expect(punchVm.errorMessage, LocationService.serviceDisabledMessage);
        expect(punchVm.isLocationServiceDisabled, isTrue);
        expect(await punchVm.punchIn(), isNull);
        expect(
          await attendanceRepo.getStudentSessionRecord(
            sessionId: mode1Session.sessionId,
            studentId: student.uid,
          ),
          isNull,
        );

        // Turn GPS back on live -> recovers telemetry automatically & allows punch-in
        locationService.emitServiceStatus(true);
        await Future<void>.delayed(Duration.zero);
        expect(punchVm.distanceMeters, isNotNull);
        expect(punchVm.isLocationServiceDisabled, isFalse);
        expect(await punchVm.punchIn(), isNotNull);

        // Mode 2 Quiz reactive GPS off/on & blocking
        final Quiz quiz = await quizRepo.createQuizWithQuestions(
          quiz: const Quiz(
            quizId: 'quiz_gps_live',
            sessionId: '',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'Live GPS Quiz',
            description: 'GPS monitoring test.',
            questionCount: 1,
            totalMarks: 2,
            passingScorePercent: 50,
          ),
          questions: const <QuizQuestion>[
            QuizQuestion(
              questionId: 'q1',
              order: 0,
              type: QuizQuestionType.trueFalse,
              prompt: 'True?',
              options: <String>['True', 'False'],
              correctOptionIndices: <int>[0],
              points: 2,
            ),
          ],
        );
        final AttendanceSession mode2Session = await attendanceRepo.startSession(
          classId: cs402.id,
          teacher: teacher,
          mode: AttendanceSessionMode.locationRestrictedQuiz,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 25,
          duration: const Duration(seconds: 120),
          quizId: quiz.quizId,
        );

        final LocationQuizViewModel quizVm = LocationQuizViewModel(
          quizRepo,
          attendanceRepo,
          locationService,
        );
        await quizVm.initialize(
          LocationQuizArgs(
            classSummary: cs402,
            quiz: quiz.copyWith(sessionId: mode2Session.sessionId),
            preloadedQuestions: await quizRepo.fetchQuizQuestions(quiz.quizId),
            session: mode2Session,
            student: student,
          ),
        );
        quizVm.selectOption(quizVm.displayedQuestions.first, 0);
        expect(quizVm.distanceMeters, isNotNull);

        locationService.emitServiceStatus(false);
        await Future<void>.delayed(Duration.zero);
        expect(quizVm.distanceMeters, isNull);
        expect(
          quizVm.locationErrorMessage,
          LocationService.serviceDisabledMessage,
        );
        expect(quizVm.isLocationServiceDisabled, isTrue);
        expect(await quizVm.submitQuiz(), isNull);
        expect(
          await quizRepo.getStudentSubmission(
            sessionId: mode2Session.sessionId,
            studentId: student.uid,
          ),
          isNull,
        );

        // Recover with GPS enabled + permission still ok
        locationService.emitServiceStatus(true);
        await Future<void>.delayed(Duration.zero);
        expect(quizVm.distanceMeters, isNotNull);
        expect(quizVm.isLocationServiceDisabled, isFalse);

        // ErrorEdgeCaseViewModel switches from gpsOff -> gpsDenied if permission still denied on GPS enable
        final ErrorEdgeCaseViewModel errorVm = ErrorEdgeCaseViewModel(
          locationService,
          MockDevicePermissionsService(),
        );
        errorVm.initialize(
          const ErrorEdgeCaseArgs(
            initialCase: SystemErrorCase.gpsOff,
            courseCode: 'CS402',
          ),
        );
        locationService.permissionAccessError =
            LocationErrorType.permissionDenied;
        locationService.emitServiceStatus(true);
        await Future<void>.delayed(Duration.zero);
        expect(errorVm.selectedCase, SystemErrorCase.gpsDenied);
        expect(errorVm.resolved, isFalse);

        locationService.permissionAccessError = null;
        await locationService.handleAppResumed();
        await Future<void>.delayed(Duration.zero);
        expect(errorVm.resolved, isTrue);

        // Test 6: Clean disposal leaves zero dangling listeners on LocationService
        punchVm.dispose();
        quizVm.dispose();
        errorVm.dispose();
        expect(locationService.hasServiceStatusListeners, isFalse);
        expect(locationService.hasForegroundResumeListeners, isFalse);
      },
    );
  });

  group('AI Essay Grading & Rubric Workflows', () {
    test(
      'QuizEditorViewModel requires explicit teacher approval for AI-suggested rubrics and increments version on edit',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockQuizRepository quizRepo = MockQuizRepository();
        final QuizEditorViewModel editorVm = QuizEditorViewModel(quizRepo);
        final ClassSummary cs402 = store.classes.first;

        editorVm.initialize(
          QuizEditorArgs(
            classSummary: cs402,
            initialDraft: QuizDraft.empty(
              title: 'Databases Essay Quiz',
              initialQuestionCount: 1,
            ),
          ),
        );
        editorVm.updateQuizSettings(title: 'Databases Essay Quiz');

        // Configure Q1 as a 10-mark Essay question
        editorVm.setQuestionType(0, QuizQuestionType.essay);
        editorVm.setQuestionPoints(0, 10.0);
        editorVm.updatePrompt(
          0,
          'Explain the differences between SQL and NoSQL databases.',
        );
        editorVm.updateSampleAnswer(
          0,
          'SQL databases are relational with fixed schemas; NoSQL are schema-flexible.',
        );

        await editorVm.suggestRubricWithAi(0);
        final QuizDraftQuestion suggestedQ = editorVm.questions.first;
        expect(suggestedQ.rubricCriteria, isNotEmpty);
        // Must NEVER be auto-approved without teacher action
        expect(suggestedQ.rubricApproved, isFalse);
        expect(suggestedQ.rubricVersion, 1);

        // Saving before approval must be blocked
        final QuizEditorResult? blockedSave = await editorVm.saveQuiz();
        expect(blockedSave, isNull);
        expect(
          editorVm.errorMessage,
          contains('explicitly approve the Essay Rubric'),
        );

        // Explicit teacher approval allows saving version 1
        editorVm.approveRubric(0);
        expect(editorVm.questions.first.rubricApproved, isTrue);

        final QuizEditorResult? savedResult = await editorVm.saveQuiz();
        expect(savedResult, isNotNull);
        final Quiz savedQuiz = savedResult!.quiz;
        final List<QuizQuestion> savedQuestions = await quizRepo
            .fetchQuizQuestions(savedQuiz.quizId);
        expect(savedQuestions.single.rubricVersion, 1);
        final EssayRubric? rubricV1 = await quizRepo.getEssayRubric(
          savedQuestions.single.rubricId!,
        );
        expect(rubricV1, isNotNull);
        expect(rubricV1!.version, 1);
        expect(rubricV1.status, RubricStatus.approved);

        // Editing approved criteria resets approval and creates version 2
        editorVm.initialize(
          QuizEditorArgs(
            classSummary: cs402,
            initialDraft: QuizDraft.fromSaved(
              quiz: savedQuiz,
              questions: savedQuestions,
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        editorVm.updateRubricCriterion(
          0,
          0,
          title: 'Revised Core Concept',
        );
        expect(editorVm.questions.first.rubricApproved, isFalse);
        expect(editorVm.questions.first.rubricVersion, 2);

        editorVm.approveRubric(0);
        final QuizEditorResult? updatedResult = await editorVm.saveQuiz();
        expect(updatedResult, isNotNull);
        final List<QuizQuestion> v2Questions = await quizRepo
            .fetchQuizQuestions(updatedResult!.quiz.quizId);
        expect(v2Questions.single.rubricVersion, 2);
        final EssayRubric? rubricV2 = await quizRepo.getEssayRubric(
          v2Questions.single.rubricId!,
        );
        expect(rubricV2, isNotNull);
        expect(rubricV2!.version, 2);
        // V1 must remain intact in repository history
        final EssayRubric? preservedV1 = await quizRepo.getEssayRubric(
          rubricV1.rubricId,
        );
        expect(preservedV1?.version, 1);

        editorVm.dispose();
      },
    );

    test(
      'SubmissionReviewViewModel reviews AI proposal, applies overrides, syncs scores, and blocks overwrite after approval',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository(store);
        final MockQuizRepository quizRepo = MockQuizRepository();
        final ClassSummary cs402 = store.classes.first;
        const AuthUser teacher = AuthUser(
          uid: 'teacher_fac_1042',
          fullName: 'Dr. Karim El-Sayed',
          role: UserRole.teacher,
          academicId: 'FAC-1042',
          email: 'karim.elsayed@nctu.edu.eg',
        );
        const AuthUser student = AuthUser(
          uid: 'student_20231408',
          fullName: 'Tariq Mansour',
          role: UserRole.student,
          academicId: '20231408',
          email: 'tariq.mansour@nctu.edu.eg',
        );

        const EssayRubric rubric = EssayRubric(
          rubricId: 'q_essay_rubric_v1',
          questionId: 'q_essay',
          quizId: 'quiz_ai_1',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          version: 1,
          maximumMarks: 10,
          criteria: <RubricCriterion>[
            RubricCriterion(
              criterionId: 'c1',
              title: 'SQL Explanation',
              description: 'Relational model and schema.',
              maxMarks: 2,
              order: 0,
            ),
            RubricCriterion(
              criterionId: 'c2',
              title: 'Key Differences',
              description: 'Scalability and ACID vs BASE.',
              maxMarks: 3,
              order: 1,
            ),
            RubricCriterion(
              criterionId: 'c3',
              title: 'Practical Examples',
              description: 'Real DBMS examples.',
              maxMarks: 5,
              order: 2,
            ),
          ],
          status: RubricStatus.approved,
          approvedBy: 'teacher_fac_1042',
        );

        final List<QuizQuestion> questions = <QuizQuestion>[
          QuizQuestion(
            questionId: 'q_essay',
            order: 0,
            prompt: 'Explain SQL vs NoSQL databases.',
            type: QuizQuestionType.essay,
            points: 10,
            rubricId: rubric.rubricId,
            rubricVersion: 1,
            rubric: rubric,
          ),
        ];

        final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
          quiz: const Quiz(
            quizId: 'quiz_ai_1',
            sessionId: '',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'AI Essay Check',
            questionCount: 1,
            totalMarks: 10,
            passingScorePercent: 60,
          ),
          questions: questions,
        );
        final AttendanceSession session = await attendanceRepo.startSession(
          classId: 'class_cs402',
          teacher: teacher,
          mode: AttendanceSessionMode.locationRestrictedQuiz,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 25,
          duration: const Duration(seconds: 120),
          quizId: savedQuiz.quizId,
        );
        final Quiz boundQuiz = savedQuiz.copyWith(sessionId: session.sessionId);
        final QuizSubmission submitted = await quizRepo.submitQuizAnswers(
          quiz: boundQuiz,
          questions: questions,
          student: student,
          questionAnswers: const <QuizQuestionAnswer>[
            QuizQuestionAnswer(
              questionId: 'q_essay',
              type: QuizQuestionType.essay,
              textAnswer: 'SQL uses structured tables while NoSQL stores JSON.',
              requiresManualReview: true,
              maxMarks: 10,
            ),
          ],
        );
        await attendanceRepo.submitAttendanceRecord(
          session: session,
          student: student,
          studentLocation: const GeoPointData(
            latitude: 30.02851,
            longitude: 31.49121,
          ),
          quizScore: 0,
          quizTotal: 1,
        );

        final String jobDocId = '${submitted.submissionId}_q_essay';
        quizRepo.seedAiJob(
          AiGradingJob(
            jobId: jobDocId,
            submissionId: submitted.submissionId,
            quizId: boundQuiz.quizId,
            sessionId: session.sessionId,
            classId: cs402.id,
            teacherId: teacher.uid,
            studentId: student.uid,
            questionId: 'q_essay',
            rubricId: rubric.rubricId,
            rubricVersion: 1,
            status: AiGradingJobStatus.awaitingTeacherApproval,
          ),
        );
        quizRepo.seedAiEvaluation(
          AiEssayEvaluation(
            evaluationId: jobDocId,
            submissionId: submitted.submissionId,
            quizId: boundQuiz.quizId,
            sessionId: session.sessionId,
            classId: cs402.id,
            teacherId: teacher.uid,
            studentId: student.uid,
            questionId: 'q_essay',
            rubricId: rubric.rubricId,
            rubricVersion: 1,
            maximumMarks: 10,
            evaluations: const <AiCriterionEvaluation>[
              AiCriterionEvaluation(
                criterionId: 'c1',
                title: 'SQL Explanation',
                maxMarks: 2,
                result: AiCriterionResult.yes,
                awardMarks: 2,
                explanation: 'Correctly mentions structured tables.',
                evidence: 'SQL uses structured tables',
              ),
              AiCriterionEvaluation(
                criterionId: 'c2',
                title: 'Key Differences',
                maxMarks: 3,
                result: AiCriterionResult.partial,
                awardMarks: 1.5,
                explanation: 'Mentions structure but misses scalability.',
                missingConcepts: <String>['Horizontal scaling'],
              ),
              AiCriterionEvaluation(
                criterionId: 'c3',
                title: 'Practical Examples',
                maxMarks: 5,
                result: AiCriterionResult.no,
                awardMarks: 0,
                explanation: 'No concrete examples provided.',
                missingConcepts: <String>['PostgreSQL', 'MongoDB'],
              ),
            ],
            proposedTotalMarks: 3.5,
            generalFeedback: 'Good start; include scalability and examples.',
            provider: 'gemini',
            model: 'gemini-2.5-flash',
            promptVersion: 'v1',
            teacherApprovalStatus: AiGradingJobStatus.awaitingTeacherApproval,
          ),
        );

        // Live dashboard reflects AI job status
        final LiveDashboardViewModel dashVm = LiveDashboardViewModel(
          attendanceRepo,
          MockEnrollmentRepository(store),
          quizRepo,
        );
        await dashVm.initialize(
          LiveDashboardArgs(
            classSummary: cs402,
            session: session,
            teacher: teacher,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          dashVm.primaryAiStatusForSubmission(submitted.submissionId),
          AiGradingJobStatus.awaitingTeacherApproval,
        );
        expect(dashVm.aiReadyReviewCount, 1);

        // Student result view hides unapproved AI marks
        final QuizResultViewModel resultVm = QuizResultViewModel(quizRepo);
        resultVm.initialize(
          QuizResultArgs(
            classSummary: cs402,
            quiz: boundQuiz,
            questions: questions,
            submission: submitted,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          resultVm.summaryAiStatus,
          AiGradingJobStatus.awaitingTeacherApproval,
        );
        expect(resultVm.liveSubmission!.hasPendingManualReview, isTrue);
        expect(resultVm.liveSubmission!.earnedMarks, 0);

        // Teacher opens review, rejects/re-evaluates, then approves with override
        final SubmissionReviewViewModel reviewVm = SubmissionReviewViewModel(
          quizRepo,
          attendanceRepo,
        );
        await reviewVm.initialize(
          SubmissionReviewArgs(
            classSummary: cs402,
            submission: submitted,
            quiz: boundQuiz,
            teacher: teacher,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(reviewVm.aiEvaluationFor('q_essay')?.proposedTotalMarks, 3.5);
        expect(reviewVm.previewFinalMarksFor('q_essay'), 3.5);

        expect(await reviewVm.rejectAiEvaluation(questionId: 'q_essay'), isTrue);
        await Future<void>.delayed(Duration.zero);
        expect(
          reviewVm.aiEvaluationFor('q_essay')?.teacherApprovalStatus,
          AiGradingJobStatus.rejected,
        );

        expect(
          await reviewVm.requestAiReevaluation(questionId: 'q_essay'),
          isTrue,
        );
        expect(quizRepo.reevaluationRequestsCount, 1);

        // Simulate re-evaluated proposal arriving
        quizRepo.seedAiJob(
          AiGradingJob(
            jobId: jobDocId,
            submissionId: submitted.submissionId,
            quizId: boundQuiz.quizId,
            sessionId: session.sessionId,
            classId: cs402.id,
            teacherId: teacher.uid,
            studentId: student.uid,
            questionId: 'q_essay',
            rubricId: rubric.rubricId,
            rubricVersion: 1,
            status: AiGradingJobStatus.awaitingTeacherApproval,
          ),
        );
        quizRepo.seedAiEvaluation(
          AiEssayEvaluation(
            evaluationId: jobDocId,
            submissionId: submitted.submissionId,
            quizId: boundQuiz.quizId,
            sessionId: session.sessionId,
            classId: cs402.id,
            teacherId: teacher.uid,
            studentId: student.uid,
            questionId: 'q_essay',
            rubricId: rubric.rubricId,
            rubricVersion: 1,
            maximumMarks: 10,
            evaluations: const <AiCriterionEvaluation>[
              AiCriterionEvaluation(
                criterionId: 'c1',
                title: 'SQL Explanation',
                maxMarks: 2,
                result: AiCriterionResult.yes,
                awardMarks: 2,
                explanation: 'Correctly mentions structured tables.',
              ),
              AiCriterionEvaluation(
                criterionId: 'c2',
                title: 'Key Differences',
                maxMarks: 3,
                result: AiCriterionResult.partial,
                awardMarks: 1.5,
                explanation: 'Misses horizontal scaling.',
              ),
              AiCriterionEvaluation(
                criterionId: 'c3',
                title: 'Practical Examples',
                maxMarks: 5,
                result: AiCriterionResult.no,
                awardMarks: 0,
                explanation: 'Missing concrete examples.',
              ),
            ],
            proposedTotalMarks: 3.5,
            generalFeedback: 'Add concrete database examples.',
            provider: 'gemini',
            model: 'gemini-2.5-flash',
            promptVersion: 'v1',
            teacherApprovalStatus: AiGradingJobStatus.awaitingTeacherApproval,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        // Teacher overrides c3 -> PARTIAL (+2.5 => total 6.0 / 10)
        reviewVm.setCriterionOverride(
          questionId: 'q_essay',
          criterionId: 'c3',
          result: AiCriterionResult.partial,
        );
        reviewVm.setTeacherFeedbackNote(
          questionId: 'q_essay',
          note: 'Good intuition, mention PostgreSQL next time.',
        );
        expect(reviewVm.previewFinalMarksFor('q_essay'), 6.0);

        expect(
          await reviewVm.approveAiEvaluation(questionId: 'q_essay'),
          isTrue,
        );
        expect(reviewVm.submission!.earnedMarks, 6.0);
        expect(reviewVm.submission!.hasPendingManualReview, isFalse);
        expect(reviewVm.submission!.passed, isTrue);

        final QuizQuestionAnswer? approvedAnswer =
            reviewVm.submission!.answerForQuestion('q_essay');
        expect(approvedAnswer?.isPartiallyCorrect, isTrue);
        expect(approvedAnswer?.approvedCriteriaFeedback.length, 3);
        expect(
          approvedAnswer?.teacherFeedback,
          contains('Good intuition'),
        );

        // Cannot re-evaluate / overwrite after teacher approval
        expect(
          await reviewVm.requestAiReevaluation(questionId: 'q_essay'),
          isFalse,
        );
        expect(reviewVm.errorMessage, contains('already teacher-approved'));

        // Student result ViewModel refreshes automatically upon approval
        await Future<void>.delayed(Duration.zero);
        expect(resultVm.liveSubmission!.hasPendingManualReview, isFalse);
        expect(resultVm.liveSubmission!.earnedMarks, 6.0);

        reviewVm.dispose();
        resultVm.dispose();
        dashVm.dispose();
      },
    );
  });
}

class _FailingAttendanceRepository implements AttendanceRepository {
  final AttendanceSession session;
  final bool throwDuplicateOnSubmit;

  _FailingAttendanceRepository({
    required this.session,
    this.throwDuplicateOnSubmit = false,
  });

  @override
  Future<void> closeSession({
    required String sessionId,
    required String classId,
  }) async {}

  @override
  Future<AttendanceSession?> getSession(String sessionId) async => session;

  @override
  Future<AttendanceRecord?> getStudentSessionRecord({
    required String sessionId,
    required String studentId,
  }) async => null;

  @override
  Future<void> updateStudentQuizScore({
    required String sessionId,
    required String studentId,
    required int quizScore,
    required int quizTotal,
  }) async {}

  @override
  Future<AttendanceSession> startSession({
    required String classId,
    required AuthUser teacher,
    required AttendanceSessionMode mode,
    required GeoPointData teacherLocation,
    required double allowedRadius,
    required Duration duration,
    String? quizId,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AttendanceRecord> submitAttendanceRecord({
    required AttendanceSession session,
    required AuthUser student,
    required GeoPointData studentLocation,
    int? quizScore,
    int? quizTotal,
  }) {
    if (throwDuplicateOnSubmit) {
      throw StateError('Duplicate attendance submission');
    }
    throw Exception('network error');
  }

  @override
  Stream<AttendanceSession?> watchSession(String sessionId) =>
      Stream<AttendanceSession?>.value(session);

  @override
  Future<List<AttendanceSession>> fetchClassSessions({
    required String classId,
    required String teacherId,
  }) async => const <AttendanceSession>[];

  @override
  Stream<List<AttendanceRecord>> watchSessionAttendanceRecords({
    required String sessionId,
    required String teacherId,
  }) => const Stream<List<AttendanceRecord>>.empty();

  @override
  Future<List<AttendanceRecord>> fetchSessionAttendanceRecords({
    required String sessionId,
    required String teacherId,
  }) async => const <AttendanceRecord>[];

  @override
  Future<List<AttendanceRecord>> fetchStudentClassAttendanceRecords({
    required String classId,
    required String studentId,
  }) async => const <AttendanceRecord>[];
}

class _FailingQuizRepository implements QuizRepository {
  @override
  Future<Quiz> createQuizWithQuestions({
    required Quiz quiz,
    required List<QuizQuestion> questions,
  }) {
    throw Exception('firestore error');
  }

  @override
  Future<List<QuizQuestion>> fetchQuizQuestions(String quizId) async =>
      const <QuizQuestion>[];

  @override
  Future<Quiz?> getQuiz(String quizId) async => null;

  @override
  Future<QuizSubmission?> getStudentSubmission({
    required String sessionId,
    required String studentId,
  }) async => null;

  @override
  Future<QuizSubmission> gradeSubmissionQuestion({
    required QuizSubmission submission,
    required List<QuizQuestion> questions,
    required String questionId,
    required bool isCorrect,
  }) {
    throw Exception('firestore error');
  }

  @override
  Future<QuizSubmission> submitQuizAnswers({
    required Quiz quiz,
    required List<QuizQuestion> questions,
    required AuthUser student,
    List<int>? selectedAnswers,
    List<QuizQuestionAnswer>? questionAnswers,
  }) {
    throw UnimplementedError();
  }

  @override
  Stream<List<QuizSubmission>> watchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  }) => const Stream<List<QuizSubmission>>.empty();

  @override
  Future<List<QuizSubmission>> fetchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  }) async => const <QuizSubmission>[];

  @override
  Future<List<QuizSubmission>> fetchStudentClassSubmissions({
    required String classId,
    required String studentId,
  }) async => const <QuizSubmission>[];

  @override
  Future<EssayRubric?> getEssayRubric(String rubricId) async => null;

  @override
  Future<List<RubricCriterion>> suggestRubricCriteria({
    required String classId,
    required String teacherId,
    required String questionId,
    required String questionPrompt,
    required double maximumMarks,
    String? modelAnswer,
  }) {
    throw Exception('firestore error');
  }

  @override
  Stream<List<AiGradingJob>> watchSessionAiGradingJobs({
    required String sessionId,
    required String teacherId,
  }) => const Stream<List<AiGradingJob>>.empty();

  @override
  Stream<List<AiGradingJob>> watchSubmissionAiGradingJobs({
    required String submissionId,
    required String studentId,
  }) => const Stream<List<AiGradingJob>>.empty();

  @override
  Stream<AiEssayEvaluation?> watchEvaluationForQuestion({
    required String submissionId,
    required String questionId,
    required String userId,
    required bool isTeacher,
  }) => const Stream<AiEssayEvaluation?>.empty();

  @override
  Future<QuizSubmission> approveAiEvaluation({
    required QuizSubmission submission,
    required List<QuizQuestion> questions,
    required AiEssayEvaluation evaluation,
    required Map<String, AiCriterionResult?> criterionOverrides,
    required String approvedBy,
    String? teacherFeedbackNote,
  }) {
    throw Exception('firestore error');
  }

  @override
  Future<void> rejectAiEvaluation({
    required AiEssayEvaluation evaluation,
    String? reason,
  }) {
    throw Exception('firestore error');
  }

  @override
  Future<void> requestEssayReevaluation({
    required QuizSubmission submission,
    required QuizQuestion question,
  }) {
    throw Exception('firestore error');
  }
}
