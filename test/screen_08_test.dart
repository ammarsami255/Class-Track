import 'package:classtrack/app/app.dart';
import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Screen 08 responsive layout and Join Class sheet with keyboard at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ClassTrackApp(providers: AppProviders.createForTesting()),
        );
        await tester.pumpAndSettle();

        // Sign in as Student (Tariq Mansour) -> lands on Student Classes Home
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'tariq.mansour@nctu.edu.eg',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
        await tester.tap(find.text('Sign In to ClassTrack'));
        await tester.pumpAndSettle();

        expect(find.text('Enrolled Classes'), findsOneWidget);
        expect(find.text('Tariq Mansour · Student · 20231408'), findsOneWidget);
        expect(find.text('CS402 · Mobile Programming II'), findsOneWidget);
        expect(find.text('SESSION ACTIVE · 01:18'), findsOneWidget);
        expect(find.text('Open Attendance Session'), findsOneWidget);
        expect(find.text('IT310 · Embedded Systems'), findsOneWidget);
        expect(find.text('92% attendance'), findsOneWidget);

        // Open Join Class bottom sheet and verify options
        await tester.tap(find.text('Join Class'));
        await tester.pumpAndSettle();
        expect(find.text('Scan Class QR Code'), findsOneWidget);
        expect(find.text('Enter Join Code Manually'), findsOneWidget);

        // Switch to manual entry and check open keyboard safety
        await tester.tap(find.text('Enter Join Code Manually'));
        await tester.pumpAndSettle();
        expect(find.text('Class Join Code'), findsOneWidget);

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(() => tester.view.resetViewInsets());
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Join Class').last);
        await tester.pumpAndSettle();

        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        // Back button returns to join options, then close sheet cleanly
        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Scan Class QR Code'), findsOneWidget);
        await tester.tap(find.byTooltip('Close bottom sheet'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Screen 08 joins new class manually, switches tabs preserving state, and launches live Mode 2 Quiz -> Result -> Return',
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
      final MockQuizRepository quizRepo = MockQuizRepository();

      final List<QuizQuestion> questions = <QuizQuestion>[
        const QuizQuestion(
          questionId: 'q_0',
          order: 0,
          prompt: 'Which widget preserves tab children state?',
          options: <String>['IndexedStack', 'Column', 'Divider', 'Padding'],
          correctOptionIndex: 0,
        ),
      ];
      final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
        quiz: const Quiz(
          quizId: 'quiz_cs402_live',
          sessionId: '',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          title: 'CS402 Live Check',
          questionCount: 1,
        ),
        questions: questions,
      );
      final AttendanceSession liveSession = await attendanceRepo.startSession(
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
      store.classes[0] = store.classes[0].copyWith(
        hasActiveSession: true,
        activeSessionId: liveSession.sessionId,
        activeSessionExpiry: liveSession.expiryTime,
      );

      await tester.pumpWidget(
        ClassTrackApp(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            quizRepository: quizRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'tariq.mansour@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
      await tester.tap(find.text('Sign In to ClassTrack'));
      await tester.pumpAndSettle();

      expect(find.text('Mode 2 · 25m'), findsOneWidget);

      // Join SE204 via manual Join Code inside bottom sheet (first test invalid code)
      await tester.tap(find.text('Join Class'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enter Join Code Manually'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).last, 'CT-0000');
      await tester.tap(find.text('Join Class').last);
      await tester.pumpAndSettle();
      expect(
        find.text('No active class found for join code CT-0000.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField).last, 'ct-3914');
      await tester.tap(find.text('Join Class').last);
      await tester.pumpAndSettle();

      expect(find.text('SE204 · Software Engineering'), findsOneWidget);
      expect(find.text('100% attendance'), findsOneWidget);

      // Switch to Profile tab and back to Classes tab inside StudentWorkspaceShell
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('NCTU Academic ID'), findsOneWidget);
      await tester.tap(find.text('Classes'));
      await tester.pumpAndSettle();
      expect(find.text('SE204 · Software Engineering'), findsOneWidget);

      // Launch Mode 2 active attendance session -> Screen 11 -> Screen 12 -> Return
      await tester.tap(find.text('Open Attendance Session'));
      await tester.pumpAndSettle();
      expect(find.text('CS402 · CS402 Live Check'), findsOneWidget);
      await tester.tap(find.text('IndexedStack'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Quiz & Attendance'));
      await tester.pumpAndSettle();
      expect(find.text('Quiz Result'), findsOneWidget);
      expect(find.text('PRESENT · VERIFIED'), findsOneWidget);

      await tester.tap(find.text('Return to Classes'));
      await tester.pumpAndSettle();
      expect(find.text('Enrolled Classes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
