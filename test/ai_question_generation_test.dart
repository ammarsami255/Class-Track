import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/app/router/app_router.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/ai_question_generation/models/question_generation_models.dart';
import 'package:classtrack/features/ai_question_generation/repositories/mock_question_generation_repository.dart';
import 'package:classtrack/features/ai_question_generation/viewmodels/question_generation_viewmodel.dart';
import 'package:classtrack/features/ai_question_generation/views/ai_question_generator_screen.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_draft.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/quiz/viewmodels/quiz_editor_viewmodel.dart';
import 'package:classtrack/features/quiz/views/quiz_editor_screen.dart';
import 'package:classtrack/features/teacher_classes/models/class_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _SpyQuizRepository extends MockQuizRepository {
  int createQuizCalls = 0;

  @override
  Future<Quiz> createQuizWithQuestions({
    required Quiz quiz,
    required List<QuizQuestion> questions,
  }) async {
    createQuizCalls++;
    return super.createQuizWithQuestions(quiz: quiz, questions: questions);
  }
}

void main() {
  const ClassSummary sampleClass = ClassSummary(
    id: 'class_cs402',
    courseCode: 'CS402',
    courseName: 'Distributed Systems',
    section: 'Sec 1',
    joinCode: 'CT-4021',
    enrolledCount: 25,
    hasActiveSession: false,
    teacherId: 'teacher_1',
    teacherName: 'Dr. Karim El-Sayed',
    teacherAcademicId: 'T-1001',
  );

  AiQuestionGeneratorArgs sampleArgs({int maxAddable = 20}) {
    return AiQuestionGeneratorArgs(
      classId: sampleClass.id,
      courseCode: sampleClass.courseCode,
      className: sampleClass.courseName,
      existingPrompts: const <String>[
        'Existing quiz question about Byzantine fault tolerance',
      ],
      maxAddableQuestions: maxAddable,
    );
  }

  group('QuestionGenerationViewModel unit & validation tests', () {
    test('rejects empty lecture title and invalid question counts locally', () async {
      final MockQuestionGenerationRepository repo =
          MockQuestionGenerationRepository();
      final QuestionGenerationViewModel vm = QuestionGenerationViewModel(repo);
      vm.initialize(sampleArgs());

      // Empty title -> blocked before calling repository
      vm.setLectureTitle('  ');
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('lecture title'));
      expect(repo.generationCalls, 0);

      // Too short title
      vm.setLectureTitle('A');
      expect(await vm.generateQuestions(), isFalse);
      expect(repo.generationCalls, 0);

      // Invalid count: 0, 21, non-numeric
      vm.setLectureTitle('Consensus Protocols');
      vm.setQuestionCountInput('0');
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('between'));

      vm.setQuestionCountInput('21');
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('between'));

      vm.setQuestionCountInput('abc');
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('whole number'));
      expect(repo.generationCalls, 0);
    });

    test('generates exact requested variable counts (1, 3, 7, 12)', () async {
      final MockQuestionGenerationRepository repo =
          MockQuestionGenerationRepository();
      final QuestionGenerationViewModel vm = QuestionGenerationViewModel(repo);

      for (final int count in <int>[1, 3, 7, 12]) {
        vm.initialize(sampleArgs());
        vm.setLectureTitle('Transaction Isolation Levels');
        vm.setLectureContext('Read Committed, Repeatable Read, Serializable');
        vm.setQuestionCountInput('$count');

        final bool ok = await vm.generateQuestions();
        expect(ok, isTrue, reason: 'Failed for count=$count');
        expect(vm.stage, QuestionGenerationStage.review);
        expect(vm.drafts.length, count);
        expect(repo.recordedRequests.last.questionCount, count);
      }
    });

    test('rejects fewer/more questions, duplicate MCQ options, bad answer indices, duplicates, and unsupported types', () async {
      final MockQuestionGenerationRepository repo =
          MockQuestionGenerationRepository();
      final QuestionGenerationViewModel vm = QuestionGenerationViewModel(repo);

      // 1) Too few questions returned (2 instead of 3)
      vm.initialize(sampleArgs());
      vm.setLectureTitle('Databases');
      vm.setQuestionCountInput('3');
      repo.rawOverride = (QuizGenerationRequestParams p) async =>
          <Map<String, dynamic>>[
            <String, dynamic>{
              'questionType': 'true_false',
              'prompt': 'First valid prompt',
              'correctOptionIndex': 0,
            },
            <String, dynamic>{
              'questionType': 'true_false',
              'prompt': 'Second valid prompt',
              'correctOptionIndex': 1,
            },
          ];
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('Expected exactly 3'));

      // 2) Too many questions returned (4 instead of 3)
      repo.rawOverride = (QuizGenerationRequestParams p) async =>
          List<Map<String, dynamic>>.generate(
            4,
            (int i) => <String, dynamic>{
              'questionType': 'true_false',
              'prompt': 'Unique question number ${i + 1}',
              'correctOptionIndex': 0,
            },
          );
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('Expected exactly 3'));

      // 3) Duplicate MCQ options rejected
      vm.setQuestionCountInput('1');
      repo.rawOverride = (QuizGenerationRequestParams p) async =>
          <Map<String, dynamic>>[
            <String, dynamic>{
              'questionType': 'mcq',
              'prompt': 'Which cache policy evicts oldest item?',
              'options': <String>['FIFO', 'fifo', 'LRU', 'LFU'],
              'correctOptionIndex': 0,
            },
          ];
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('duplicate answer options'));

      // 4) Out-of-range MCQ answer index rejected
      repo.rawOverride = (QuizGenerationRequestParams p) async =>
          <Map<String, dynamic>>[
            <String, dynamic>{
              'questionType': 'mcq',
              'prompt': 'Which cache policy evicts least recently used item?',
              'options': <String>['FIFO', 'LRU', 'LFU', 'Random'],
              'correctOptionIndex': 4,
            },
          ];
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('invalid correct answer index'));

      // 5) Duplicate prompt across batch rejected
      vm.setQuestionCountInput('2');
      repo.rawOverride = (QuizGenerationRequestParams p) async =>
          <Map<String, dynamic>>[
            <String, dynamic>{
              'questionType': 'true_false',
              'prompt': 'Does Two-Phase Commit guarantee atomicity?',
              'correctOptionIndex': 0,
            },
            <String, dynamic>{
              'questionType': 'true_false',
              'prompt': 'Does two-phase commit guarantee atomicity?!',
              'correctOptionIndex': 0,
            },
          ];
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('duplicate'));

      // 6) Malformed item inside list rejected
      vm.setQuestionCountInput('1');
      repo.rawOverride = (QuizGenerationRequestParams p) async =>
          <dynamic>['not-a-map'];
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('malformed'));

      // 7) Unsupported type rejected
      repo.rawOverride = (QuizGenerationRequestParams p) async =>
          <Map<String, dynamic>>[
            <String, dynamic>{
              'questionType': 'matching',
              'prompt': 'Match terms correctly',
            },
          ];
      expect(await vm.generateQuestions(), isFalse);
      expect(vm.errorMessage, contains('unsupported format'));
    });

    test('propagates network, timeout, and rate limit errors without discarding existing drafts on Regenerate All', () async {
      final MockQuestionGenerationRepository repo =
          MockQuestionGenerationRepository();
      final QuestionGenerationViewModel vm = QuestionGenerationViewModel(repo);
      vm.initialize(sampleArgs());
      vm.setLectureTitle('CAP Theorem');
      vm.setQuestionCountInput('2');
      expect(await vm.generateQuestions(), isTrue);
      final String firstPromptSnapshot = vm.drafts.first.prompt;

      for (final QuestionGenerationException err in <QuestionGenerationException>[
        const QuestionGenerationException(
          type: QuestionGenerationFailureType.network,
          message: 'Network down.',
        ),
        const QuestionGenerationException(
          type: QuestionGenerationFailureType.timeout,
          message: 'Timed out.',
        ),
        const QuestionGenerationException(
          type: QuestionGenerationFailureType.rateLimited,
          message: 'Rate limit exceeded.',
        ),
      ]) {
        repo.forcedException = err;
        expect(await vm.regenerateAll(), isFalse);
        expect(vm.errorMessage, err.message);
        expect(vm.drafts.length, 2);
        expect(vm.drafts.first.prompt, firstPromptSnapshot);
      }
    });

    test('ignores duplicate concurrent generate requests while busy', () async {
      final MockQuestionGenerationRepository repo =
          MockQuestionGenerationRepository(
            simulatedLatency: const Duration(milliseconds: 50),
          );
      final QuestionGenerationViewModel vm = QuestionGenerationViewModel(repo);
      vm.initialize(sampleArgs());
      vm.setLectureTitle('Operating Systems Scheduling');
      vm.setQuestionCountInput('2');

      final Future<bool> first = vm.generateQuestions();
      final Future<bool> second = vm.generateQuestions();

      expect(await first, isTrue);
      expect(await second, isFalse);
      expect(repo.generationCalls, 1);
    });

    test('supports full editing, draft removal, single regeneration with sibling avoidance, and validation before approval', () async {
      final MockQuestionGenerationRepository repo =
          MockQuestionGenerationRepository();
      final QuestionGenerationViewModel vm = QuestionGenerationViewModel(repo);
      vm.initialize(sampleArgs());
      vm.setLectureTitle('Replication & Raft');
      vm.setQuestionCountInput('3');
      expect(await vm.generateQuestions(), isTrue);
      expect(vm.drafts.length, 3);

      // Edit first draft prompt and MCQ correct answer / options
      vm.updateDraftType(0, QuizQuestionType.mcq);
      vm.updateDraftPrompt(0, 'Edited: Which Raft role accepts client writes?');
      vm.updateMcqOption(0, 0, 'Follower');
      vm.updateMcqOption(0, 1, 'Leader');
      vm.setCorrectOptionIndex(0, 1);
      vm.updateDraftPoints(0, 3.0);

      // Single question regeneration on Q2 passes sibling prompts in avoidPrompts
      final String oldQ2 = vm.drafts[1].prompt;
      expect(await vm.regenerateSingleQuestion(1), isTrue);
      expect(vm.drafts[1].prompt, isNot(equals(oldQ2)));
      final QuizGenerationRequestParams lastReq = repo.recordedRequests.last;
      expect(lastReq.questionCount, 1);
      expect(
        lastReq.avoidPrompts,
        contains('Edited: Which Raft role accepts client writes?'),
      );

      // Remove Q3
      vm.removeDraftQuestion(2);
      expect(vm.drafts.length, 2);

      // Make Q2 invalid (blank prompt) -> approval blocked
      vm.updateDraftPrompt(1, '   ');
      expect(vm.approveDrafts(), isNull);
      expect(vm.errorMessage, contains('Q2'));

      // Restore valid Q2 prompt -> approval succeeds
      vm.updateDraftPrompt(1, 'Valid updated second question?');
      final List<QuizDraftQuestion>? approved = vm.approveDrafts();
      expect(approved, isNotNull);
      expect(approved!.length, 2);
      expect(
        approved.first.prompt,
        'Edited: Which Raft role accepts client writes?',
      );
      expect(approved.first.correctOptionIndices, <int>[1]);
      expect(approved.first.points, 3.0);
    });

    test('strictly isolated from Criteria Suggestion: AI Question Gen failure never affects suggestRubricWithAi', () async {
      final MockQuestionGenerationRepository brokenAiGenRepo =
          MockQuestionGenerationRepository(
            forcedException: const QuestionGenerationException(
              type: QuestionGenerationFailureType.serviceUnavailable,
              message: 'AI question generation offline.',
            ),
          );
      final MockQuizRepository quizRepo = MockQuizRepository();

      final QuestionGenerationViewModel aiGenVm = QuestionGenerationViewModel(
        brokenAiGenRepo,
      );
      aiGenVm.initialize(sampleArgs());
      aiGenVm.setLectureTitle('Microservices');
      expect(await aiGenVm.generateQuestions(), isFalse);
      expect(aiGenVm.errorMessage, isNotEmpty);

      // Existing Criteria Suggestion in QuizEditorViewModel continues independently
      final QuizEditorViewModel editorVm = QuizEditorViewModel(quizRepo);
      editorVm.initialize(const QuizEditorArgs(classSummary: sampleClass));
      editorVm.setQuestionType(0, QuizQuestionType.essay);
      editorVm.updatePrompt(0, 'Explain ACID properties with examples.');
      await editorVm.suggestRubricWithAi(0);

      expect(editorVm.questions.first.rubricCriteria, isNotEmpty);
      expect(editorVm.errorMessage, isNull);
    });
  });

  group('End-to-end Quiz Editor + AI Generator widget tests', () {
    testWidgets('canceling review never alters Quiz Editor or calls Firestore save; approving merges drafts until explicit Save Quiz', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final _SpyQuizRepository spyQuizRepo = _SpyQuizRepository();
      final MockQuestionGenerationRepository mockGenRepo =
          MockQuestionGenerationRepository();

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            quizRepository: spyQuizRepo,
            questionGenerationRepository: mockGenRepo,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: QuizEditorScreen(
              args: const QuizEditorArgs(classSummary: sampleClass),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Generate with AI from Quiz Editor
      await tester.tap(
        find.byKey(const ValueKey<String>('quiz_editor_generate_ai_btn')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Generate with AI'), findsOneWidget);

      // Fill lecture title + set requested count to 3
      await tester.enterText(
        find.byKey(const ValueKey<String>('lecture_title_input')),
        'CAP Theorem',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('question_count_input')),
        '3',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('generate_questions_cta')),
      );
      await tester.pumpAndSettle();

      // Review screen shows 3 editable drafts and STILL 0 saves
      expect(find.text('3 Draft Question(s) for Review'), findsOneWidget);
      expect(spyQuizRepo.createQuizCalls, 0);

      // Remove 1 draft -> 2 left; still 0 saves
      final Finder removeBtn2 = find.byKey(
        const ValueKey<String>('remove_draft_2'),
      );
      await tester.ensureVisible(removeBtn2);
      await tester.pumpAndSettle();
      await tester.tap(removeBtn2);
      await tester.pumpAndSettle();
      expect(find.text('2 Draft Question(s) for Review'), findsOneWidget);

      // Cancel -> returns to Quiz Editor unchanged with 0 saves
      await tester.tap(
        find.byKey(const ValueKey<String>('cancel_ai_drafts_btn')),
      );
      await tester.pumpAndSettle();
      expect(find.text('0/3 complete'), findsOneWidget);
      expect(spyQuizRepo.createQuizCalls, 0);

      // Re-open, generate 2 questions, approve them
      await tester.tap(
        find.byKey(const ValueKey<String>('quiz_editor_generate_ai_btn')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('lecture_title_input')),
        'Eventual Consistency',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('question_count_input')),
        '2',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('generate_questions_cta')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('approve_ai_drafts_btn')),
      );
      await tester.pumpAndSettle();

      // Blank placeholders replaced with 2 complete approved drafts, STILL 0 Firestore saves!
      expect(find.text('2/2 complete'), findsOneWidget);
      expect(spyQuizRepo.createQuizCalls, 0);

      // Explicit Save Quiz finally persists the approved questions
      await tester.tap(find.text('Save Quiz'));
      await tester.pumpAndSettle();
      expect(spyQuizRepo.createQuizCalls, 1);
    });

    for (final Size viewport in const <Size>[
      Size(360, 800),
      Size(375, 812),
      Size(390, 844),
      Size(430, 932),
    ]) {
      testWidgets(
        'renders configure and review phases without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (WidgetTester tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MultiProvider(
              providers: AppProviders.createForTesting(),
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                home: AiQuestionGeneratorScreen(args: sampleArgs()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.enterText(
            find.byKey(const ValueKey<String>('lecture_title_input')),
            'Database Indexing',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('question_count_input')),
            '4',
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('generate_questions_cta')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('4 Draft Question(s) for Review'), findsOneWidget);
        },
      );
    }
  });
}
