import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/app/router/app_router.dart';
import 'package:classtrack/core/services/device_permissions_service.dart';
import 'package:classtrack/core/services/location_service.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/attendance/models/attendance_record.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/error_edge_cases/models/system_error_case.dart';
import 'package:classtrack/features/error_edge_cases/viewmodels/error_edge_case_viewmodel.dart';
import 'package:classtrack/features/error_edge_cases/views/error_edge_case_screen.dart';
import 'package:classtrack/features/error_edge_cases/views/error_edge_case_view.dart';
import 'package:classtrack/features/quiz/models/ai_essay_evaluation.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/models/quiz_submission.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/quiz/viewmodels/location_quiz_viewmodel.dart';
import 'package:classtrack/features/quiz/views/location_quiz_screen.dart';
import 'package:classtrack/features/quiz/views/quiz_result_screen.dart';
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

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Screens 11 -> 12 live Mode 2 flow & Screen 13 all 6 states render without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final MockClassTrackStore store = MockClassTrackStore();
        final MockAttendanceRepository attendanceRepo =
            MockAttendanceRepository(store);
        final MockQuizRepository quizRepo = MockQuizRepository();
        final MockLocationService locationService = MockLocationService(
          initialReading: LocationReading(
            coordinates: const GeoPointData(
              latitude: 30.0286,
              longitude: 31.4912,
            ),
            accuracyMeters: 5,
            capturedAt: DateTime.now(),
          ),
        );
        final ClassSummary cs402 = store.classes.first;

        final Quiz quiz = await quizRepo.createQuizWithQuestions(
          quiz: const Quiz(
            quizId: 'quiz_live_s11',
            sessionId: '',
            classId: 'class_cs402',
            teacherId: 'teacher_fac_1042',
            title: 'Location Quiz',
            questionCount: 2,
            totalMarks: 5.0,
          ),
          questions: const <QuizQuestion>[
            QuizQuestion(
              questionId: 'q_0',
              order: 0,
              prompt:
                  'Which Android component persists UI state across configuration changes?',
              type: QuizQuestionType.mcq,
              options: <String>['BroadcastReceiver', 'ViewModel'],
              correctOptionIndices: <int>[1],
              points: 3.0,
              explanation: 'ViewModel survives configuration changes.',
            ),
            QuizQuestion(
              questionId: 'q_1',
              order: 1,
              prompt: 'Precise GPS permission is required.',
              type: QuizQuestionType.trueFalse,
              options: <String>['True', 'False'],
              correctOptionIndices: <int>[0],
              points: 2.0,
            ),
          ],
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
          duration: const Duration(minutes: 2),
          quizId: quiz.quizId,
        );
        final Quiz boundQuiz = quiz.copyWith(sessionId: liveSession.sessionId);

        await tester.pumpWidget(
          MultiProvider(
            providers: AppProviders.createForTesting(
              store: store,
              attendanceRepository: attendanceRepo,
              quizRepository: quizRepo,
              locationService: locationService,
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: LocationQuizScreen(
                args: LocationQuizArgs(
                  classSummary: cs402,
                  quiz: boundQuiz,
                  preloadedQuestions: await quizRepo.fetchQuizQuestions(
                    quiz.quizId,
                  ),
                  session: liveSession,
                  student: student,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('CS402 · Location Quiz'), findsOneWidget);
        expect(find.text('Tariq Mansour · 20231408'), findsOneWidget);
        expect(find.textContaining('Inside area'), findsOneWidget);
        expect(find.text('0 of 2 answered'), findsOneWidget);

        await tester.tap(find.text('ViewModel'));
        await tester.pumpAndSettle();
        expect(find.text('1 of 2 answered'), findsOneWidget);

        await tester.drag(
          find.byType(ListView),
          const Offset(0, -320),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('True'));
        await tester.pumpAndSettle();
        expect(find.text('2 of 2 answered'), findsOneWidget);

        await tester.tap(find.text('Submit Quiz & Attendance'));
        await tester.pumpAndSettle();

        // Screen 12 (Quiz Result)
        expect(find.byType(QuizResultScreen), findsOneWidget);
        expect(find.text('Quiz Result'), findsOneWidget);
        expect(find.text('PRESENT · VERIFIED'), findsOneWidget);
        expect(find.text('5 / 5 pts'), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);
        expect(find.text('Question Breakdown'), findsOneWidget);
        expect(find.text('Return to Classes'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Standalone Screen 13 (all 6 edge case tabs)
        await tester.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: AppProviders.createForTesting(
              store: store,
              locationService: locationService,
              permissionsService: MockDevicePermissionsService(),
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: const ErrorEdgeCaseScreen(
                args: ErrorEdgeCaseArgs(
                  initialCase: SystemErrorCase.gpsOff,
                  courseCode: 'CS402',
                  showStateSelector: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Location Services Disabled'), findsOneWidget);
        expect(find.text('Enable Location'), findsOneWidget);

        await tester.tap(find.text('GPS Denied'));
        await tester.pumpAndSettle();
        expect(find.text('Location Permission Denied'), findsOneWidget);

        await tester.tap(find.text('GPS Permanent'));
        await tester.pumpAndSettle();
        expect(find.text('Location Permission Required'), findsOneWidget);
        expect(find.text('Open App Settings'), findsOneWidget);

        await tester.tap(find.text('Camera Denied'));
        await tester.pumpAndSettle();
        expect(find.text('Camera Permission Denied'), findsOneWidget);

        await tester.tap(find.text('No Internet'));
        await tester.pumpAndSettle();
        expect(find.text('No Internet Connection'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.text('Expired'));
        await tester.pumpAndSettle();
        expect(find.text('Session Expired'), findsOneWidget);
        expect(
          find.textContaining('The 120-second attendance window for CS402'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Screen 11 handles duplicate attempt, mid-quiz expiration -> Screen 13, GPS recovery, and Screen 12 empty breakdown fallback',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo = MockAttendanceRepository(
        store,
      );
      final MockQuizRepository quizRepo = MockQuizRepository();
      final MockLocationService gpsOffService = MockLocationService(
        nextError: const LocationException(
          LocationErrorType.serviceDisabled,
          'GPS turned off.',
        ),
      );
      final ClassSummary cs402 = store.classes.first;

      final Quiz quiz = await quizRepo.createQuizWithQuestions(
        quiz: const Quiz(
          quizId: 'quiz_err_11',
          sessionId: '',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          title: 'Mid-Quiz Test',
          questionCount: 1,
          totalMarks: 5.0,
        ),
        questions: const <QuizQuestion>[
          QuizQuestion(
            questionId: 'q_0',
            order: 0,
            prompt: 'Sample question?',
            options: <String>['Yes', 'No'],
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

      // 1) GPS disabled during active quiz shows Enable Location recovery action, then session close triggers Screen 13 Session Expired
      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            quizRepository: quizRepo,
            locationService: gpsOffService,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: LocationQuizScreen(
              args: LocationQuizArgs(
                classSummary: cs402,
                quiz: boundQuiz,
                preloadedQuestions: await quizRepo.fetchQuizQuestions(
                  quiz.quizId,
                ),
                session: session,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Enable Location'), findsOneWidget);
      await tester.tap(find.text('Enable Location'));
      await tester.pumpAndSettle();
      expect(gpsOffService.openedLocationSettings, isTrue);

      await attendanceRepo.closeSession(
        sessionId: session.sessionId,
        classId: cs402.id,
      );
      await tester.pumpAndSettle();

      expect(find.byType(ErrorEdgeCaseView), findsOneWidget);
      expect(find.text('Session Expired'), findsOneWidget);

      // 2) Re-opening an already submitted session displays ALREADY RECORDED -> Screen 12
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
      attendanceRepo.seedRecord(
        AttendanceRecord(
          recordId: '${session.sessionId}_${student.uid}',
          sessionId: session.sessionId,
          classId: cs402.id,
          teacherId: teacher.uid,
          studentId: student.uid,
          studentName: student.fullName,
          studentAcademicId: student.academicId,
          timestamp: DateTime.now(),
          studentLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          distance: 5,
          status: AttendanceRecordStatus.present,
          quizScore: 1,
          quizTotal: 1,
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          key: UniqueKey(),
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            quizRepository: quizRepo,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: LocationQuizScreen(
              key: UniqueKey(),
              args: LocationQuizArgs(
                classSummary: cs402,
                quiz: boundQuiz,
                preloadedQuestions: const <QuizQuestion>[],
                session: session,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ALREADY RECORDED'), findsOneWidget);
      expect(find.text('View Quiz Result'), findsOneWidget);
      await tester.tap(find.text('View Quiz Result'));
      await tester.pumpAndSettle();

      expect(find.byType(QuizResultScreen), findsOneWidget);
      expect(
        find.text(
          'Detailed question breakdown is unavailable for this submission.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Screen 11 reacts to live GPS off/on while taking Mode 2 quiz and releases listeners cleanly',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final MockQuizRepository quizRepo = MockQuizRepository();
      final MockLocationService locationService = MockLocationService();
      final ClassSummary cs402 = store.classes.first;

      final Quiz quiz = await quizRepo.createQuizWithQuestions(
        quiz: const Quiz(
          quizId: 'quiz_gps_screen11',
          sessionId: '',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          title: 'GPS Guarded Quiz',
          description: 'Must remain inside GPS radius.',
          questionCount: 1,
          totalMarks: 2,
          passingScorePercent: 50,
        ),
        questions: const <QuizQuestion>[
          QuizQuestion(
            questionId: 'q1',
            order: 0,
            type: QuizQuestionType.trueFalse,
            prompt: 'Location services must be enabled during Mode 2 quiz.',
            options: <String>['True', 'False'],
            correctOptionIndices: <int>[0],
            points: 2,
          ),
        ],
      );

      final AttendanceSession session = await attendanceRepo.startSession(
        classId: cs402.id,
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

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            quizRepository: quizRepo,
            locationService: locationService,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: LocationQuizScreen(
              args: LocationQuizArgs(
                classSummary: cs402,
                quiz: boundQuiz,
                preloadedQuestions: await quizRepo.fetchQuizQuestions(quiz.quizId),
                session: session,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Answer the question while GPS is on
      await tester.tap(find.text('True'));
      await tester.pump();
      expect(find.text('0m / 25m · Inside area'), findsOneWidget);

      final ElevatedButton submitBtnReady = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Submit Quiz & Attendance'),
      );
      expect(submitBtnReady.onPressed, isNotNull);

      // GPS toggled off mid-quiz -> immediate warning banner & blocked submission
      locationService.emitServiceStatus(false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text(LocationService.serviceDisabledMessage),
        findsWidgets,
      );
      final ElevatedButton submitBtnBlocked = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Submit Quiz & Attendance'),
      );
      expect(submitBtnBlocked.onPressed, isNull);

      // GPS toggled back on -> automatic recovery
      locationService.emitServiceStatus(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('0m / 25m · Inside area'), findsOneWidget);
      final ElevatedButton submitBtnRestored = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Submit Quiz & Attendance'),
      );
      expect(submitBtnRestored.onPressed, isNotNull);

      // Unmount releases listeners cleanly
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(locationService.hasServiceStatusListeners, isFalse);
      expect(locationService.hasForegroundResumeListeners, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  for (final Size viewport in const <Size>[Size(360, 800), Size(390, 844)]) {
    testWidgets(
      'Screen 12 hides unapproved AI marks while pending and shows approved rubric breakdown after approval at ${viewport.width.toInt()}x${viewport.height.toInt()}',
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
        const AuthUser student = AuthUser(
          uid: 'student_20231408',
          fullName: 'Tariq Mansour',
          role: UserRole.student,
          academicId: '20231408',
          email: 'tariq.mansour@nctu.edu.eg',
        );

        const Quiz quiz = Quiz(
          quizId: 'quiz_student_ai_12',
          sessionId: 'sess_ai_12',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          title: 'Essay Result Verification',
          questionCount: 1,
          totalMarks: 10,
          passingScorePercent: 60,
        );
        const List<QuizQuestion> questions = <QuizQuestion>[
          QuizQuestion(
            questionId: 'q_essay_12',
            order: 0,
            prompt: 'Compare ACID and BASE transactions.',
            type: QuizQuestionType.essay,
            points: 10,
            sampleAnswer: 'ACID prioritizes strong consistency.',
          ),
        ];

        final QuizSubmission pendingSubmission = QuizSubmission(
          submissionId: 'sub_pending_12',
          quizId: quiz.quizId,
          sessionId: quiz.sessionId,
          classId: cs402.id,
          teacherId: teacher.uid,
          studentId: student.uid,
          studentName: student.fullName,
          studentAcademicId: student.academicId,
          answers: const <int>[-1],
          questionAnswers: const <QuizQuestionAnswer>[
            QuizQuestionAnswer(
              questionId: 'q_essay_12',
              type: QuizQuestionType.essay,
              textAnswer: 'ACID ensures atomicity and isolation.',
              requiresManualReview: true,
              maxMarks: 10,
            ),
          ],
          score: 0,
          totalQuestions: 1,
          earnedMarks: 0,
          totalMarks: 10,
          autoGradedMaxMarks: 0,
          hasPendingManualReview: true,
          passingScorePercent: 60,
          passed: false,
          submittedAt: DateTime(2026, 12, 18, 12, 0),
        );

        quizRepo.seedAiJob(
          AiGradingJob(
            jobId: '${pendingSubmission.submissionId}_q_essay_12',
            submissionId: pendingSubmission.submissionId,
            quizId: quiz.quizId,
            sessionId: quiz.sessionId,
            classId: cs402.id,
            teacherId: teacher.uid,
            studentId: student.uid,
            questionId: 'q_essay_12',
            rubricId: 'rubric_1',
            status: AiGradingJobStatus.awaitingTeacherApproval,
          ),
        );
        // Unapproved AI evaluation MUST NOT leak to the student UI
        quizRepo.seedAiEvaluation(
          AiEssayEvaluation(
            evaluationId: '${pendingSubmission.submissionId}_q_essay_12',
            submissionId: pendingSubmission.submissionId,
            quizId: quiz.quizId,
            sessionId: quiz.sessionId,
            classId: cs402.id,
            teacherId: teacher.uid,
            studentId: student.uid,
            questionId: 'q_essay_12',
            rubricId: 'rubric_1',
            rubricVersion: 1,
            maximumMarks: 10,
            evaluations: const <AiCriterionEvaluation>[
              AiCriterionEvaluation(
                criterionId: 'c1',
                title: 'ACID Explanation',
                maxMarks: 10,
                result: AiCriterionResult.partial,
                awardMarks: 5,
                explanation: 'Hidden unapproved AI explanation.',
              ),
            ],
            proposedTotalMarks: 5,
            generalFeedback: 'Hidden unapproved AI summary.',
            provider: 'gemini',
            model: 'gemini-2.5-flash',
            promptVersion: 'v1',
            teacherApprovalStatus: AiGradingJobStatus.awaitingTeacherApproval,
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: AppProviders.createForTesting(
              store: store,
              quizRepository: quizRepo,
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: QuizResultScreen(
                args: QuizResultArgs(
                  classSummary: cs402,
                  quiz: quiz,
                  questions: questions,
                  submission: pendingSubmission,
                  distanceMeters: 4,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('PRESENT · PENDING REVIEW'), findsOneWidget);
        expect(find.text('Awaiting teacher approval'), findsWidgets);
        // Unapproved marks & feedback must stay hidden
        expect(find.text('Hidden unapproved AI explanation.'), findsNothing);
        expect(find.text('Hidden unapproved AI summary.'), findsNothing);
        expect(find.text('Approved Rubric Breakdown'), findsNothing);
        expect(find.text('Reference Guide: ACID prioritizes strong consistency.'), findsNothing);
        expect(tester.takeException(), isNull);

        // Now render the finalized, teacher-approved partial-credit result
        final QuizSubmission approvedSubmission = QuizSubmission(
          submissionId: 'sub_approved_12',
          quizId: quiz.quizId,
          sessionId: quiz.sessionId,
          classId: cs402.id,
          teacherId: teacher.uid,
          studentId: student.uid,
          studentName: student.fullName,
          studentAcademicId: student.academicId,
          answers: const <int>[-1],
          questionAnswers: <QuizQuestionAnswer>[
            QuizQuestionAnswer(
              questionId: 'q_essay_12',
              type: QuizQuestionType.essay,
              textAnswer: 'ACID ensures atomicity and isolation.',
              isCorrect: null,
              requiresManualReview: false,
              earnedMarks: 7,
              maxMarks: 10,
              teacherFeedback: 'Solid ACID breakdown; expand BASE tradeoffs.',
              approvedBy: teacher.uid,
              approvedCriteriaFeedback: <AiCriterionEvaluation>[
                AiCriterionEvaluation(
                  criterionId: 'c1',
                  title: 'ACID Properties',
                  maxMarks: 6,
                  result: AiCriterionResult.yes,
                  awardMarks: 6,
                  explanation: 'Covered Atomicity and Isolation clearly.',
                  evidence: 'ACID ensures atomicity and isolation.',
                ),
                AiCriterionEvaluation(
                  criterionId: 'c2',
                  title: 'BASE Tradeoffs',
                  maxMarks: 4,
                  result: AiCriterionResult.partial,
                  awardMarks: 1,
                  teacherOverrideResult: AiCriterionResult.partial,
                  finalAwardMarks: 1,
                  explanation: 'Needs eventual consistency comparison.',
                  missingConcepts: <String>['Eventual consistency'],
                ),
              ],
            ),
          ],
          score: 0,
          totalQuestions: 1,
          earnedMarks: 7,
          totalMarks: 10,
          autoGradedMaxMarks: 10,
          hasPendingManualReview: false,
          passingScorePercent: 60,
          passed: true,
          submittedAt: DateTime(2026, 12, 18, 12, 0),
        );

        await tester.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: AppProviders.createForTesting(
              store: store,
              quizRepository: quizRepo,
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: QuizResultScreen(
                args: QuizResultArgs(
                  classSummary: cs402,
                  quiz: quiz,
                  questions: questions,
                  submission: approvedSubmission,
                  distanceMeters: 4,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('PRESENT · VERIFIED'), findsOneWidget);
        expect(find.text('7 / 10 pts'), findsNWidgets(2));
        expect(find.text('Instructor-Approved Feedback'), findsOneWidget);
        expect(
          find.text('Solid ACID breakdown; expand BASE tradeoffs.'),
          findsOneWidget,
        );
        expect(find.text('Approved Rubric Breakdown'), findsOneWidget);
        expect(find.text('ACID Properties'), findsOneWidget);
        expect(find.text('BASE Tradeoffs'), findsOneWidget);
        expect(find.textContaining('Eventual consistency'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
