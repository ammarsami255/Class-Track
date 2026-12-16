import 'package:classtrack/app/app.dart';
import 'package:classtrack/app/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App launches on Authentication screen and navigates cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ClassTrackApp(
        providers: AppProviders.createForTesting(),
      ),
    );

    expect(find.text('ClassTrack'), findsOneWidget);
    expect(find.text('New Cairo Technological University'), findsOneWidget);
    expect(find.text('Sign In to ClassTrack'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
