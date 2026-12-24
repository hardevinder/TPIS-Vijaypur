import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:studentapp_new/core/design/theme.dart';
import 'package:studentapp_new/features/custom/support.dart';

void main() {
  http.Response json(Object o) => http.Response(jsonEncode(o), 200,
      headers: const {'content-type': 'application/json'});

  Future<List<http.Request>> open(
      WidgetTester t, Widget page, Object Function(http.Request) answer,
      [Future<void> Function()? then]) async {
    final sent = <http.Request>[];
    await http.runWithClient(() async {
      await t.pumpWidget(
          MaterialApp(theme: buildTheme(Brightness.light), home: page));
      await t.pumpAndSettle();
      await then?.call();
    },
        () => MockClient((q) async {
              sent.add(q);
              return json(answer(q));
            }));
    return sent;
  }

  Map<String, Object> cases(http.Request q) => {
        'categories': ['bullying'],
        'handlers': [],
        'counts': {'open': 1},
        'cases': [
          {
            'id': 3,
            'title': 'Bus stop',
            'case_number': 'SG-2026-000003',
            'reporter_label': 'Anonymous Student',
            'status': 'submitted'
          }
        ]
      };

  testWidgets('a student reads only their own cases', (t) async {
    final sent = await open(t, const GrievancesPage('student'), cases);
    expect(find.text('Bus stop'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
    expect(sent.map((q) => q.url.path),
        ['/student-grievances/meta', '/student-grievances/student/me']);
  });

  testWidgets('staff see the label the server gives an anonymous reporter',
      (t) async {
    final sent = await open(t, const GrievancesPage('principal'), cases);
    expect(find.textContaining('Anonymous Student'), findsOneWidget);
    expect(find.text('Report'), findsNothing);
    expect(sent.map((q) => q.url.path), contains('/student-grievances/cases'));
  });

  testWidgets('joining a club sends one request', (t) async {
    final sent = await open(
        t,
        const ClubsPage('student'),
        (q) => {
              'staff': false,
              'clubs': [
                {'id': 9, 'name': 'Chess', 'join_policy': 'open'}
              ],
              'events': []
            }, () async {
      await t.tap(find.text('Clubs'));
      await t.pumpAndSettle();
      await t.tap(find.text('Join'));
      await t.tap(find.text('Join'), warnIfMissed: false);
      await t.pumpAndSettle();
    });
    expect(sent.where((q) => q.method == 'POST').map((q) => q.url.path),
        ['/student-activities/clubs/9/join']);
  });
}
