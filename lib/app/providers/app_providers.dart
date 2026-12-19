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
import '../../features/attendance/viewmodels/mode_1_punch_in_viewmodel.dart';
import '../../features/attendance/viewmodels/start_session_viewmodel.dart';
import '../../features/authentication/repositories/auth_repository.dart';
import '../../features/authentication/repositories/firebase_auth_repository.dart';
import '../../features/authentication/repositories/mock_auth_repository.dart';
import '../../features/authentication/viewmodels/authentication_viewmodel.dart';
import '../../features/class_details/repositories/enrollment_repository.dart';
import '../../features/class_details/repositories/firestore_enrollment_repository.dart';
import '../../features/class_details/repositories/mock_enrollment_repository.dart';
import '../../features/class_details/viewmodels/class_details_viewmodel.dart';
import '../../features/class_history/viewmodels/student_class_history_viewmodel.dart';
import '../../features/class_history/viewmodels/teacher_class_history_viewmodel.dart';
import '../../features/error_edge_cases/viewmodels/error_edge_case_viewmodel.dart';
import '../../features/ai_question_generation/repositories/firestore_question_generation_repository.dart';
import '../../features/ai_question_generation/repositories/mock_question_generation_repository.dart';
import '../../features/ai_question_generation/repositories/question_generation_repository.dart';
import '../../features/ai_question_generation/viewmodels/question_generation_viewmodel.dart';
import '../../features/profile_identity/repositories/firebase_profile_repository.dart';
import '../../features/profile_identity/repositories/mock_profile_repository.dart';
import '../../features/profile_identity/repositories/profile_repository.dart';
import '../../features/profile_identity/repositories/user_repository.dart';
import '../../features/profile_identity/repositories/firestore_user_repository.dart';
import '../../features/profile_identity/repositories/mock_user_repository.dart';
import '../../features/profile_identity/viewmodels/profile_viewmodel.dart';
import '../../features/qr_scanner/viewmodels/qr_scanner_viewmodel.dart';
import '../../features/quiz/repositories/firestore_quiz_repository.dart';
import '../../features/quiz/repositories/mock_quiz_repository.dart';
import '../../features/quiz/repositories/quiz_repository.dart';
import '../../features/quiz/viewmodels/location_quiz_viewmodel.dart';
import '../../features/quiz/viewmodels/quiz_editor_viewmodel.dart';
import '../../features/quiz/viewmodels/quiz_result_viewmodel.dart';
import '../../features/quiz/viewmodels/submission_review_viewmodel.dart';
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
    QuestionGenerationRepository? questionGenerationRepository,
  }) {
    final FirebaseAuth firebaseAuth = FirebaseAuth.instance;
    final FirebaseFirestore firestore = FirebaseFirestore.instance;

    final DevicePermissionsService resolvedPermissions =
        permissionsService ?? NativeDevicePermissionsService();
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
    final QuestionGenerationRepository resolvedQuestionGenRepo =
        questionGenerationRepository ??
        FirestoreQuestionGenerationRepository(firestore, firebaseAuth);

    return _buildProviders(
      permissionsService: resolvedPermissions,
      locationService: resolvedLocation,
      disposeOwnedLocationService: locationService == null,
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
      profileRepository: resolvedProfileRepo,
      classRepository: resolvedClassRepo,
      enrollmentRepository: resolvedEnrollmentRepo,
      attendanceRepository: resolvedAttendanceRepo,
      quizRepository: resolvedQuizRepo,
      questionGenerationRepository: resolvedQuestionGenRepo,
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
    QuestionGenerationRepository? questionGenerationRepository,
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
        attendanceRepository ?? MockAttendanceRepository(resolvedStore);
    final QuizRepository resolvedQuizRepo =
        quizRepository ?? MockQuizRepository();
    final QuestionGenerationRepository resolvedQuestionGenRepo =
        questionGenerationRepository ??
        MockQuestionGenerationRepository(simulatedLatency: simulatedLatency);

    return _buildProviders(
      permissionsService: resolvedPermissions,
      locationService: resolvedLocation,
      disposeOwnedLocationService: false,
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
      profileRepository: resolvedProfileRepo,
      classRepository: resolvedClassRepo,
      enrollmentRepository: resolvedEnrollmentRepo,
      attendanceRepository: resolvedAttendanceRepo,
      quizRepository: resolvedQuizRepo,
      questionGenerationRepository: resolvedQuestionGenRepo,
    );
  }

  static List<SingleChildWidget> _buildProviders({
    required DevicePermissionsService permissionsService,
    required LocationService locationService,
    required bool disposeOwnedLocationService,
    required AuthRepository authRepository,
    required UserRepository userRepository,
    required ProfileRepository profileRepository,
    required ClassRepository classRepository,
    required EnrollmentRepository enrollmentRepository,
    required AttendanceRepository attendanceRepository,
    required QuizRepository quizRepository,
    required QuestionGenerationRepository questionGenerationRepository,
  }) {
    return <SingleChildWidget>[
      Provider<DevicePermissionsService>.value(value: permissionsService),
      disposeOwnedLocationService
          ? Provider<LocationService>(
              create: (_) => locationService,
              dispose: (_, LocationService service) => service.dispose(),
            )
          : Provider<LocationService>.value(value: locationService),
      Provider<AuthRepository>.value(value: authRepository),
      Provider<UserRepository>.value(value: userRepository),
      Provider<ProfileRepository>.value(value: profileRepository),
      Provider<ClassRepository>.value(value: classRepository),
      Provider<EnrollmentRepository>.value(value: enrollmentRepository),
      Provider<AttendanceRepository>.value(value: attendanceRepository),
      Provider<QuizRepository>.value(value: quizRepository),
      Provider<QuestionGenerationRepository>.value(
        value: questionGenerationRepository,
      ),
      ChangeNotifierProvider<AuthenticationViewModel>(
        create: (_) => AuthenticationViewModel(authRepository),
      ),
      ChangeNotifierProvider<ProfileViewModel>(
        create: (_) => ProfileViewModel(profileRepository),
      ),
      ChangeNotifierProvider<TeacherClassesViewModel>(
        create: (_) => TeacherClassesViewModel(classRepository),
      ),
      ChangeNotifierProvider<ClassDetailsViewModel>(
        create: (_) => ClassDetailsViewModel(
          classRepository,
          enrollmentRepository,
          attendanceRepository,
        ),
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
      ChangeNotifierProvider<QuestionGenerationViewModel>(
        create: (_) =>
            QuestionGenerationViewModel(questionGenerationRepository),
      ),
      ChangeNotifierProvider<SubmissionReviewViewModel>(
        create: (_) => SubmissionReviewViewModel(
          quizRepository,
          attendanceRepository,
        ),
      ),
      ChangeNotifierProvider<QuizResultViewModel>(
        create: (_) => QuizResultViewModel(quizRepository),
      ),
      ChangeNotifierProvider<LocationQuizViewModel>(
        create: (_) => LocationQuizViewModel(
          quizRepository,
          attendanceRepository,
          locationService,
        ),
      ),
      ChangeNotifierProvider<StudentClassesViewModel>(
        create: (_) => StudentClassesViewModel(
          classRepository,
          enrollmentRepository,
          attendanceRepository,
        ),
      ),
      ChangeNotifierProvider<QrScannerViewModel>(
        create: (_) => QrScannerViewModel(
          classRepository,
          enrollmentRepository,
          permissionsService,
        ),
      ),
      ChangeNotifierProvider<Mode1PunchInViewModel>(
        create: (_) => Mode1PunchInViewModel(
          attendanceRepository,
          locationService,
        ),
      ),
      ChangeNotifierProvider<TeacherClassHistoryViewModel>(
        create: (_) => TeacherClassHistoryViewModel(
          attendanceRepository,
          quizRepository,
          enrollmentRepository,
        ),
      ),
      ChangeNotifierProvider<StudentClassHistoryViewModel>(
        create: (_) => StudentClassHistoryViewModel(
          attendanceRepository,
          quizRepository,
        ),
      ),
      ChangeNotifierProvider<ErrorEdgeCaseViewModel>(
        create: (_) =>
            ErrorEdgeCaseViewModel(locationService, permissionsService),
      ),
    ];
  }
}
