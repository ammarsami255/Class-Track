import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/app/router/app_router.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/attendance/viewmodels/live_dashboard_viewmodel.dart';
import 'package:classtrack/features/attendance/views/live_attendance_dashboard_screen.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/class_details/views/class_details_screen.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/models/quiz_submission.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/teacher_classes/models/class_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  const List<Size> mobileViewports = <Size>[
    Size(360, 800),
    Size(375, 812),
    Size(390, 844),
    Size(430, 932),
  ];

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
  const AuthUser studentOmar = AuthUser(
    uid: 'student_20231820',
    fullName: 'Omar Farouk',
    role: UserRole.student,
    academicId: '20231820',
    email: 'omar.farouk@nctu.edu.eg',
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

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Screen 07 responsive layout without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository();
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
            quizId: 'quiz_resp',
            sessionId: '',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'CS402 Check',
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
          allowedRadius: 25,
          duration: const Duration(seconds: 120),
          quizId: savedQuiz.quizId,
        );
        await quizRepo.submitQuizAnswers(
          quiz: savedQuiz.copyWith(sessionId: session.sessionId),
          questions: questions,
          student: studentTariq,
          selectedAnswers: const <int>[1, 1, 1, 1, 0],
        );
        await attendanceRepo.submitAttendanceRecord(
          session: session,
          student: studentTariq,
          studentLocation: const GeoPointData(
            latitude: 30.02851,
            longitude: 31.49121,
          ),
          quizScore: 4,
          quizTotal: 5,
        );
        await attendanceRepo.submitAttendanceRecord(
          session: session,
          student: studentOmar,
          studentLocation: const GeoPointData(
            latitude: 30.0350,
            longitude: 31.4912,
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: AppProviders.createForTesting(
              store: store,
              attendanceRepository: attendanceRepo,
              quizRepository: quizRepo,
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: LiveAttendanceDashboardScreen(
                args: LiveDashboardArgs(
                  classSummary: sampleClass,
                  session: session,
                  teacher: teacher,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('SESSION ACTIVE'), findsOneWidget);
        expect(find.text('PRESENT'), findsNWidgets(2));
        expect(find.text('REJECTED'), findsNWidgets(2));
        expect(find.text('ABSENT'), findsNWidgets(4));
        expect(find.text('Tariq Mansour'), findsOneWidget);
        expect(find.text('Omar Farouk'), findsOneWidget);
        expect(find.text('Outside 25m'), findsOneWidget);

        // Close session and inspect Quiz Results tab cleanly at every viewport
        await tester.tap(find.text('Quiz Results'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('RESULTS LOCKED UNTIL CLOSE'), findsOneWidget);

        await tester.tap(find.text('End Session & View Results'));
        await tester.pumpAndSettle();
        expect(find.text('SESSION CLOSED'), findsOneWidget);
        expect(find.text('Class Average'), findsOneWidget);
        expect(find.text('4 / 5 · 80%'), findsOneWidget);
        expect(find.text('Score Distribution'), findsOneWidget);
        expect(find.text('5/5'), findsOneWidget);
        expect(find.text('4/5'), findsOneWidget);
        expect(find.text('Tariq Mansour · 20231408'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Screen 07 updates live Attendance list automatically when new student submits, and ClassDetails opens Live Dashboard',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository();
      final AttendanceSession session = await attendanceRepo.startSession(
        classId: 'class_cs402',
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
      );
      store.classes[0] = store.classes[0].copyWith(
        hasActiveSession: true,
        activeSessionId: session.sessionId,
        activeSessionExpiry: session.expiryTime,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: const ClassDetailsScreen(classId: 'class_cs402'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Class Details reveals direct shortcut to Live Attendance Dashboard
      expect(find.text('Open Live Attendance Dashboard'), findsOneWidget);
      await tester.tap(find.text('Open Live Attendance Dashboard'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('SESSION ACTIVE'), findsOneWidget);
      expect(find.text('MODE 1 · 50m radius'), findsOneWidget);
      // 4 enrolled, 0 checked in initially -> 4 ABSENT rows + 1 ABSENT summary pill
      expect(find.text('ABSENT'), findsNWidgets(5));

      // Live student check-in arrives over stream -> UI updates automatically
      await attendanceRepo.submitAttendanceRecord(
        session: session,
        student: studentTariq,
        studentLocation: const GeoPointData(
          latitude: 30.02851,
          longitude: 31.49121,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('PRESENT'), findsNWidgets(2));
      expect(find.text('ABSENT'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Teacher taps View Answers on Screen 07 to review essay answer and mark Right or False',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository();
      final MockQuizRepository quizRepo = MockQuizRepository();

      const List<QuizQuestion> questions = <QuizQuestion>[
        QuizQuestion(
          questionId: 'q_essay_1',
          order: 0,
          prompt: 'Describe Clean Architecture layers in Flutter.',
          type: QuizQuestionType.essay,
          sampleAnswer: 'Presentation, Domain, and Data layers.',
          points: 1.0,
        ),
      ];
      final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
        quiz: const Quiz(
          quizId: 'quiz_essay_ui',
          sessionId: '',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          title: 'Essay Review Quiz',
          questionCount: 1,
          totalMarks: 1.0,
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
        duration: const Duration(seconds: 120),
        quizId: savedQuiz.quizId,
      );
      final Quiz boundQuiz = savedQuiz.copyWith(sessionId: session.sessionId);
      await quizRepo.submitQuizAnswers(
        quiz: boundQuiz,
        questions: questions,
        student: studentTariq,
        questionAnswers: const <QuizQuestionAnswer>[
          QuizQuestionAnswer(
            questionId: 'q_essay_1',
            type: QuizQuestionType.essay,
            textAnswer:
                'Views display state while repositories isolate Firestore.',
          ),
        ],
      );
      await attendanceRepo.submitAttendanceRecord(
        session: session,
        student: studentTariq,
        studentLocation: const GeoPointData(
          latitude: 30.02851,
          longitude: 31.49121,
        ),
        quizScore: 0,
        quizTotal: 1,
      );
      await attendanceRepo.closeSession(
        sessionId: session.sessionId,
        classId: 'class_cs402',
      );
      final AttendanceSession? closedSession = await attendanceRepo.getSession(
        session.sessionId,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            quizRepository: quizRepo,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: LiveAttendanceDashboardScreen(
              args: LiveDashboardArgs(
                classSummary: sampleClass,
                session: closedSession,
                teacher: teacher,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Quiz Results'));
      await tester.pumpAndSettle();

      expect(find.text('0 / 1 (Pending)'), findsOneWidget);
      expect(find.text('View Answers'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Answers'));
      await tester.pumpAndSettle();

      expect(
        find.text('Views display state while repositories isolate Firestore.'),
        findsOneWidget,
      );
      expect(find.text('PENDING REVIEW'), findsOneWidget);
      expect(find.text('Right (+1)'), findsOneWidget);
      expect(find.text('False (0)'), findsOneWidget);

      await tester.ensureVisible(find.text('False (0)'));
      await tester.tap(find.text('False (0)'));
      await tester.pumpAndSettle();
      expect(find.text('BELOW PASS'), findsOneWidget);
      expect(find.text('0 / 1 pts'), findsNWidgets(2));

      await tester.tap(find.text('Right (+1)'));
      await tester.pumpAndSettle();
      expect(find.text('PASSED'), findsOneWidget);
      expect(find.text('1 / 1 pts'), findsNWidgets(2));
      expect(find.text('100%'), findsOneWidget);

      await tester.tap(find.text('Back to Quiz Results'));
      await tester.pumpAndSettle();

      expect(find.text('1 / 1 · 100%'), findsOneWidget);
      expect(find.text('0 / 1 (Pending)'), findsNothing);
      expect(find.text('1 / 1'), findsOneWidget);

      await tester.tap(find.text('Attendance'));
      await tester.pumpAndSettle();
      expect(find.text('Quiz: 1/1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
