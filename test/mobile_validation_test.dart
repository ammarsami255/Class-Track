import 'package:classtrack/app/app.dart';
import 'package:classtrack/app/providers/app_providers.dart';
import 'package:classtrack/core/services/mock_classtrack_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

Widget _buildTestApp({MockClassTrackStore? store}) {
  return ClassTrackApp(
    providers: AppProviders.createForTesting(store: store),
  );
}

void main() {
  const List<Size> mobileViewports = <Size>[
    Size(360, 800),
    Size(375, 812),
    Size(390, 844),
    Size(430, 932),
  ];

  for (final Size viewport in mobileViewports) {
    testWidgets(
      'Responsive validation across all 4 features at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_buildTestApp());
        await tester.pumpAndSettle();

        // 1. Authentication Sign In -> switch to Sign Up -> test keyboard insets
        await tester.tap(find.text('Sign Up'));
        await tester.pumpAndSettle();
        expect(find.text('Full Name'), findsOneWidget);
        expect(find.text('Student ID'), findsOneWidget);

        // Simulate open mobile soft keyboard (300px bottom inset)
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(() => tester.view.resetViewInsets());
        await tester.pumpAndSettle();

        // Ensure submit button stays reachable by scrolling
        await tester.ensureVisible(find.text('Create Account'));
        await tester.pumpAndSettle();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        // Switch back to Sign In and verify role switch preserves layout
        await tester.tap(find.text('Sign In'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Teacher'));
        await tester.pumpAndSettle();

        // Sign in as Teacher
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'karim.elsayed@nctu.edu.eg',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
        await tester.tap(find.text('Sign In to ClassTrack'));
        await tester.pumpAndSettle();

        // 3. Teacher Classes Home
        expect(find.text('My Classes'), findsOneWidget);
        expect(find.text('CS402 · Mobile Programming II'), findsOneWidget);
        expect(find.text('SESSION ACTIVE · 01:18'), findsOneWidget);

        // Open Create Class Dialog and check keyboard safety
        await tester.tap(find.text('Create Class'));
        await tester.pumpAndSettle();
        expect(find.text('A join code and QR code will be generated.'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Switch to Profile tab
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('NCTU Academic ID'), findsOneWidget);
        expect(find.text('Dr. Karim El-Sayed'), findsNWidgets(2));
        expect(find.text('FAC-1042'), findsOneWidget);
        expect(find.text('GRANTED'), findsNWidgets(2));

        // Switch back to Classes tab and open Class Details
        await tester.tap(find.text('Classes'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('CS402 · Mobile Programming II'));
        await tester.pumpAndSettle();

        // 4. Class Details
        expect(find.text('CT-8492'), findsOneWidget);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.text('Tariq Mansour'), findsOneWidget);
        expect(find.text('Launch Session'), findsOneWidget);

        // Ensure zero overflow/rendering exceptions occurred
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'End-to-end Student Sign Up -> Profile Identity -> Sign Out -> Teacher Class Creation & Details flow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_buildTestApp());
      await tester.pumpAndSettle();

      // Switch to Sign Up as Student and verify form validation
      await tester.tap(find.text('Sign Up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your full name.'), findsOneWidget);

      // Register custom student (verifies dynamic identity, not hardcoded)
      await tester.enterText(find.byType(TextFormField).at(0), 'Mariam Nabil');
      await tester.enterText(find.byType(TextFormField).at(1), '20241877');
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'mariam.nabil@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(3), 'pass2026');

      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      // Lands on Student Classes Home (with Profile tab accessible in bottom nav)
      expect(find.text('Enrolled Classes'), findsOneWidget);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      // Lands on Profile & Identity showing custom student info
      expect(find.text('Profile'), findsWidgets);
      expect(find.text('Mariam Nabil'), findsNWidgets(2));
      expect(find.text('Student · 20241877'), findsOneWidget);
      expect(find.text('MN'), findsOneWidget);

      // Sign Out back to Authentication
      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();

      expect(find.text('Sign In to ClassTrack'), findsOneWidget);

      // Sign in as Teacher
      await tester.tap(find.text('Teacher'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'karim.elsayed@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
      await tester.tap(find.text('Sign In to ClassTrack'));
      await tester.pumpAndSettle();

      // Create a new class
      await tester.tap(find.text('Create Class'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'AI405');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Machine Learning',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'Section C');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(find.text('AI405 · Machine Learning'), findsOneWidget);

      // Open CS402 Class Details and test Copy + Projector + Back navigation
      await tester.tap(find.text('CS402 · Mobile Programming II'));
      await tester.pumpAndSettle();

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall methodCall,
          ) async {
            if (methodCall.method == 'Clipboard.setData') {
              copiedText = (methodCall.arguments as Map<dynamic, dynamic>)['text']
                  as String?;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.tap(find.text('Copy'));
      await tester.pump();
      expect(copiedText, 'CT-8492');
      expect(find.text('Copied'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1600));
      expect(find.text('Copy'), findsOneWidget);

      await tester.tap(find.text('Projector'));
      await tester.pumpAndSettle();
      expect(find.text('Projector Mode · Section A'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Back to Teacher Classes Home
      await tester.tap(find.text('Classes'));
      await tester.pumpAndSettle();
      expect(find.text('My Classes'), findsOneWidget);
    },
  );

  testWidgets(
    'Rejects Teacher email when Student role is selected on Sign In',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ClassTrackApp(providers: AppProviders.createForTesting()),
      );
      await tester.pumpAndSettle();

      // Default role is Student; enter seeded Teacher email
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'karim.elsayed@nctu.edu.eg',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'nctu2026');
      await tester.tap(find.text('Sign In to ClassTrack'));
      await tester.pumpAndSettle();

      // Must stay on Sign In screen with clear role-email mismatch error
      expect(find.text('Sign In to ClassTrack'), findsOneWidget);
      expect(find.text('My Classes'), findsNothing);
      expect(
        find.text(
          'Incorrect email for student sign-in. This account is registered as a teacher.',
        ),
        findsOneWidget,
      );
    },
  );
}
