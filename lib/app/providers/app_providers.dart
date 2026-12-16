import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/services/device_permissions_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/mock_classtrack_store.dart';
import '../../features/attendance/repositories/attendance_repository.dart';
import '../../features/attendance/repositories/firestore_attendance_repository.dart';
import '../../features/attendance/repositories/mock_attendance_repository.dart';
import '../../features/attendance/viewmodels/live_dashboard_viewmodel.dart';
import '../../features/attendance/viewmodels/start_session_viewmodel.dart';
import '../../features/authentication/repositories/auth_repository.dart';
import '../../features/authentication/repositories/firebase_auth_repository.dart';
import '../../features/authentication/repositories/mock_auth_repository.dart';
import '../../features/authentication/viewmodels/authentication_viewmodel.dart';
import '../../features/class_details/repositories/enrollment_repository.dart';
import '../../features/class_details/repositories/firestore_enrollment_repository.dart';
import '../../features/class_details/repositories/mock_enrollment_repository.dart';
import '../../features/class_details/viewmodels/class_details_viewmodel.dart';
import '../../features/profile_identity/repositories/firebase_profile_repository.dart';
import '../../features/profile_identity/repositories/mock_profile_repository.dart';
import '../../features/profile_identity/repositories/profile_repository.dart';
import '../../features/profile_identity/repositories/user_repository.dart';
import '../../features/profile_identity/repositories/firestore_user_repository.dart';
import '../../features/profile_identity/repositories/mock_user_repository.dart';
import '../../features/profile_identity/viewmodels/profile_viewmodel.dart';
import '../../features/quiz/repositories/firestore_quiz_repository.dart';
import '../../features/quiz/repositories/mock_quiz_repository.dart';
import '../../features/quiz/repositories/quiz_repository.dart';
import '../../features/quiz/viewmodels/location_quiz_viewmodel.dart';
import '../../features/quiz/viewmodels/quiz_editor_viewmodel.dart';
import '../../features/student_classes/viewmodels/student_classes_viewmodel.dart';
import '../../features/teacher_classes/repositories/class_repository.dart';
import '../../features/teacher_classes/repositories/firestore_class_repository.dart';
import '../../features/teacher_classes/repositories/mock_class_repository.dart';
import '../../features/teacher_classes/viewmodels/teacher_classes_viewmodel.dart';

/// Dependency injection container wiring Firebase repositories and ViewModels via constructors.
abstract final class AppProviders {
  /// Production provider graph backed by Firebase Authentication and Cloud Firestore.
  static List<SingleChildWidget> create({
    DevicePermissionsService? permissionsService,
    LocationService? locationService,
    AuthRepository? authRepository,
    UserRepository? userRepository,
    ProfileRepository? profileRepository,
    ClassRepository? classRepository,
    EnrollmentRepository? enrollmentRepository,
    AttendanceRepository? attendanceRepository,
    QuizRepository? quizRepository,
  }) {
    final FirebaseAuth firebaseAuth = FirebaseAuth.instance;
    final FirebaseFirestore firestore = FirebaseFirestore.instance;

    final DevicePermissionsService resolvedPermissions =
        permissionsService ?? MockDevicePermissionsService();
    final LocationService resolvedLocation =
        locationService ?? GeolocatorLocationService();
    final UserRepository resolvedUserRepo =
        userRepository ?? FirestoreUserRepository(firestore);
    final AuthRepository resolvedAuthRepo =
        authRepository ?? FirebaseAuthRepository(firebaseAuth, resolvedUserRepo);
    final ProfileRepository resolvedProfileRepo =
        profileRepository ??
        FirebaseProfileRepository(
          resolvedAuthRepo,
          resolvedUserRepo,
          resolvedPermissions,
        );
    final ClassRepository resolvedClassRepo =
        classRepository ?? FirestoreClassRepository(firestore);
    final EnrollmentRepository resolvedEnrollmentRepo =
        enrollmentRepository ?? FirestoreEnrollmentRepository(firestore);
    final AttendanceRepository resolvedAttendanceRepo =
        attendanceRepository ?? FirestoreAttendanceRepository(firestore);
    final QuizRepository resolvedQuizRepo =
        quizRepository ?? FirestoreQuizRepository(firestore);

    return _buildProviders(
      locationService: resolvedLocation,
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
      profileRepository: resolvedProfileRepo,
      classRepository: resolvedClassRepo,
      enrollmentRepository: resolvedEnrollmentRepo,
      attendanceRepository: resolvedAttendanceRepo,
      quizRepository: resolvedQuizRepo,
    );
  }

  /// Offline in-memory provider graph for unit and widget tests without Firebase channels.
  static List<SingleChildWidget> createForTesting({
    MockClassTrackStore? store,
    DevicePermissionsService? permissionsService,
    LocationService? locationService,
    AuthRepository? authRepository,
    UserRepository? userRepository,
    ProfileRepository? profileRepository,
    ClassRepository? classRepository,
    EnrollmentRepository? enrollmentRepository,
    AttendanceRepository? attendanceRepository,
    QuizRepository? quizRepository,
    Duration simulatedLatency = Duration.zero,
  }) {
    final MockClassTrackStore resolvedStore = store ?? MockClassTrackStore();
    final DevicePermissionsService resolvedPermissions =
        permissionsService ?? MockDevicePermissionsService();
    final LocationService resolvedLocation =
        locationService ?? MockLocationService();
    final UserRepository resolvedUserRepo =
        userRepository ?? MockUserRepository(resolvedStore);
    final AuthRepository resolvedAuthRepo =
        authRepository ??
        MockAuthRepository(resolvedStore, simulatedLatency: simulatedLatency);
    final ProfileRepository resolvedProfileRepo =
        profileRepository ??
        MockProfileRepository(
          resolvedStore,
          resolvedAuthRepo,
          resolvedPermissions,
        );
    final ClassRepository resolvedClassRepo =
        classRepository ??
        MockClassRepository(resolvedStore, simulatedLatency: simulatedLatency);
    final EnrollmentRepository resolvedEnrollmentRepo =
        enrollmentRepository ??
        MockEnrollmentRepository(
          resolvedStore,
          simulatedLatency: simulatedLatency,
        );
    final AttendanceRepository resolvedAttendanceRepo =
        attendanceRepository ?? MockAttendanceRepository();
    final QuizRepository resolvedQuizRepo =
        quizRepository ?? MockQuizRepository();

    return _buildProviders(
      locationService: resolvedLocation,
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
      profileRepository: resolvedProfileRepo,
      classRepository: resolvedClassRepo,
      enrollmentRepository: resolvedEnrollmentRepo,
      attendanceRepository: resolvedAttendanceRepo,
      quizRepository: resolvedQuizRepo,
    );
  }

  static List<SingleChildWidget> _buildProviders({
    required LocationService locationService,
    required AuthRepository authRepository,
    required UserRepository userRepository,
    required ProfileRepository profileRepository,
    required ClassRepository classRepository,
    required EnrollmentRepository enrollmentRepository,
    required AttendanceRepository attendanceRepository,
    required QuizRepository quizRepository,
  }) {
    return <SingleChildWidget>[
      Provider<LocationService>.value(value: locationService),
      Provider<AuthRepository>.value(value: authRepository),
      Provider<UserRepository>.value(value: userRepository),
      Provider<ProfileRepository>.value(value: profileRepository),
      Provider<ClassRepository>.value(value: classRepository),
      Provider<EnrollmentRepository>.value(value: enrollmentRepository),
      Provider<AttendanceRepository>.value(value: attendanceRepository),
      Provider<QuizRepository>.value(value: quizRepository),
      ChangeNotifierProvider<AuthenticationViewModel>(
        create: (_) => AuthenticationViewModel(authRepository),
      ),
      ChangeNotifierProvider<ProfileViewModel>(
        create: (_) => ProfileViewModel(profileRepository),
      ),
      ChangeNotifierProvider<TeacherClassesViewModel>(
        create: (_) => TeacherClassesViewModel(classRepository),
      ),
      ChangeNotifierProvider<StudentClassesViewModel>(
        create: (_) => StudentClassesViewModel(
          enrollmentRepository,
          classRepository,
          attendanceRepository,
        ),
      ),
      ChangeNotifierProvider<ClassDetailsViewModel>(
        create: (_) =>
            ClassDetailsViewModel(classRepository, enrollmentRepository),
      ),
      ChangeNotifierProvider<StartSessionViewModel>(
        create: (_) =>
            StartSessionViewModel(attendanceRepository, locationService),
      ),
      ChangeNotifierProvider<LiveDashboardViewModel>(
        create: (_) => LiveDashboardViewModel(
          attendanceRepository,
          enrollmentRepository,
          quizRepository,
        ),
      ),
      ChangeNotifierProvider<QuizEditorViewModel>(
        create: (_) => QuizEditorViewModel(quizRepository),
      ),
      ChangeNotifierProvider<LocationQuizViewModel>(
        create: (_) => LocationQuizViewModel(
          quizRepository,
          attendanceRepository,
          locationService,
        ),
      ),
    ];
  }
}
