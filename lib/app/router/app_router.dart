import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/app_bottom_nav_bar.dart';
import '../../features/attendance/models/attendance_session.dart';
import '../../features/attendance/viewmodels/live_dashboard_viewmodel.dart';
import '../../features/attendance/viewmodels/start_session_viewmodel.dart';
import '../../features/attendance/views/live_attendance_dashboard_screen.dart';
import '../../features/attendance/views/start_session_screen.dart';
import '../../features/authentication/models/auth_user.dart';
import '../../features/authentication/viewmodels/authentication_viewmodel.dart';
import '../../features/authentication/views/authentication_screen.dart';
import '../../features/class_details/views/class_details_screen.dart';
import '../../features/profile_identity/views/profile_identity_screen.dart';
import '../../features/quiz/models/quiz_draft.dart';
import '../../features/quiz/viewmodels/location_quiz_viewmodel.dart';
import '../../features/quiz/views/location_quiz_screen.dart';
import '../../features/quiz/views/quiz_editor_screen.dart';
import '../../features/quiz/views/quiz_result_screen.dart';
import '../../features/student_classes/models/student_enrolled_class.dart';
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
  static const String quizEditor = '/quiz-editor';
  static const String locationQuiz = '/location-quiz';
  static const String quizResult = '/quiz-result';
}

/// Centralized navigation generator linking Authentication, Profile, Teacher/Student Workspaces, and Class Details.
abstract final class AppRouter {
  static void _navigateToRoleHome(BuildContext context, AuthUser user) {
    Navigator.of(context).pushReplacementNamed(
      user.role == UserRole.teacher
          ? AppRoutes.teacherWorkspace
          : AppRoutes.studentWorkspace,
      arguments: user,
    );
  }

  static void _signOut(BuildContext context) {
    context.read<StartSessionViewModel>().clear();
    context.read<TeacherClassesViewModel>().clear();
    context.read<StudentClassesViewModel>().clear();
    context.read<AuthenticationViewModel>().resetSessionState();
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.authentication, (_) => false);
  }

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.authentication:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => AuthenticationScreen(
            onAuthenticated: (AuthUser user) =>
                _navigateToRoleHome(context, user),
          ),
        );

      case AppRoutes.profile:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => ProfileIdentityScreen(
            onSignedOut: () => _signOut(context),
          ),
        );

      case AppRoutes.teacherWorkspace:
        final AuthUser? teacher = settings.arguments as AuthUser?;
        if (teacher == null) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (BuildContext context) => AuthenticationScreen(
              onAuthenticated: (AuthUser user) =>
                  _navigateToRoleHome(context, user),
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
              onAuthenticated: (AuthUser user) =>
                  _navigateToRoleHome(context, user),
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

      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => AuthenticationScreen(
            onAuthenticated: (AuthUser user) =>
                _navigateToRoleHome(context, user),
          ),
        );
    }
  }
}

/// Persistent two-tab workspace for teachers switching between Classes and Profile without losing state.
class TeacherWorkspaceShell extends StatelessWidget {
  final AuthUser teacher;
  final AppNavTab initialTab;

  const TeacherWorkspaceShell({
    super.key,
    required this.teacher,
    this.initialTab = AppNavTab.classes,
  });

  @override
  Widget build(BuildContext context) {
    return _RoleWorkspaceShell(
      initialTab: initialTab,
      buildClassesScreen: (VoidCallback selectProfileTab) =>
          TeacherClassesHomeScreen(
            teacher: teacher,
            showBottomNavigation: false,
            onProfileTabSelected: selectProfileTab,
            onClassSelected: (ClassSummary selectedClass) {
              Navigator.of(context).pushNamed(
                AppRoutes.classDetails,
                arguments: selectedClass.id,
              );
            },
          ),
    );
  }
}

/// Persistent two-tab workspace for students switching between Enrolled Classes and Profile.
class StudentWorkspaceShell extends StatelessWidget {
  final AuthUser student;
  final AppNavTab initialTab;

  const StudentWorkspaceShell({
    super.key,
    required this.student,
    this.initialTab = AppNavTab.classes,
  });

  void _openAttendanceSession(
    BuildContext context,
    StudentEnrolledClass enrolledClass,
  ) {
    final AttendanceSession? session = enrolledClass.activeSession;
    if (session != null &&
        session.mode == AttendanceSessionMode.locationRestrictedQuiz) {
      final String? quizId = session.quizId;
      if (quizId == null || quizId.isEmpty) {
        _showPendingFeatureMessage(
          context,
          'Quiz details are unavailable for this active session.',
        );
        return;
      }
      Navigator.of(context).pushNamed(
        AppRoutes.locationQuiz,
        arguments: LocationQuizArgs(
          classSummary: enrolledClass.classSummary,
          quizId: quizId,
          session: session,
          student: student,
        ),
      );
      return;
    }

    _showPendingFeatureMessage(
      context,
      'Mode 1 Location Punch-In belongs to Feature 10 and is not implemented yet.',
    );
  }

  void _showPendingFeatureMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return _RoleWorkspaceShell(
      initialTab: initialTab,
      buildClassesScreen: (VoidCallback selectProfileTab) =>
          StudentClassesHomeScreen(
            student: student,
            showBottomNavigation: false,
            onProfileTabSelected: selectProfileTab,
            onOpenSession: (StudentEnrolledClass enrolledClass) =>
                _openAttendanceSession(context, enrolledClass),
            onOpenQrScanner: () => _showPendingFeatureMessage(
              context,
              'QR Code Scanner belongs to Feature 09 and is not implemented yet.',
            ),
          ),
    );
  }
}

class _RoleWorkspaceShell extends StatefulWidget {
  final AppNavTab initialTab;
  final Widget Function(VoidCallback selectProfileTab) buildClassesScreen;

  const _RoleWorkspaceShell({
    required this.initialTab,
    required this.buildClassesScreen,
  });

  @override
  State<_RoleWorkspaceShell> createState() => _RoleWorkspaceShellState();
}

class _RoleWorkspaceShellState extends State<_RoleWorkspaceShell> {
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
            widget.buildClassesScreen(() => _selectTab(AppNavTab.profile)),
            ProfileIdentityScreen(
              showBottomNavigation: false,
              onClassesTabSelected: () => _selectTab(AppNavTab.classes),
              onSignedOut: () => AppRouter._signOut(context),
            ),
          ],
        ),
      ),
    );
  }
}
