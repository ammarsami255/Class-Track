import 'package:classtrack/app/app.dart';
import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/app/router/app_router.dart';
import 'package:classtrack/core/services/location_service.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_draft.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/quiz/viewmodels/location_quiz_viewmodel.dart';
import 'package:classtrack/features/quiz/views/location_quiz_screen.dart';
import 'package:classtrack/features/quiz/views/quiz_editor_screen.dart';
import 'package:classtrack/features/teacher_classes/models/class_summary.dart';
import 'package:classtrack/features/teacher_classes/views/teacher_classes_home_screen.dart';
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

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Screens 05 & 06 responsive layout without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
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

        // Authenticate as Teacher -> Teacher Classes -> Class Details
        await tester.tap(find.text('Teacher'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'karim.elsayed@nctu.edu.eg',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
        await tester.tap(find.text('Sign In to ClassTrack'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('CS402 · Mobile Programming II'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Launch Session'));
        await tester.pumpAndSettle();

        // Screen 05 — Start Attendance Session
        expect(find.text('Start Attendance Session'), findsOneWidget);
        expect(find.text('Mode 1 · Location Punch-In'), findsOneWidget);
        expect(find.text('Mode 2 · Location Quiz'), findsOneWidget);
        expect(find.text('Edit Quiz'), findsOneWidget);
        expect(find.text('±4m · Ready'), findsOneWidget);
        expect(find.text('120 seconds (02:00)'), findsOneWidget);

        // Toggle Mode 1 hides Edit Quiz, Mode 2 restores it
        await tester.tap(find.text('Mode 1 · Location Punch-In'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Quiz'), findsNothing);
        await tester.tap(find.text('Mode 2 · Location Quiz'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Quiz'), findsOneWidget);

        // Navigate to Screen 06 — Dynamic Quiz Editor
        await tester.tap(find.text('Edit Quiz'));
        await tester.pumpAndSettle();
        expect(find.text('Quiz Editor'), findsOneWidget);
        expect(find.text('0/3 complete'), findsOneWidget);
        expect(find.text('Q1'), findsOneWidget);
        expect(find.text('Q3'), findsOneWidget);
        expect(find.text('Add'), findsOneWidget);

        // Open Quiz Settings modal cleanly at mobile width
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Quiz Settings'), findsOneWidget);
        await tester.ensureVisible(find.text('Apply Settings'));
        await tester.tap(find.text('Apply Settings'));
        await tester.pumpAndSettle();

        // Simulate mobile soft keyboard open while editing Option D
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(() => tester.view.resetViewInsets());
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save Quiz'));
        await tester.pumpAndSettle();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'End-to-end Screen 04 -> Screen 05 -> Dynamic Screen 06 (multi-type + preview + save) -> launch Mode 2 session',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository();
      final MockQuizRepository quizRepo = MockQuizRepository();
      final MockLocationService locationService = MockLocationService();

      await tester.pumpWidget(
        ClassTrackApp(
          providers: AppProviders.createForTesting(
            store: MockClassTrackStore(),
            locationService: locationService,
            attendanceRepository: attendanceRepo,
            quizRepository: quizRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Teacher'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'karim.elsayed@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
      await tester.tap(find.text('Sign In to ClassTrack'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('CS402 · Mobile Programming II'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Launch Session'));
      await tester.pumpAndSettle();

      // Trying to start Mode 2 before creating quiz shows validation error
      await tester.tap(find.text('Start Session'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Create and save a quiz before starting a Mode 2 session.',
        ),
        findsOneWidget,
      );

      // Select 50m radius and open Quiz Editor
      await tester.tap(find.text('50m'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Quiz'));
      await tester.pumpAndSettle();

      // Incomplete save blocked with Q1 prompt message
      await tester.tap(find.text('Save Quiz'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter the question prompt for Q1.'),
        findsOneWidget,
      );

      // Q1: MCQ with 5 options via Add Option + Option B marked correct
      await tester.ensureVisible(find.text('Add Option'));
      await tester.tap(find.text('Add Option'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextFormField).at(1));
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Which pattern separates UI from data?',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'Global state');
      await tester.enterText(find.byType(TextFormField).at(3), 'MVVM');
      await tester.enterText(find.byType(TextFormField).at(4), 'God widget');
      await tester.ensureVisible(find.byType(TextFormField).at(5));
      await tester.enterText(find.byType(TextFormField).at(5), 'Raw SQL');
      await tester.ensureVisible(find.byType(TextFormField).at(6));
      await tester.enterText(find.byType(TextFormField).at(6), 'None');
      await tester.ensureVisible(find.text('B'));
      await tester.tap(find.text('B'));
      await tester.pumpAndSettle();

      // Q2: Switch to True / False and pick False
      await tester.ensureVisible(find.text('Q2'));
      await tester.tap(find.text('Q2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('True / False'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Widgets should query Firestore directly.',
      );
      await tester.ensureVisible(find.text('False'));
      await tester.tap(find.text('False'));
      await tester.pumpAndSettle();

      // Q3: Switch to Short Answer and enter expected keyword
      await tester.ensureVisible(find.text('Q3'));
      await tester.tap(find.text('Q3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Short Answer'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Method to trigger ChangeNotifier rebuild?',
      );
      await tester.ensureVisible(find.byType(TextFormField).at(2));
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'notifyListeners',
      );
      await tester.pumpAndSettle();

      // Add Q4 dynamically as Essay
      await tester.ensureVisible(find.text('Add'));
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Q4'), findsOneWidget);
      await tester.tap(find.text('Essay'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Describe Repository abstraction benefits.',
      );
      await tester.pumpAndSettle();

      expect(find.text('4/4 complete'), findsOneWidget);

      // Test live Student Preview flow (Screen 06 -> Screen 11 -> Screen 12 -> back to Screen 06)
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Preview Mode · Scoring active'), findsOneWidget);
      expect(find.text('4 Questions'), findsOneWidget);

      // Answer preview Q1 (MCQ), Q2 (T/F), Q3 (Short Answer), Q4 (Essay)
      final Finder quizScroll = find.byType(Scrollable).first;
      await tester.tap(find.text('MVVM'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('False'),
        200,
        scrollable: quizScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('False'));
      await tester.pumpAndSettle();

      final Finder shortAnswerField = find.byWidgetPredicate(
        (Widget w) =>
            w is TextField &&
            w.decoration?.hintText == 'Enter your short answer',
      );
      await tester.scrollUntilVisible(
        shortAnswerField,
        200,
        scrollable: quizScroll,
      );
      await tester.pumpAndSettle();
      await tester.enterText(shortAnswerField, 'notifyListeners');
      await tester.pumpAndSettle();

      final Finder essayField = find.byWidgetPredicate(
        (Widget w) =>
            w is TextField &&
            w.decoration?.hintText == 'Write your detailed essay response...',
      );
      await tester.scrollUntilVisible(
        essayField,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(essayField, 'Decouples data access.');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Submit Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Quiz Result'), findsOneWidget);
      expect(find.text('Question Breakdown'), findsOneWidget);
      expect(find.text('Back to Quiz Editor'), findsOneWidget);

      await tester.tap(find.text('Back to Quiz Editor'));
      await tester.pumpAndSettle();
      expect(find.text('Quiz Editor'), findsOneWidget);

      // Save quiz and return to Screen 05
      await tester.tap(find.text('Save Quiz'));
      await tester.pumpAndSettle();

      expect(find.text('Start Attendance Session'), findsOneWidget);
      expect(find.text('4 questions · 4 pts ready'), findsOneWidget);

      // Re-opening Edit Quiz preserves previously entered Q1 content
      await tester.tap(find.text('Edit Quiz'));
      await tester.pumpAndSettle();
      expect(
        find.text('Which pattern separates UI from data?'),
        findsOneWidget,
      );
      expect(find.text('4/4 complete'), findsOneWidget);
      await tester.tap(find.text('Session Setup'));
      await tester.pumpAndSettle();

      // Launch Mode 2 session -> opens Screen 07 Live Attendance Dashboard
      await tester.tap(find.text('Start Session'));
      await tester.pumpAndSettle();

      expect(find.text('SESSION ACTIVE'), findsOneWidget);
      expect(find.text('MODE 2 · 50m radius'), findsOneWidget);
      expect(find.text('Attendance'), findsOneWidget);
      expect(find.text('Quiz Results'), findsOneWidget);

      // FR8: Quiz Results locked while session is active; closing unlocks them
      await tester.tap(find.text('Quiz Results'));
      await tester.pumpAndSettle();
      expect(find.text('RESULTS LOCKED UNTIL CLOSE'), findsOneWidget);

      await tester.tap(find.text('End Session & View Results'));
      await tester.pumpAndSettle();
      expect(find.text('SESSION CLOSED'), findsOneWidget);
      expect(find.text('Class Average'), findsOneWidget);
      expect(find.text('Score Distribution'), findsOneWidget);

      await tester.tap(find.text('CS402'));
      await tester.pumpAndSettle();
      expect(find.text('Join Code'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Screens 11 & 12 render all 6 dynamic question types without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const ClassSummary classSummary = ClassSummary(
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
        const AuthUser student = AuthUser(
          uid: 'student_1',
          fullName: 'Nourhan Tarek',
          role: UserRole.student,
          academicId: '20240119',
          email: 'nourhan.tarek@nctu.edu.eg',
        );
        const Quiz quiz = Quiz(
          quizId: 'quiz_all_6',
          sessionId: 'sess_1',
          classId: 'class_cs402',
          teacherId: 'teacher_1',
          title: 'Dynamic All-Types Quiz',
          description: 'Verifies all six adaptive formats.',
          questionCount: 6,
          totalMarks: 8.0,
        );
        const List<QuizQuestion> questions = <QuizQuestion>[
          QuizQuestion(
            questionId: 'q_1',
            order: 0,
            title: 'Multi Select',
            prompt: 'Pick 2 Flutter widgets',
            type: QuizQuestionType.mcq,
            options: <String>['Column', 'Row', 'Div'],
            allowMultipleAnswers: true,
            correctOptionIndices: <int>[0, 1],
            points: 2.0,
            explanation: 'Column and Row are core Flex widgets.',
          ),
          QuizQuestion(
            questionId: 'q_2',
            order: 1,
            prompt: 'Dart supports sound null safety.',
            type: QuizQuestionType.trueFalse,
            options: <String>['True', 'False'],
            correctOptionIndices: <int>[0],
          ),
          QuizQuestion(
            questionId: 'q_3',
            order: 2,
            prompt: 'Keyword for compile-time constants?',
            type: QuizQuestionType.shortAnswer,
            acceptedAnswers: <String>['const'],
          ),
          QuizQuestion(
            questionId: 'q_4',
            order: 3,
            prompt: 'Flutter uses ___ to notify ViewModel listeners.',
            type: QuizQuestionType.fillInTheBlank,
            acceptedAnswers: <String>['notifyListeners'],
          ),
          QuizQuestion(
            questionId: 'q_5',
            order: 4,
            prompt: 'Explain state preservation cleanly.',
            type: QuizQuestionType.essay,
            sampleAnswer: 'Use IndexedStack or ViewModel state.',
            points: 2.0,
          ),
          QuizQuestion(
            questionId: 'q_6',
            order: 5,
            prompt: 'Match pattern components',
            type: QuizQuestionType.matching,
            matchingPairs: <QuizMatchingPair>[
              QuizMatchingPair(leftItem: 'View', rightItem: 'Widget'),
              QuizMatchingPair(leftItem: 'Repo', rightItem: 'Data'),
            ],
          ),
        ];

        await tester.pumpWidget(
          MultiProvider(
            providers: AppProviders.createForTesting(),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: const LocationQuizScreen(
                args: LocationQuizArgs(
                  classSummary: classSummary,
                  quiz: quiz,
                  preloadedQuestions: questions,
                  student: student,
                  isPreviewMode: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dynamic All-Types Quiz', skipOffstage: false), findsNothing);
        expect(find.text('CS402 · Dynamic All-Types Quiz'), findsOneWidget);
        expect(find.text('Select all correct options'), findsOneWidget);

        // Simulate keyboard open on smaller screen
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        addTearDown(() => tester.view.resetViewInsets());
        await tester.pumpAndSettle();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        // Scroll through all 6 question cards cleanly
        await tester.scrollUntilVisible(
          find.text('Match pattern components'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Match pattern components'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Screen 05 surfaces GPS error state and recovery button when LocationService fails',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final MockLocationService locationService = MockLocationService(
        nextError: const LocationException(
          LocationErrorType.serviceDisabled,
          'Location services are turned off. Enable GPS to capture your position.',
        ),
      );

      await tester.pumpWidget(
        ClassTrackApp(
          providers: AppProviders.createForTesting(
            locationService: locationService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Teacher'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'karim.elsayed@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
      await tester.tap(find.text('Sign In to ClassTrack'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('CS402 · Mobile Programming II'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Launch Session'));
      await tester.pumpAndSettle();

      expect(find.text('Location Off'), findsOneWidget);
      expect(find.text('Enable GPS'), findsOneWidget);
      expect(
        find.text(
          'Location services are turned off. Enable GPS to capture your position.',
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Enable GPS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enable GPS'));
      await tester.pumpAndSettle();
      expect(locationService.openedLocationSettings, isTrue);

      // Simulate GPS recovered on retry
      locationService.nextError = null;
      await tester.ensureVisible(find.text('Mode 1 · Location Punch-In'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mode 1 · Location Punch-In'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Session'));
      await tester.pumpAndSettle();

      expect(find.text('SESSION ACTIVE'), findsOneWidget);
      expect(find.text('MODE 1 · 25m radius'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TeacherClassesHomeScreen ticks active session countdown every second and clears on expiry',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      const AuthUser teacher = AuthUser(
        uid: 'teacher_live',
        fullName: 'Ammar Sami',
        role: UserRole.teacher,
        academicId: '123456',
        email: 'ammar@nctu.edu.eg',
      );
      store.classes
        ..clear()
        ..add(
          ClassSummary(
            id: 'class_it123',
            courseCode: 'IT-123',
            courseName: 'Osama',
            section: '3',
            joinCode: 'CT-8179',
            enrolledCount: 0,
            hasActiveSession: true,
            activeSessionId: 'sess_it123',
            activeSessionExpiry: DateTime.now().add(
              const Duration(milliseconds: 2200),
            ),
            teacherId: teacher.uid,
            teacherName: teacher.fullName,
            teacherAcademicId: teacher.academicId,
          ),
        );

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(store: store),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: TeacherClassesHomeScreen(
              teacher: teacher,
              onClassSelected: (_) {},
              onProfileTabSelected: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final Finder activeFinder = find.textContaining('SESSION ACTIVE · 00:');
      expect(activeFinder, findsOneWidget);
      final String firstRendered = (tester.widget<Text>(activeFinder)).data!;

      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1150)));
      await tester.pump(const Duration(seconds: 1));
      final String secondRendered = (tester.widget<Text>(activeFinder)).data!;
      expect(secondRendered, isNot(equals(firstRendered)));

      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1400)));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('No active session'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Screen 05 reacts in real time when GPS is turned off, blocks starting, and recovers automatically when turned on',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockLocationService locationService = MockLocationService();
      final ClassSummary cs402 = store.classes.first;

      await tester.pumpWidget(
        ClassTrackApp(
          providers: AppProviders.createForTesting(
            store: store,
            locationService: locationService,
          ),
          onGenerateRoute: AppRouter.onGenerateRoute,
          initialRoute: AppRoutes.authentication,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Teacher'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'karim.elsayed@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
      await tester.tap(find.text('Sign In to ClassTrack'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(cs402.displayTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Launch Session'));
      await tester.pumpAndSettle();

      expect(find.text('±4m · Ready'), findsOneWidget);
      expect(locationService.hasServiceStatusListeners, isTrue);

      // Simulate OS Quick Settings toggling GPS OFF while Screen 05 is visible
      locationService.emitServiceStatus(false);
      await tester.pumpAndSettle();

      expect(find.text('Location Off'), findsOneWidget);
      expect(
        find.text(LocationService.serviceDisabledMessage),
        findsOneWidget,
      );

      // Test 3: Attempting to start session while GPS is disabled is blocked
      await tester.tap(find.text('Start Session'));
      await tester.pumpAndSettle();
      expect(find.text('SESSION ACTIVE'), findsNothing);
      expect(
        find.text(LocationService.serviceDisabledMessage),
        findsOneWidget,
      );

      // App resumes after GPS re-enabled in OS Settings without tapping retry
      locationService.setServiceEnabledSilent(true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('±4m · Ready'), findsOneWidget);
      expect(
        find.text(LocationService.serviceDisabledMessage),
        findsNothing,
      );

      // Navigating back cancels Screen 05 subscriptions cleanly
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(locationService.hasServiceStatusListeners, isFalse);
      expect(locationService.hasForegroundResumeListeners, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  for (final Size viewport in const <Size>[Size(360, 800), Size(390, 844)]) {
    testWidgets(
      'Screen 06 builds, suggests AI criteria, requires explicit approval, and saves rubric at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final MockClassTrackStore store = MockClassTrackStore();
        final MockQuizRepository quizRepo = MockQuizRepository();
        final ClassSummary cs402 = store.classes.first;

        await tester.pumpWidget(
          MultiProvider(
            providers: AppProviders.createForTesting(
              store: store,
              quizRepository: quizRepo,
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: QuizEditorScreen(
                args: QuizEditorArgs(
                  classSummary: cs402,
                  initialDraft: QuizDraft.empty(
                    title: 'AI Essay Rubric Quiz',
                    initialQuestionCount: 1,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter title & Q1 as Essay
        await tester.enterText(
          find.byType(TextFormField).first,
          'AI Essay Rubric Quiz',
        );
        await tester.ensureVisible(find.text('Essay'));
        await tester.tap(find.text('Essay'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextFormField).at(1),
          'Explain why ChangeNotifier works with Provider in ClassTrack.',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Suggest Criteria with AI'));
        await tester.tap(find.text('Suggest Criteria with AI'));
        await tester.pumpAndSettle();

        expect(find.text('DRAFT · V1'), findsOneWidget);
        expect(find.text('Approve Rubric (v1)'), findsOneWidget);

        // Explicitly approve before saving
        await tester.ensureVisible(find.text('Approve Rubric (v1)'));
        await tester.tap(find.text('Approve Rubric (v1)'));
        await tester.pumpAndSettle();

        expect(find.text('APPROVED · V1'), findsOneWidget);
        expect(find.text('Approve Rubric (v1)'), findsNothing);

        await tester.ensureVisible(find.text('Save Quiz'));
        await tester.tap(find.text('Save Quiz'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  }
}
