import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/app_bottom_nav_bar.dart';
import '../../features/attendance/viewmodels/live_dashboard_viewmodel.dart';
import '../../features/attendance/viewmodels/mode_1_punch_in_viewmodel.dart';
import '../../features/attendance/viewmodels/start_session_viewmodel.dart';
import '../../features/attendance/views/live_attendance_dashboard_screen.dart';
import '../../features/attendance/views/mode_1_location_punch_in_screen.dart';
import '../../features/attendance/views/start_session_screen.dart';
import '../../features/authentication/models/auth_user.dart';
import '../../features/authentication/viewmodels/authentication_viewmodel.dart';
import '../../features/authentication/views/authentication_screen.dart';
import '../../features/class_details/views/class_details_screen.dart';
import '../../features/class_history/models/class_history_models.dart';
import '../../features/class_history/views/student_class_history_screen.dart';
import '../../features/class_history/views/teacher_class_history_screen.dart';
import '../../features/ai_question_generation/models/question_generation_models.dart';
import '../../features/ai_question_generation/views/ai_question_generator_screen.dart';
import '../../features/error_edge_cases/viewmodels/error_edge_case_viewmodel.dart';
import '../../features/error_edge_cases/views/error_edge_case_screen.dart';
import '../../features/profile_identity/views/profile_identity_screen.dart';
import '../../features/qr_scanner/viewmodels/qr_scanner_viewmodel.dart';
import '../../features/qr_scanner/views/qr_code_scanner_screen.dart';
import '../../features/quiz/models/quiz_draft.dart';
import '../../features/quiz/viewmodels/location_quiz_viewmodel.dart';
import '../../features/quiz/viewmodels/submission_review_viewmodel.dart';
import '../../features/quiz/views/location_quiz_screen.dart';
import '../../features/quiz/views/quiz_editor_screen.dart';
import '../../features/quiz/views/quiz_result_screen.dart';
import '../../features/quiz/views/teacher_submission_review_screen.dart';
import '../../features/student_classes/viewmodels/student_classes_viewmodel.dart';
import '../../features/student_classes/views/student_classes_home_screen.dart';
import '../../features/teacher_classes/models/class_summary.dart';
import '../../features/teacher_classes/viewmodels/teacher_classes_viewmodel.dart';
import '../../features/teacher_classes/views/teacher_classes_home_screen.dart';

/// Named routes for ClassTrack screens.
abstract final class AppRoutes {
  static const String authentication = '/';
  static const String profile = '/profile';
  static const String teacherWorkspace = '/teacher';
  static const String studentWorkspace = '/student';
  static const String classDetails = '/class-details';
  static const String startSession = '/start-session';
  static const String liveDashboard = '/live-dashboard';
  static const String qrScanner = '/qr-scanner';
  static const String mode1PunchIn = '/mode-1-punch-in';
  static const String quizEditor = '/quiz-editor';
  static const String aiQuestionGenerator = '/ai-question-generator';
  static const String locationQuiz = '/location-quiz';
  static const String quizResult = '/quiz-result';
  static const String submissionReview = '/submission-review';
  static const String teacherClassHistory = '/teacher-class-history';
  static const String studentClassHistory = '/student-class-history';
  static const String errorEdgeCase = '/error-edge-case';
}

/// Centralized navigation generator linking Authentication, Profile, Teacher Classes, and Class Details.
abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.authentication:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => AuthenticationScreen(
            onAuthenticated: (AuthUser user) {
              if (user.role == UserRole.teacher) {
                Navigator.of(context).pushReplacementNamed(
                  AppRoutes.teacherWorkspace,
                  arguments: user,
                );
              } else {
                Navigator.of(context).pushReplacementNamed(
                  AppRoutes.studentWorkspace,
                  arguments: user,
                );
              }
            },
          ),
        );

      case AppRoutes.profile:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => ProfileIdentityScreen(
            onSignedOut: () {
              context.read<StartSessionViewModel>().clear();
              context.read<TeacherClassesViewModel>().clear();
              context.read<StudentClassesViewModel>().clear();
              context.read<AuthenticationViewModel>().resetSessionState();
              Navigator.of(context).pushNamedAndRemoveUntil(
                AppRoutes.authentication,
                (_) => false,
              );
            },
          ),
        );

      case AppRoutes.teacherWorkspace:
        final AuthUser? teacher = settings.arguments as AuthUser?;
        if (teacher == null) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (BuildContext context) => AuthenticationScreen(
              onAuthenticated: (AuthUser user) {
                Navigator.of(context).pushReplacementNamed(
                  user.role == UserRole.teacher
                      ? AppRoutes.teacherWorkspace
                      : AppRoutes.studentWorkspace,
                  arguments: user,
                );
              },
            ),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => TeacherWorkspaceShell(teacher: teacher),
        );

      case AppRoutes.studentWorkspace:
        final AuthUser? student = settings.arguments as AuthUser?;
        if (student == null) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (BuildContext context) => AuthenticationScreen(
              onAuthenticated: (AuthUser user) {
                Navigator.of(context).pushReplacementNamed(
                  user.role == UserRole.teacher
                      ? AppRoutes.teacherWorkspace
                      : AppRoutes.studentWorkspace,
                  arguments: user,
                );
              },
            ),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => StudentWorkspaceShell(student: student),
        );

      case AppRoutes.classDetails:
        final String classId = settings.arguments as String? ?? '';
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => ClassDetailsScreen(classId: classId),
        );

      case AppRoutes.startSession:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! StartSessionArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => StartSessionScreen(args: rawArgs),
        );

      case AppRoutes.liveDashboard:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! LiveDashboardArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => LiveAttendanceDashboardScreen(args: rawArgs),
        );

      case AppRoutes.qrScanner:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! QrScannerArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<dynamic>(
          settings: settings,
          builder: (_) => QrCodeScannerScreen(args: rawArgs),
        );

      case AppRoutes.mode1PunchIn:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! Mode1PunchInArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => Mode1LocationPunchInScreen(args: rawArgs),
        );

      case AppRoutes.quizEditor:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! QuizEditorArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<QuizEditorResult?>(
          settings: settings,
          builder: (_) => QuizEditorScreen(args: rawArgs),
        );

      case AppRoutes.locationQuiz:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! LocationQuizArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => LocationQuizScreen(args: rawArgs),
        );

      case AppRoutes.quizResult:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! QuizResultArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => QuizResultScreen(args: rawArgs),
        );

      case AppRoutes.submissionReview:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! SubmissionReviewArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => TeacherSubmissionReviewScreen(args: rawArgs),
        );

      case AppRoutes.teacherClassHistory:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! TeacherClassHistoryArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => TeacherClassHistoryScreen(args: rawArgs),
        );

      case AppRoutes.studentClassHistory:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! StudentClassHistoryArgs) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => StudentClassHistoryScreen(args: rawArgs),
        );

      case AppRoutes.errorEdgeCase:
        final Object? rawArgs = settings.arguments;
        return MaterialPageRoute<bool>(
          settings: settings,
          builder: (_) => ErrorEdgeCaseScreen(
            args: rawArgs is ErrorEdgeCaseArgs
                ? rawArgs
                : const ErrorEdgeCaseArgs(showStateSelector: true),
          ),
        );

      case AppRoutes.aiQuestionGenerator:
        final Object? rawArgs = settings.arguments;
        if (rawArgs is! AiQuestionGeneratorArgs) {
          return MaterialPageRoute<List<QuizDraftQuestion>?>(
            settings: settings,
            builder: (_) => const ClassDetailsScreen(classId: ''),
          );
        }
        return MaterialPageRoute<List<QuizDraftQuestion>?>(
          settings: settings,
          builder: (_) => AiQuestionGeneratorScreen(args: rawArgs),
        );

      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => AuthenticationScreen(
            onAuthenticated: (AuthUser user) {
              if (user.role == UserRole.teacher) {
                Navigator.of(context).pushReplacementNamed(
                  AppRoutes.teacherWorkspace,
                  arguments: user,
                );
              } else {
                Navigator.of(context).pushReplacementNamed(
                  AppRoutes.studentWorkspace,
                  arguments: user,
                );
              }
            },
          ),
        );
    }
  }
}

/// Persistent two-tab workspace for students switching between Enrolled Classes and Profile.
class StudentWorkspaceShell extends StatefulWidget {
  final AuthUser student;
  final AppNavTab initialTab;

  const StudentWorkspaceShell({
    super.key,
    required this.student,
    this.initialTab = AppNavTab.classes,
  });

  @override
  State<StudentWorkspaceShell> createState() => _StudentWorkspaceShellState();
}

class _StudentWorkspaceShellState extends State<StudentWorkspaceShell> {
  late AppNavTab _currentTab;

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab;
  }

  void _selectTab(AppNavTab tab) {
    if (_currentTab == tab) return;
    setState(() {
      _currentTab = tab;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentTab == AppNavTab.classes,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop && _currentTab == AppNavTab.profile) {
          _selectTab(AppNavTab.classes);
        }
      },
      child: Scaffold(
        bottomNavigationBar: AppBottomNavBar(
          currentTab: _currentTab,
          onTabSelected: _selectTab,
        ),
        body: IndexedStack(
          index: _currentTab == AppNavTab.classes ? 0 : 1,
          children: <Widget>[
            StudentClassesHomeScreen(
              student: widget.student,
              showBottomNavigation: false,
              onProfileTabSelected: () => _selectTab(AppNavTab.profile),
            ),
            ProfileIdentityScreen(
              showBottomNavigation: false,
              onClassesTabSelected: () => _selectTab(AppNavTab.classes),
              onSignedOut: () {
                context.read<StudentClassesViewModel>().clear();
                context.read<AuthenticationViewModel>().resetSessionState();
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.authentication,
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Persistent two-tab workspace for teachers switching between Classes and Profile without losing state.
class TeacherWorkspaceShell extends StatefulWidget {
  final AuthUser teacher;
  final AppNavTab initialTab;

  const TeacherWorkspaceShell({
    super.key,
    required this.teacher,
    this.initialTab = AppNavTab.classes,
  });

  @override
  State<TeacherWorkspaceShell> createState() => _TeacherWorkspaceShellState();
}

class _TeacherWorkspaceShellState extends State<TeacherWorkspaceShell> {
  late AppNavTab _currentTab;

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab;
  }

  void _selectTab(AppNavTab tab) {
    if (_currentTab == tab) return;
    setState(() {
      _currentTab = tab;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentTab == AppNavTab.classes,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop && _currentTab == AppNavTab.profile) {
          _selectTab(AppNavTab.classes);
        }
      },
      child: Scaffold(
        bottomNavigationBar: AppBottomNavBar(
          currentTab: _currentTab,
          onTabSelected: _selectTab,
        ),
        body: IndexedStack(
          index: _currentTab == AppNavTab.classes ? 0 : 1,
          children: <Widget>[
            TeacherClassesHomeScreen(
              teacher: widget.teacher,
              showBottomNavigation: false,
              onProfileTabSelected: () => _selectTab(AppNavTab.profile),
              onClassSelected: (ClassSummary selectedClass) {
                Navigator.of(context).pushNamed(
                  AppRoutes.classDetails,
                  arguments: selectedClass.id,
                );
              },
            ),
            ProfileIdentityScreen(
              showBottomNavigation: false,
              onClassesTabSelected: () => _selectTab(AppNavTab.classes),
              onSignedOut: () {
                context.read<StartSessionViewModel>().clear();
                context.read<TeacherClassesViewModel>().clear();
                context.read<AuthenticationViewModel>().resetSessionState();
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.authentication,
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
