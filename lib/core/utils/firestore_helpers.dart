import 'package:cloud_firestore/cloud_firestore.dart';

/// Parses Firestore [Timestamp], [DateTime], or ISO-8601 [String] values cleanly.
DateTime? parseFirestoreDateTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is Timestamp) return value.toDate();
  if (value is String) return DateTime.tryParse(value);
  return null;
}

/// Collection names centralized across Firestore repositories.
abstract final class FirestoreCollections {
  static const String users = 'users';
  static const String classes = 'classes';
  static const String joinCodes = 'join_codes';
  static const String enrollments = 'enrollments';
  static const String attendanceSessions = 'attendance_sessions';
  static const String attendanceRecords = 'attendance_records';
  static const String quizzes = 'quizzes';
  static const String questions = 'questions';
  static const String quizSubmissions = 'quiz_submissions';
  static const String essayRubrics = 'essay_rubrics';
  static const String rubricSuggestionRequests = 'rubric_suggestion_requests';
  static const String aiGradingJobs = 'ai_grading_jobs';
  static const String aiEvaluations = 'ai_evaluations';
}
