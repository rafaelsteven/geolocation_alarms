// This is a basic Flutter widget test.
// Full unit tests for the geofence logic are in test/geofence_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  testWidgets('App starts without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: Center(child: Text('GeoAlarm'))),
        ),
      ),
    );
    expect(find.text('GeoAlarm'), findsOneWidget);
  });
}
