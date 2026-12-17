import 'package:classtrack/app/app.dart';
import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/core/services/device_permissions_service.dart';
import 'package:classtrack/core/services/location_service.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/attendance/models/attendance_session.dart';
import 'package:classtrack/features/attendance/models/geo_point_data.dart';
import 'package:classtrack/features/attendance/repositories/mock_attendance_repository.dart';
import 'package:classtrack/features/attendance/viewmodels/mode_1_punch_in_viewmodel.dart';
import 'package:classtrack/features/attendance/views/mode_1_location_punch_in_screen.dart';
import 'package:classtrack/features/authentication/models/auth_user.dart';
import 'package:classtrack/features/profile_identity/models/device_permission_item.dart';
import 'package:classtrack/features/qr_scanner/viewmodels/qr_scanner_viewmodel.dart';
import 'package:classtrack/features/qr_scanner/views/qr_code_scanner_screen.dart';
import 'package:classtrack/features/quiz/models/quiz.dart';
import 'package:classtrack/features/quiz/models/quiz_question.dart';
import 'package:classtrack/features/quiz/repositories/mock_quiz_repository.dart';
import 'package:classtrack/features/quiz/views/location_quiz_screen.dart';
import 'package:classtrack/features/teacher_classes/models/class_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  const AuthUser student = AuthUser(
    uid: 'student_20231408',
    fullName: 'Tariq Mansour',
    role: UserRole.student,
    academicId: '20231408',
    email: 'tariq.mansour@nctu.edu.eg',
  );

  const AuthUser teacher = AuthUser(
    uid: 'teacher_fac_1042',
    fullName: 'Dr. Karim El-Sayed',
    role: UserRole.teacher,
    academicId: 'FAC-1042',
    email: 'karim.elsayed@nctu.edu.eg',
  );

  const ClassSummary cs402Summary = ClassSummary(
    id: 'class_cs402',
    courseCode: 'CS402',
    courseName: 'Mobile Programming II',
    section: 'Section A',
    joinCode: 'CT-8492',
    enrolledCount: 34,
    hasActiveSession: true,
    teacherId: 'teacher_fac_1042',
    teacherName: 'Dr. Karim El-Sayed',
    teacherAcademicId: 'FAC-1042',
  );

  const List<Size> mobileViewports = <Size>[
    Size(360, 800),
    Size(375, 812),
    Size(390, 844),
    Size(430, 932),
  ];

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Screens 08, 09, 10 render without overflow or clipping at ${viewport.width.toInt()}x${viewport.height.toInt()}',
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
        final MockLocationService locationService = MockLocationService();

        final AttendanceSession mode1Session = await attendanceRepo.startSession(
          classId: 'class_cs402',
          teacher: teacher,
          mode: AttendanceSessionMode.locationPunchIn,
          teacherLocation: const GeoPointData(
            latitude: 30.0285,
            longitude: 31.4912,
          ),
          allowedRadius: 50,
          duration: const Duration(seconds: 120),
        );

        await tester.pumpWidget(
          ClassTrackApp(
            providers: AppProviders.createForTesting(
              store: store,
              attendanceRepository: attendanceRepo,
              locationService: locationService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Sign in as Student -> Screen 08 Student Classes Home
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'tariq.mansour@nctu.edu.eg',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
        await tester.tap(find.text('Sign In to ClassTrack'));
        await tester.pumpAndSettle();

        expect(find.text('Enrolled Classes'), findsOneWidget);
        expect(find.text('Tariq Mansour · Student · 20231408'), findsOneWidget);
        expect(find.text('CS402 · Mobile Programming II'), findsOneWidget);
        expect(find.textContaining('SESSION ACTIVE ·'), findsOneWidget);
        expect(find.text('Mode 1 · 50m'), findsOneWidget);
        expect(find.text('Open Session'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);

        // Open Join Class modal -> test keyboard visibility during manual join code entry
        await tester.tap(find.text('Join Class'));
        await tester.pumpAndSettle();
        expect(find.text('Scan Class QR Code'), findsOneWidget);
        expect(find.text('Enter Join Code Manually'), findsOneWidget);

        await tester.tap(find.text('Enter Join Code Manually'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(() => tester.view.resetViewInsets());
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField).last, 'CT-5120');
        await tester.ensureVisible(find.text('Join Class').last);
        await tester.tap(find.text('Join Class').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        tester.view.resetViewInsets();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('IT310 · Embedded Systems'), findsOneWidget);

        // Open Mode 1 Location Punch-In directly from active CS402 session card
        await tester.tap(find.text('Open Session'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(Mode1LocationPunchInScreen), findsOneWidget);
        expect(find.text('ACTIVE'), findsOneWidget);
        expect(find.text('Location'), findsOneWidget);
        expect(find.text('0m away'), findsOneWidget);
        expect(find.text('Allowed Radius'), findsOneWidget);
        expect(find.text('50m'), findsOneWidget);
        expect(find.text('GPS Accuracy'), findsOneWidget);
        expect(find.text('±4m'), findsOneWidget);
        expect(find.text('PUNCH IN'), findsOneWidget);

        await tester.tap(find.text('PUNCH IN'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('ACCEPTED · PRESENT'), findsOneWidget);

        // Also validate Screen 09 responsive layout at same mobile viewport
        await tester.pumpWidget(
          MultiProvider(
            providers: AppProviders.createForTesting(
              store: store,
              attendanceRepository: attendanceRepo,
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: QrCodeScannerScreen(
                args: const QrScannerArgs(student: student),
                scannerViewBuilder: (_, _) =>
                    const Center(child: Text('Live Camera Preview')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Scan Class QR'), findsOneWidget);
        expect(
          find.text('On-device detection via Google ML Kit'),
          findsOneWidget,
        );
        expect(find.text('SCANNING ACTIVE'), findsOneWidget);
        expect(mode1Session.classId, 'class_cs402');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Screen 09 QrCodeScannerScreen toggles flash, detects code via callback, and enrolls student',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      late QrScannerViewModel capturedVm;
      Object? poppedResult;

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(store: store),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Builder(
              builder: (BuildContext context) {
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        poppedResult = await Navigator.of(context).push<Object?>(
                          MaterialPageRoute<Object?>(
                            builder: (_) => QrCodeScannerScreen(
                              args: const QrScannerArgs(student: student),
                              scannerViewBuilder: (BuildContext ctx, QrScannerViewModel vm) {
                                capturedVm = vm;
                                return Center(
                                  child: TextButton(
                                    onPressed: () => vm.handleBarcodeValue(
                                      'https://classtrack.nctu/join?code=CT-3914',
                                    ),
                                    child: const Text('Simulate ML Kit Detect'),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                      child: const Text('Open Scanner'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Scanner'));
      await tester.pumpAndSettle();

      // Toggle torch button
      await tester.tap(find.byTooltip('Toggle flashlight'));
      await tester.pumpAndSettle();
      expect(capturedVm.torchEnabled, isTrue);

      // Simulate on-device ML Kit detection of SE204 (CT-3914)
      await tester.tap(find.text('Simulate ML Kit Detect'));
      await tester.pumpAndSettle();

      expect(find.text('CODE DETECTED'), findsOneWidget);
      expect(find.text('SE204 · Software Engineering'), findsOneWidget);
      expect(find.text('Join Code: CT-3914 · Section A'), findsOneWidget);

      await tester.tap(find.text('Join Class'));
      await tester.pumpAndSettle();

      expect(poppedResult, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Screen 09 QrCodeScannerScreen surfaces permission denied recovery controls',
    (WidgetTester tester) async {
      final MockDevicePermissionsService deniedPerms =
          MockDevicePermissionsService(
            cameraStatus: DevicePermissionStatus.denied,
          );
      // Keep denied on auto-request by using a non-granting fake
      final _NeverGrantingCameraService neverGrant =
          _NeverGrantingCameraService();

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            permissionsService: neverGrant,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: QrCodeScannerScreen(
              args: const QrScannerArgs(student: student),
              scannerViewBuilder: (_, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CAMERA REQUIRED'), findsOneWidget);
      expect(find.text('Camera Permission Denied'), findsOneWidget);
      expect(find.text('Open Settings'), findsOneWidget);
      expect(find.text('Allow Camera'), findsOneWidget);

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      expect(neverGrant.settingsOpened, isTrue);
      expect(deniedPerms, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Screen 10 Mode 1 validates rejection outside radius, countdown expiry, alreadyRecorded, and GPS off',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final MockLocationService outsideLocation = MockLocationService(
        initialReading: LocationReading(
          coordinates: const GeoPointData(
            latitude: 30.0305, // ~222m north
            longitude: 31.4912,
          ),
          accuracyMeters: 7.0,
          capturedAt: DateTime.utc(2026, 12, 16),
        ),
      );

      final AttendanceSession liveSession = await attendanceRepo.startSession(
        classId: cs402Summary.id,
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            locationService: outsideLocation,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Mode1LocationPunchInScreen(
              key: const ValueKey<String>('reopened'),
              args: Mode1PunchInArgs(
                classSummary: cs402Summary,
                session: liveSession,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('PUNCH IN'), findsOneWidget);
      expect(find.textContaining('m away'), findsOneWidget);

      // Tap PUNCH IN outside radius -> Outside allowed area + rejected state
      await tester.tap(find.text('PUNCH IN'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('OUTSIDE ALLOWED AREA'), findsOneWidget);
      expect(find.textContaining('Outside allowed area'), findsOneWidget);

      // Re-open the same session -> ALREADY RECORDED
      await tester.pumpWidget(
        MultiProvider(
          key: const ValueKey<String>('reopened_provider'),
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            locationService: outsideLocation,
          ),
          child: MaterialApp(
            key: const ValueKey<String>('reopened_app'),
            theme: AppTheme.darkTheme,
            home: Mode1LocationPunchInScreen(
              key: const ValueKey<String>('reopened'),
              args: Mode1PunchInArgs(
                classSummary: cs402Summary,
                session: liveSession,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('ALREADY RECORDED'), findsOneWidget);

      // Expired session -> EXPIRED pill & SESSION EXPIRED button
      final AttendanceSession expiredSession = AttendanceSession(
        sessionId: 'sess_expired_test',
        classId: cs402Summary.id,
        teacherId: teacher.uid,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        startTime: DateTime.now().subtract(const Duration(minutes: 3)),
        expiryTime: DateTime.now().subtract(const Duration(seconds: 5)),
        status: AttendanceSessionStatus.expired,
      );
      await tester.pumpWidget(
        MultiProvider(
          key: const ValueKey<String>('expired_provider'),
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            locationService: MockLocationService(),
          ),
          child: MaterialApp(
            key: const ValueKey<String>('expired_app'),
            theme: AppTheme.darkTheme,
            home: Mode1LocationPunchInScreen(
              key: const ValueKey<String>('expired'),
              args: Mode1PunchInArgs(
                classSummary: cs402Summary,
                session: expiredSession,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('EXPIRED'), findsOneWidget);
      expect(find.text('SESSION EXPIRED'), findsOneWidget);

      // GPS disabled -> shows Enable GPS recovery action
      final AttendanceSession activeForGps = await attendanceRepo.startSession(
        classId: cs402Summary.id,
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
      );
      await tester.pumpWidget(
        MultiProvider(
          key: const ValueKey<String>('gps_off_provider'),
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            locationService: MockLocationService(
              nextError: const LocationException(
                LocationErrorType.serviceDisabled,
                'Location services are turned off. Enable GPS.',
              ),
            ),
          ),
          child: MaterialApp(
            key: const ValueKey<String>('gps_off_app'),
            theme: AppTheme.darkTheme,
            home: Mode1LocationPunchInScreen(
              key: const ValueKey<String>('gps_off'),
              args: Mode1PunchInArgs(
                classSummary: cs402Summary,
                session: activeForGps,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Enable GPS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Screen 08 routes Mode 2 location-restricted quiz session to LocationQuizScreen',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final MockQuizRepository quizRepo = MockQuizRepository();
      final Quiz savedQuiz = await quizRepo.createQuizWithQuestions(
        quiz: const Quiz(
          quizId: 'quiz_mode2_test',
          sessionId: '',
          classId: 'class_cs402',
          teacherId: 'teacher_fac_1042',
          title: 'Sprint 2 Pop Quiz',
          description: 'Answer within 2 minutes.',
          questionCount: 1,
          totalMarks: 2,
          passingScorePercent: 50,
        ),
        questions: const <QuizQuestion>[
          QuizQuestion(
            questionId: 'q1',
            order: 0,
            type: QuizQuestionType.trueFalse,
            prompt: 'Flutter uses a single widget tree for Android and iOS?',
            options: <String>['True', 'False'],
            correctOptionIndices: <int>[0],
            points: 2,
          ),
        ],
      );

      await attendanceRepo.startSession(
        classId: 'class_cs402',
        teacher: teacher,
        mode: AttendanceSessionMode.locationRestrictedQuiz,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 50,
        duration: const Duration(seconds: 120),
        quizId: savedQuiz.quizId,
      );

      await tester.pumpWidget(
        ClassTrackApp(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            quizRepository: quizRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'tariq.mansour@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
      await tester.tap(find.text('Sign In to ClassTrack'));
      await tester.pumpAndSettle();

      expect(find.text('Mode 2 · 50m'), findsOneWidget);
      await tester.tap(find.text('Open Session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LocationQuizScreen), findsOneWidget);
      expect(find.text('CS402 · Sprint 2 Pop Quiz'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Screen 10 clears distance, shows disabled GPS banner, blocks punch-in on live GPS off, and recovers on GPS on',
    (WidgetTester tester) async {
      final MockClassTrackStore store = MockClassTrackStore();
      final MockAttendanceRepository attendanceRepo =
          MockAttendanceRepository(store);
      final MockLocationService locationService = MockLocationService();
      final AttendanceSession activeSession = await attendanceRepo.startSession(
        classId: cs402Summary.id,
        teacher: teacher,
        mode: AttendanceSessionMode.locationPunchIn,
        teacherLocation: const GeoPointData(
          latitude: 30.0285,
          longitude: 31.4912,
        ),
        allowedRadius: 25,
        duration: const Duration(seconds: 120),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: AppProviders.createForTesting(
            store: store,
            attendanceRepository: attendanceRepo,
            locationService: locationService,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Mode1LocationPunchInScreen(
              args: Mode1PunchInArgs(
                classSummary: cs402Summary,
                session: activeSession,
                student: student,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('0m away'), findsOneWidget);

      // GPS toggled off mid-screen -> clears cached distance and disables punch-in
      locationService.emitServiceStatus(false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Unavailable'), findsOneWidget);
      expect(
        find.text(LocationService.serviceDisabledMessage),
        findsOneWidget,
      );
      final ElevatedButton punchBtnOff = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'PUNCH IN'),
      );
      expect(punchBtnOff.onPressed, isNull);

      // GPS toggled back on -> automatically reacquires coordinates & re-enables punch-in
      locationService.emitServiceStatus(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('0m away'), findsOneWidget);
      expect(
        find.text(LocationService.serviceDisabledMessage),
        findsNothing,
      );
      final ElevatedButton punchBtnOn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'PUNCH IN'),
      );
      expect(punchBtnOn.onPressed, isNotNull);

      // Disposing screen cleans up listeners cleanly
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(locationService.hasServiceStatusListeners, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}

class _NeverGrantingCameraService implements DevicePermissionsService {
  bool settingsOpened = false;

  @override
  Future<List<DevicePermissionItem>> getPermissions() async {
    return const <DevicePermissionItem>[
      DevicePermissionItem(
        type: DevicePermissionType.location,
        title: 'Location Services',
        subtitle: 'Required for GPS attendance',
        status: DevicePermissionStatus.granted,
      ),
      DevicePermissionItem(
        type: DevicePermissionType.camera,
        title: 'Camera Access',
        subtitle: 'Used for class QR scanning',
        status: DevicePermissionStatus.denied,
      ),
    ];
  }

  @override
  Future<DevicePermissionItem> requestPermission(
    DevicePermissionType type,
  ) async {
    final List<DevicePermissionItem> list = await getPermissions();
    return list.firstWhere((DevicePermissionItem e) => e.type == type);
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened = true;
    return true;
  }
}
