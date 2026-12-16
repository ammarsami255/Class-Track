import 'package:classtrack/core/services/device_permissions_service.dart';
import 'package:classtrack/core/services/location_service.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/features/attendance/models/attendance_record.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/attendance/viewmodels/live_dashboard_viewmodel.dart';
import 'package:classtrack/features/attendance/viewmodels/start_session_viewmodel.dart';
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
import 'package:classtrack/features/quiz/models/quiz_draft.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/models/quiz_submission.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/quiz/repositories/quiz_repository.dart';
import 'package:classtrack/features/quiz/viewmodels/location_quiz_viewmodel.dart';
import 'package:classtrack/features/quiz/viewmodels/quiz_editor_viewmodel.dart';
import 'package:classtrack/features/student_classes/models/student_enrolled_class.dart';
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
  Future<List<EnrolledStudent>> fetchStudentEnrollments(String studentId) {
    throw Exception('load error');
  }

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

    test(
      'loads enrolled classes with active sessions first, resolves active session mode/radius, and joins new class by code',
      () async {
        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository();
        final AttendanceSession liveSession = await attendanceRepo.startSession(
          classId: 'class_cs402',
          teacher: teacher,
          mode: AttendanceSessionMode.locationRestrictedQuiz,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 25,
          duration: const Duration(seconds: 95),
          quizId: 'quiz_1',
        );
        store.classes[0] = store.classes[0].copyWith(
          hasActiveSession: true,
          activeSessionId: liveSession.sessionId,
          activeSessionExpiry: liveSession.expiryTime,
        );

        final StudentClassesViewModel viewModel = StudentClassesViewModel(
          MockEnrollmentRepository(store, simulatedLatency: Duration.zero),
          MockClassRepository(store, simulatedLatency: Duration.zero),
          attendanceRepo,
        );

        await viewModel.loadClasses(student.uid);
        expect(viewModel.isLoading, isFalse);
        expect(viewModel.errorMessage, isNull);
        expect(viewModel.classes.length, 2);
        expect(viewModel.classes.first.classSummary.courseCode, 'CS402');
        expect(viewModel.classes.first.isSessionActive, isTrue);
        expect(viewModel.classes.first.sessionModeAndRadiusLabel, 'Mode 2 · 25m');
        expect(viewModel.classes.last.classSummary.courseCode, 'IT310');
        expect(viewModel.classes.last.isSessionActive, isFalse);
        expect(viewModel.classes.last.enrollment.attendanceLabel, '92% attendance');

        // Rejects invalid & duplicate join codes calmly
        final StudentEnrolledClass? invalid = await viewModel.joinClassByCode(
          student: student,
          joinCode: 'CT-0000',
        );
        expect(invalid, isNull);
        expect(viewModel.joinErrorMessage, contains('No active class'));

        final StudentEnrolledClass? duplicate = await viewModel.joinClassByCode(
          student: student,
          joinCode: 'CT-8492',
        );
        expect(duplicate, isNull);
        expect(viewModel.joinErrorMessage, contains('already enrolled'));

        // Joins SE204 by code (case-insensitive) and updates enrolled list
        final StudentEnrolledClass? joined = await viewModel.joinClassByCode(
          student: student,
          joinCode: ' ct-3914 ',
        );
        expect(joined, isNotNull);
        expect(joined!.classSummary.courseCode, 'SE204');
        expect(viewModel.classes.length, 3);
        expect(
          viewModel.classes.any(
            (StudentEnrolledClass item) => item.classSummary.courseCode == 'SE204',
          ),
          isTrue,
        );
        viewModel.dispose();
      },
    );

    test('ticks active session countdown and transitions back to idle on expiry', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository();
      final AttendanceSession shortSession = await attendanceRepo.startSession(
        classId: 'class_cs402',
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(milliseconds: 2200),
      );
      store.classes[0] = store.classes[0].copyWith(
        hasActiveSession: true,
        activeSessionId: shortSession.sessionId,
        activeSessionExpiry: shortSession.expiryTime,
      );

      final StudentClassesViewModel viewModel = StudentClassesViewModel(
        MockEnrollmentRepository(store, simulatedLatency: Duration.zero),
        MockClassRepository(store, simulatedLatency: Duration.zero),
        attendanceRepo,
      );

      await viewModel.loadClasses(student.uid);
      expect(viewModel.classes.first.isSessionActive, isTrue);
      expect(viewModel.classes.first.sessionModeAndRadiusLabel, 'Mode 1 · 50m');
      final String? initialCountdown =
          viewModel.classes.first.formattedRemainingTime;
      expect(initialCountdown, anyOf('00:03', '00:02'));

      await Future<void>.delayed(const Duration(milliseconds: 1150));
      expect(
        viewModel.classes.first.formattedRemainingTime,
        isNot(equals(initialCountdown)),
      );

      await Future<void>.delayed(const Duration(milliseconds: 1400));
      expect(viewModel.classes.first.isSessionActive, isFalse);
      expect(viewModel.classes.first.formattedRemainingTime, isNull);
      viewModel.dispose();
    });

    test('surfaces calm error when student enrollment fetch fails', () async {
      final MockClassTrackStore store = MockClassTrackStore();
      final StudentClassesViewModel viewModel = StudentClassesViewModel(
        _FailingEnrollmentRepository(),
        MockClassRepository(store, simulatedLatency: Duration.zero),
        MockAttendanceRepository(),
      );

      await viewModel.loadClasses(student.uid);
      expect(viewModel.errorMessage, isNotNull);
      expect(viewModel.classes, isEmpty);
      viewModel.dispose();
    });
  });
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
}
