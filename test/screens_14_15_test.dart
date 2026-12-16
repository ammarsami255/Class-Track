import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/app/router/app_router.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/attendance/models/attendance_record.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/attendance/views/live_attendance_dashboard_screen.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/class_details/models/enrolled_student.dart';
import 'package:classtrack/features/class_details/views/class_details_screen.dart';
import 'package:classtrack/features/class_history/models/class_history_models.dart';
import 'package:classtrack/features/class_history/views/student_class_history_screen.dart';
import 'package:classtrack/features/class_history/views/teacher_class_history_screen.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/models/quiz_submission.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/quiz/views/quiz_result_screen.dart';
import 'package:classtrack/features/student_classes/views/student_classes_home_screen.dart';
import 'package:classtrack/features/teacher_classes/models/class_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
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

  const List<Size> mobileViewports = <Size>[
    Size(360, 800),
    Size(375, 812),
    Size(390, 844),
    Size(430, 932),
  ];

  Future<_SeededHistoryFixture> buildSeededFixture({
    bool includeActiveSessionForStudentHome = false,
  }) async {
    final MockClassTrackStore store = MockClassTrackStore();
    store.currentUser = teacher;
    store.rosterByClassId['class_cs402'] = <EnrolledStudent>[
      const EnrolledStudent(
        id: 'class_cs402_student_20231408',
        classId: 'class_cs402',
        userId: 'student_20231408',
        fullName: 'Tariq Mansour',
        studentId: '20231408',
        attendancePercent: 75,
      ),
      const EnrolledStudent(
        id: 'class_cs402_student_20231192',
        classId: 'class_cs402',
        userId: 'student_20231192',
        fullName: 'Nourhan Adel',
        studentId: '20231192',
        attendancePercent: 100,
      ),
    ];

    final MockAttendanceRepository attendanceRepo = MockAttendanceRepository(
      store,
    );
    final MockQuizRepository quizRepo = MockQuizRepository();

    final Quiz quiz = await quizRepo.createQuizWithQuestions(
      quiz: const Quiz(
        quizId: 'quiz_14_15',
        sessionId: 'sess_past_quiz',
        classId: 'class_cs402',
        teacherId: 'teacher_fac_1042',
        title: 'Lecture 7 Quick Check',
        questionCount: 1,
        totalMarks: 5.0,
      ),
      questions: const <QuizQuestion>[
        QuizQuestion(
          questionId: 'q_0',
          order: 0,
          prompt: 'Which widget rebuilds on ChangeNotifier updates?',
          options: <String>['Consumer / context.watch', 'StatelessWidget'],
          correctOptionIndices: <int>[0],
          points: 5.0,
        ),
      ],
    );

    final DateTime now = DateTime.now();
    attendanceRepo.seedSession(
      AttendanceSession(
        sessionId: 'sess_past_quiz',
        classId: 'class_cs402',
        teacherId: 'teacher_fac_1042',
        mode: AttendanceSessionMode.locationRestrictedQuiz,
        teacherLocation: const GeoPointData(latitude: 30.0, longitude: 31.0),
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
        sessionId: 'sess_past_punch',
        classId: 'class_cs402',
        teacherId: 'teacher_fac_1042',
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(latitude: 30.0, longitude: 31.0),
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
        recordId: 'sess_past_quiz_student_20231408',
        sessionId: 'sess_past_quiz',
        classId: 'class_cs402',
        teacherId: 'teacher_fac_1042',
        studentId: 'student_20231408',
        studentName: 'Tariq Mansour',
        studentAcademicId: '20231408',
        timestamp: now.subtract(const Duration(days: 2)),
        studentLocation: const GeoPointData(latitude: 30.0, longitude: 31.0),
        distance: 18,
        status: AttendanceRecordStatus.present,
        quizScore: 1,
        quizTotal: 1,
      ),
    );
    attendanceRepo.seedRecord(
      AttendanceRecord(
        recordId: 'sess_past_quiz_student_20231192',
        sessionId: 'sess_past_quiz',
        classId: 'class_cs402',
        teacherId: 'teacher_fac_1042',
        studentId: 'student_20231192',
        studentName: 'Nourhan Adel',
        studentAcademicId: '20231192',
        timestamp: now.subtract(const Duration(days: 2)),
        studentLocation: const GeoPointData(latitude: 30.0, longitude: 31.0),
        distance: 9,
        status: AttendanceRecordStatus.present,
        quizScore: 1,
        quizTotal: 1,
      ),
    );
    quizRepo.seedSubmission(
      QuizSubmission(
        submissionId: 'sess_past_quiz_student_20231408',
        quizId: quiz.quizId,
        sessionId: 'sess_past_quiz',
        classId: 'class_cs402',
        teacherId: 'teacher_fac_1042',
        studentId: 'student_20231408',
        studentName: 'Tariq Mansour',
        studentAcademicId: '20231408',
        answers: const <int>[0],
        questionAnswers: const <QuizQuestionAnswer>[
          QuizQuestionAnswer(
            questionId: 'q_0',
            type: QuizQuestionType.mcq,
            selectedOptionIndices: <int>[0],
            isCorrect: true,
            earnedMarks: 4.0,
            maxMarks: 5.0,
          ),
        ],
        score: 1,
        totalQuestions: 1,
        earnedMarks: 4.0,
        totalMarks: 5.0,
        submittedAt: now.subtract(const Duration(days: 2)),
      ),
    );

    if (includeActiveSessionForStudentHome) {
      await attendanceRepo.startSession(
        classId: 'class_cs402',
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(latitude: 30.0, longitude: 31.0),
        allowedRadius: 25,
        duration: const Duration(minutes: 2),
      );
    }

    return _SeededHistoryFixture(
      store: store,
      attendanceRepo: attendanceRepo,
      quizRepo: quizRepo,
    );
  }

  Widget wrapWithApp({
    required _SeededHistoryFixture fixture,
    required Widget home,
    AttendanceRepository? overrideAttendanceRepo,
  }) {
    return MultiProvider(
      providers: AppProviders.createForTesting(
        store: fixture.store,
        attendanceRepository: overrideAttendanceRepo ?? fixture.attendanceRepo,
        quizRepository: fixture.quizRepo,
      ),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: home,
      ),
    );
  }

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Screen 04 -> Screen 14 -> Screen 07 flow & Back navigation at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final _SeededHistoryFixture fixture = await buildSeededFixture();
        await tester.pumpWidget(
          wrapWithApp(
            fixture: fixture,
            home: const ClassDetailsScreen(classId: 'class_cs402'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Session & Quiz History'), findsOneWidget);
        expect(find.textContaining('2 past sessions'), findsOneWidget);

        await tester.tap(find.text('Session & Quiz History'));
        await tester.pumpAndSettle();

        expect(find.byType(TeacherClassHistoryScreen), findsOneWidget);
        expect(find.text('Session History'), findsOneWidget);
        expect(find.text('Dr. Karim El-Sayed · FAC-1042'), findsOneWidget);
        expect(find.text('All (2)'), findsOneWidget);
        expect(find.text('Quizzes (1)'), findsOneWidget);
        expect(find.text('Punch-In (1)'), findsOneWidget);
        expect(find.text('Lecture 7 Quick Check'), findsOneWidget);
        expect(find.text('View full session breakdown'), findsOneWidget);

        // Filter to Punch-In and back to All
        await tester.tap(find.text('Punch-In (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Location Punch-In'), findsOneWidget);
        expect(find.text('Lecture 7 Quick Check'), findsNothing);

        await tester.tap(find.text('All (2)'));
        await tester.pumpAndSettle();

        // Navigate into Screen 07 from expanded session
        await tester.tap(find.text('View full session breakdown'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(LiveAttendanceDashboardScreen), findsOneWidget);

        // Back twice -> Screen 14 -> Screen 04
        Navigator.of(
          tester.element(find.byType(LiveAttendanceDashboardScreen)),
        ).pop();
        await tester.pumpAndSettle();
        expect(find.byType(TeacherClassHistoryScreen), findsOneWidget);

        await tester.tap(find.text('CS402').first);
        await tester.pumpAndSettle();
        expect(find.byType(ClassDetailsScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Screen 08 -> Screen 15 -> Screen 12 flow (active + idle cards) at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final _SeededHistoryFixture fixture = await buildSeededFixture(
          includeActiveSessionForStudentHome: true,
        );
        fixture.store.currentUser = student;

        const ClassSummary cs305 = ClassSummary(
          id: 'class_cs305',
          courseCode: 'CS305',
          courseName: 'Software Engineering',
          section: 'Section A',
          joinCode: 'CT-3914',
          enrolledCount: 24,
          hasActiveSession: false,
          teacherId: 'teacher_fac_1042',
          teacherName: 'Dr. Karim El-Sayed',
          teacherAcademicId: 'FAC-1042',
        );
        fixture.store.classes.add(cs305);
        fixture.store.rosterByClassId['class_cs305'] = <EnrolledStudent>[
          const EnrolledStudent(
            id: 'class_cs305_student_20231408',
            classId: 'class_cs305',
            userId: 'student_20231408',
            fullName: 'Tariq Mansour',
            studentId: '20231408',
            attendancePercent: 92,
          ),
        ];

        await tester.pumpWidget(
          wrapWithApp(
            fixture: fixture,
            home: StudentClassesHomeScreen(
              student: student,
              onProfileTabSelected: () {},
              showBottomNavigation: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Active card buttons match updated 08_student_classes_home.html
        expect(find.text('Open Session'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
        expect(find.text('92% attendance · History'), findsOneWidget);

        // Tap active card History -> Screen 15
        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        expect(find.byType(StudentClassHistoryScreen), findsOneWidget);
        expect(find.text('Class History'), findsOneWidget);
        expect(find.text('Tariq Mansour · 20231408'), findsOneWidget);
        expect(find.text('1 / 2 · 50%'), findsOneWidget);
        expect(find.text('4 / 5 · 80%'), findsOneWidget);
        expect(find.text('Lecture 7 Quick Check'), findsOneWidget);
        expect(find.text('PRESENT'), findsOneWidget);
        expect(find.text('Review Answers'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('ABSENT'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('ABSENT'), findsOneWidget);

        // Scroll back to Review Answers before tapping it
        await tester.scrollUntilVisible(
          find.text('Review Answers'),
          -150,
          scrollable: find.byType(Scrollable).first,
        );

        // Navigate into Screen 12 QuizResultScreen
        await tester.tap(find.text('Review Answers'));
        await tester.pumpAndSettle();
        expect(find.byType(QuizResultScreen), findsOneWidget);

        // Back -> Screen 15 -> Screen 08
        Navigator.of(tester.element(find.byType(QuizResultScreen))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(StudentClassHistoryScreen), findsOneWidget);

        await tester.tap(find.text('Classes').first);
        await tester.pumpAndSettle();
        expect(find.byType(StudentClassesHomeScreen), findsOneWidget);

        // Tap idle card -> Screen 15 empty state for CS305
        await tester.tap(find.text('CS305 · Software Engineering'));
        await tester.pumpAndSettle();
        expect(find.byType(StudentClassHistoryScreen), findsOneWidget);
        expect(find.text('No session history yet'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Screen 14 & 15 display error recovery cleanly when fetch fails', (
    WidgetTester tester,
  ) async {
    final _SeededHistoryFixture fixture = await buildSeededFixture();
    final _ThrowingHistoryAttendanceRepository throwingRepo =
        _ThrowingHistoryAttendanceRepository();

    await tester.pumpWidget(
      wrapWithApp(
        fixture: fixture,
        overrideAttendanceRepo: throwingRepo,
        home: TeacherClassHistoryScreen(
          args: TeacherClassHistoryArgs(
            classSummary: fixture.store.classes.first,
            teacher: teacher,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('History unavailable'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);

    await tester.pumpWidget(
      wrapWithApp(
        fixture: fixture,
        overrideAttendanceRepo: throwingRepo,
        home: StudentClassHistoryScreen(
          args: StudentClassHistoryArgs(
            classSummary: fixture.store.classes.first,
            student: student,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('History unavailable'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
  });
}

class _SeededHistoryFixture {
  final MockClassTrackStore store;
  final MockAttendanceRepository attendanceRepo;
  final MockQuizRepository quizRepo;

  const _SeededHistoryFixture({
    required this.store,
    required this.attendanceRepo,
    required this.quizRepo,
  });
}

class _ThrowingHistoryAttendanceRepository extends MockAttendanceRepository {
  @override
  Future<List<AttendanceSession>> fetchClassSessions({
    required String classId,
    required String teacherId,
  }) async {
    throw Exception('simulated history error');
  }
}
