import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../core/constants/app_constants.dart';
import '../core/services/location_service.dart';
import '../core/theme/app_theme.dart';
import 'providers/app_providers.dart';
import 'router/app_router.dart';

/// Root ClassTrack application widget wiring DI providers, NCTU theme, and routing.
class ClassTrackApp extends StatelessWidget {
  final List<SingleChildWidget>? providers;
  final String initialRoute;
  final Route<dynamic> Function(RouteSettings settings)? onGenerateRoute;

  const ClassTrackApp({
    super.key,
    this.providers,
    this.initialRoute = AppRoutes.authentication,
    this.onGenerateRoute,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: providers ?? AppProviders.create(),
      child: _LocationLifecycleWatcher(
        child: MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          initialRoute: initialRoute,
          onGenerateRoute: onGenerateRoute ?? AppRouter.onGenerateRoute,
        ),
      ),
    );
  }
}

/// Observes application lifecycle transitions so returning from OS Settings or
/// background immediately refreshes GPS service status and permission checks.
class _LocationLifecycleWatcher extends StatefulWidget {
  final Widget child;

  const _LocationLifecycleWatcher({required this.child});

  @override
  State<_LocationLifecycleWatcher> createState() =>
      _LocationLifecycleWatcherState();
}

class _LocationLifecycleWatcherState extends State<_LocationLifecycleWatcher>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(context.read<LocationService>().handleAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
