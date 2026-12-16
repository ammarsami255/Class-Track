import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/app_bottom_nav_bar.dart';
import '../../features/authentication/models/auth_user.dart';
import '../../features/authentication/viewmodels/authentication_viewmodel.dart';
import '../../features/authentication/views/authentication_screen.dart';
import '../../features/class_details/views/class_details_screen.dart';
import '../../features/profile_identity/views/profile_identity_screen.dart';
import '../../features/teacher_classes/models/class_summary.dart';
import '../../features/teacher_classes/viewmodels/teacher_classes_viewmodel.dart';
import '../../features/teacher_classes/views/teacher_classes_home_screen.dart';

/// Named routes for the first four ClassTrack features.
abstract final class AppRoutes {
  static const String authentication = '/';
  static const String profile = '/profile';
  static const String teacherWorkspace = '/teacher';
  static const String classDetails = '/class-details';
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
                Navigator.of(context).pushReplacementNamed(AppRoutes.profile);
              }
            },
          ),
        );

      case AppRoutes.profile:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => ProfileIdentityScreen(
            onSignedOut: () {
              context.read<TeacherClassesViewModel>().clear();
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
                      : AppRoutes.profile,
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

      case AppRoutes.classDetails:
        final String classId = settings.arguments as String? ?? '';
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => ClassDetailsScreen(classId: classId),
        );

      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => AuthenticationScreen(
            onAuthenticated: (AuthUser user) {
              Navigator.of(context).pushReplacementNamed(
                user.role == UserRole.teacher
                    ? AppRoutes.teacherWorkspace
                    : AppRoutes.profile,
                arguments: user,
              );
            },
          ),
        );
    }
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
