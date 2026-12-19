import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/question_generation_models.dart';
import 'question_generation_repository.dart';

/// Spark-safe repository communicating through isolated `question_generation_requests`.
///
/// Security: Client code contains zero Gemini API keys. The local Node.js backend
/// service (`backend/ai-question-generation/`) claims pending requests and populates
/// validated draft `questions` onto the request document without modifying `quizzes`.
class FirestoreQuestionGenerationRepository
    implements QuestionGenerationRepository {
  static const String collectionName = 'question_generation_requests';

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final Duration _timeout;

  int _sequence = 1;

  FirestoreQuestionGenerationRepository(
    this._firestore,
    this._auth, {
    Duration timeout = QuestionGenerationConstraints.requestTimeout,
  }) : _timeout = timeout;

  @override
  Future<List<GeneratedQuestionDraft>> generateQuestions(
    QuizGenerationRequestParams params,
  ) async {
    final String? validationError = params.validate();
    if (validationError != null) {
      throw QuestionGenerationException(
        type: params.lectureTitle.trim().length < 2
            ? QuestionGenerationFailureType.emptyLectureTitle
            : QuestionGenerationFailureType.invalidQuestionCount,
        message: validationError,
      );
    }

    final User? user = _auth.currentUser;
    if (user == null) {
      throw const QuestionGenerationException(
        type: QuestionGenerationFailureType.unauthenticated,
        message: 'Sign in as a teacher to generate questions with AI.',
      );
    }

    final DocumentReference<Map<String, dynamic>> docRef =
        _firestore.collection(collectionName).doc();
    final List<String> allowedTypeValues = params.allowedTypes
        .map((t) => t.storageValue)
        .toList(growable: false);
    final List<String> cleanAvoidPrompts = params.avoidPrompts
        .map((String p) => p.trim())
        .where((String p) => p.isNotEmpty)
        .take(30)
        .toList(growable: false);

    try {
      await docRef.set(<String, dynamic>{
        'requestId': docRef.id,
        'teacherId': user.uid,
        'classId': params.classId,
        'lectureTitle': params.lectureTitle.trim(),
        'lectureContext': params.lectureContext.trim(),
        'questionCount': params.questionCount,
        'allowedTypes': allowedTypeValues,
        if (cleanAvoidPrompts.isNotEmpty) 'avoidPrompts': cleanAvoidPrompts,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      final Completer<List<GeneratedQuestionDraft>> completer =
          Completer<List<GeneratedQuestionDraft>>();
      late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> sub;

      sub = docRef.snapshots().listen(
        (DocumentSnapshot<Map<String, dynamic>> snap) {
          if (completer.isCompleted || !snap.exists) return;
          final Map<String, dynamic>? data = snap.data();
          if (data == null) return;
          final String status = (data['status'] as String? ?? 'pending').trim();

          if (status == 'completed') {
            try {
              final List<dynamic>? rawList = data['questions'] as List<dynamic>?;
              final List<GeneratedQuestionDraft> validated =
                  validateGeneratedDraftBatch(
                rawList,
                requestedCount: params.questionCount,
                allowedTypes: params.allowedTypes,
                avoidPrompts: params.avoidPrompts,
                draftIdOffset: _sequence,
              );
              _sequence += validated.length;
              completer.complete(validated);
            } on QuestionGenerationException catch (err) {
              completer.completeError(err);
            } catch (err) {
              completer.completeError(
                QuestionGenerationException(
                  type: QuestionGenerationFailureType.malformedResponse,
                  message:
                      'Could not parse AI question response (${err.toString()}).',
                ),
              );
            }
          } else if (status == 'failed') {
            completer.completeError(
              QuestionGenerationException.fromBackendCode(
                data['errorCode'] as String?,
                data['errorMessage'] as String?,
              ),
            );
          }
        },
        onError: (Object error) {
          if (!completer.isCompleted) {
            completer.completeError(_mapFirebaseError(error));
          }
        },
      );

      try {
        return await completer.future.timeout(
          _timeout,
          onTimeout: () => throw const QuestionGenerationException(
            type: QuestionGenerationFailureType.timeout,
            message:
                'AI Question Generation service timed out. Make sure the local backend/ai-question-generation worker is running and try again.',
          ),
        );
      } finally {
        await sub.cancel();
      }
    } on QuestionGenerationException {
      rethrow;
    } catch (error) {
      throw _mapFirebaseError(error);
    }
  }

  QuestionGenerationException _mapFirebaseError(Object error) {
    if (error is QuestionGenerationException) return error;
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return const QuestionGenerationException(
          type: QuestionGenerationFailureType.permissionDenied,
          message:
              'Permission denied for AI question generation. Verify you own this class as a teacher.',
        );
      }
      if (error.code == 'unavailable' || error.code == 'network-request-failed') {
        return const QuestionGenerationException(
          type: QuestionGenerationFailureType.network,
          message:
              'Network connection lost while waiting for generated questions.',
        );
      }
      if (error.code == 'deadline-exceeded') {
        return const QuestionGenerationException(
          type: QuestionGenerationFailureType.timeout,
          message: 'AI question generation request timed out.',
        );
      }
    }
    return const QuestionGenerationException(
      type: QuestionGenerationFailureType.unknown,
      message: 'Failed to generate draft questions. Please retry.',
    );
  }
}
