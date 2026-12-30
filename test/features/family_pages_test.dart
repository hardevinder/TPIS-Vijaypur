// The pages families use every day, with realistic (invented) data.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studentapp_new/core/design/theme.dart';
import 'package:studentapp_new/core/session/session_vault.dart';
import 'package:studentapp_new/screens/common/student_teacher_academic_calendar_screen.dart';
import 'package:studentapp_new/screens/dashboard_screen.dart';
import 'package:studentapp_new/screens/leave_page.dart';
import 'package:studentapp_new/screens/library_screen.dart';
import 'package:studentapp_new/screens/online_classes_screen.dart';
import 'package:studentapp_new/screens/student/student_date_sheet_screen.dart';
import 'package:studentapp_new/screens/student/student_exam_seat_screen.dart';
import 'package:studentapp_new/screens/student/student_leadership_screen.dart';
import 'package:studentapp_new/screens/student_assignments_screen.dart';
import 'package:studentapp_new/screens/student_attendance_screen.dart';
import 'package:studentapp_new/screens/student_circulars_screen.dart';
import 'package:studentapp_new/screens/student_diary_screen.dart';
import 'package:studentapp_new/screens/student_fee_screen.dart';
import 'package:studentapp_new/screens/student_lesson_plans_screen.dart';
import 'package:studentapp_new/screens/student_messages_screen.dart';
import 'package:studentapp_new/screens/student_timetable_screen.dart';

/// "@+3" in the fixture is a date three days from today, "@@+3" a timestamp.
final Map<String, dynamic> _fixture = jsonDecode(
    File('test/fixtures/family.json')
        .readAsStringSync()
        .replaceAllMapped(RegExp(r'"@(@?)([+-]\d+)"'), (m) {
  final d = DateTime.now().add(Duration(days: int.parse(m[2]!)));
  return m[1]!.isEmpty
      ? '"${DateFormat('yyyy-MM-dd').format(d)}"'
      : '"${d.toUtc().toIso8601String()}"';
}));

http.Response _answer(http.Request q) {
  final body = _fixture['${q.method} ${Uri.decodeComponent(q.url.path)}'];
  return body == null
      ? http.Response('{"message":"Not found"}', 404)
      : http.Response(jsonEncode(body), 200,
          headers: const {'content-type': 'application/json; charset=utf-8'});
}

final _pages = <String, Widget Function()>{
  'attendance': () => const StudentAttendanceScreen(),
  'leave': () => const LeavePage(),
  'timetable': () => const StudentTimetableScreen(),
  'diary': () => const StudentDiaryScreen(),
  'circulars': () => const StudentCircularsScreen(),
  'assignments': () => const StudentAssignmentsScreen(),
  'date sheet': () => const StudentDateSheetScreen(),
  'exam seat': () => const StudentExamSeatScreen(),
  'calendar': () => const StudentTeacherAcademicCalendarScreen(),
  'fees': () => const StudentFeeScreen(),
  'dashboard': () => const DashboardScreen(),
  'messages': () => const StudentMessagesScreen(),
  'conversation': () => const StudentMessageThreadScreen(threadId: 51),
  'lesson plans': () => const StudentLessonPlansScreen(),
  'library': () => const LibraryScreen.student(),
  'online classes': () => const OnlineClassesScreen(),
  'leadership': () => const StudentLeadershipScreen(),
};

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  void signIn({String active = 'T/101'}) {
    SharedPreferences.setMockInitialValues({
      'username': 'T/101',
      'activeRole': 'student',
      'roles': '["student"]',
      'activeStudentAdmission': active,
      'selectedStudentAdmissionNumber': active,
      'family': jsonEncode(_fixture['POST /users/login']['family']),
    });
  }

  setUp(() {
    signIn();
    FlutterSecureStorage.setMockInitialValues({});
    SessionVault.debugSetToken('test-token');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => '/tmp');
  });

  Widget app(Widget page,
          {double font = 1, Brightness? brightness}) =>
      MaterialApp(
          theme: buildTheme(brightness ?? Brightness.light),
          builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(font)),
              child: child!),
          home: page);

  for (final (name, size, font) in const [
    ('small phone, large text', Size(320, 640), 1.6),
    ('phone', Size(412, 915), 1.0),
    ('tablet', Size(1100, 800), 1.0)
  ]) {
    for (final p in _pages.entries) {
      testWidgets('${p.key} fits on a $name', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await http.runWithClient(() async {
          await t.pumpWidget(app(p.value(), font: font));
          await _settle(t);
          expect(find.text('Could not load this'), findsNothing);
          // Lists build lazily; scroll so that every card is laid out.
          for (var i = 0; i < 12; i++) {
            await t.drag(find.byType(Scrollable).first, const Offset(0, -500),
                warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 100));
          }
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 30));
        }, () => MockClient((q) async => _answer(q)));
      });
    }
  }

  group('diary acknowledgement', () {
    Future<List<String>> open(WidgetTester t, String title) async {
      final posts = <String>[];
      await http.runWithClient(() async {
        await t.pumpWidget(app(const StudentDiaryScreen()));
        await _settle(t);
        await t.tap(find.text(title));
        await _settle(t);
      },
          () => MockClient((q) async {
                if (q.method == 'POST') posts.add(q.url.path);
                return _answer(q);
              }));
      return posts;
    }

    testWidgets('is sent when the student opens a note', (t) async {
      expect(await open(t, 'Fractions: exercise 7.2'), ['/diaries/31/ack']);
    });

    // The server would file it under the signed-in student.
    testWidgets('is not sent for a sibling', (t) async {
      signIn(active: 'T/102');
      expect(await open(t, 'Sibling homework'), isEmpty);
    });
  });

  group('fees', () {
    testWidgets('totals and pay button agree', (t) async {
      t.view.physicalSize = const Size(500, 3000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await http.runWithClient(() async {
        await t.pumpWidget(app(const StudentFeeScreen()));
        await _settle(t);
        // 5,000 + 13,500 fees, 150 fine, 1,500 transport, 800 previous.
        expect(find.text('₹20,950'), findsWidgets);
        await t.tap(find.text('July to September'));
        await _settle(t);
        // This fee 6,650 and the previous balance; later fees are not included.
        expect(find.text('Pay ₹7,450'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      }, () => MockClient((q) async => _answer(q)));
    });

    testWidgets('a late answer never shows under another child', (t) async {
      final slow = Completer<void>();
      var asked = 0;
      await http.runWithClient(() async {
        await t.pumpWidget(app(const StudentFeeScreen()));
        await _settle(t);
        // Refresh the first child, then switch before the answer arrives.
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pump();
        await t.tap(find.textContaining('Test Student Two').first);
        await _settle(t);
        slow.complete();
        await _settle(t);
        expect(asked, 2, reason: 'the refresh was in flight');
        // Second child: 10,000 + 27,000 + 150 + 1,500 + 800.
        expect(find.text('₹39,450'), findsWidgets);
        expect(find.text('₹20,950'), findsNothing);
        await t.pumpWidget(const SizedBox());
      },
          () => MockClient((q) async {
                if (q.url.path.endsWith('/admission/T-101/fees') &&
                    ++asked == 2) {
                  await slow.future;
                }
                return _answer(q);
              }));
    });

    testWidgets('a failed load is not shown as nothing due', (t) async {
      await http.runWithClient(() async {
        await t.pumpWidget(app(const StudentFeeScreen()));
        await _settle(t);
        expect(find.text('Could not load this'), findsOneWidget);
        expect(find.text('Nothing due'), findsNothing);
        await t.pumpWidget(const SizedBox());
      }, () => MockClient((_) async => http.Response('{}', 500)));
    });

    for (final fails in [false, true]) {
      testWidgets(
          fails
              ? 'the dashboard never says "No dues" after a failed load'
              : 'the dashboard shows what is due', (t) async {
        await http.runWithClient(() async {
          await t.pumpWidget(app(const DashboardScreen()));
          await _settle(t);
          expect(find.text('No dues'), findsNothing);
          expect(find.text('View fees'), fails ? findsOneWidget : findsNothing);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 6));
        },
            () => MockClient((q) async => fails && q.url.path.endsWith('/fees')
                ? http.Response('{}', 503)
                : _answer(q)));
      });
    }

    for (final route in ['/students/me', '/StudentsApp/me', null]) {
      final own = route != null;
      testWidgets(
          own
              ? 'the dashboard reads parents from $route'
              : 'the dashboard says so when the profile is refused', (t) async {
        await http.runWithClient(() async {
          await t.pumpWidget(app(const DashboardScreen()));
          await _settle(t);
          expect(find.textContaining('Test Student One'), findsWidgets);
          expect(find.textContaining('Test Father'),
              own ? findsWidgets : findsNothing);
          expect(find.textContaining('Could not load the parents'),
              own ? findsNothing : findsOneWidget);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 6));
        },
            () => MockClient((q) async {
                  if (q.url.path == route) {
                    // The two routes answer in different shapes.
                    final student = {
                      'id': 11,
                      'name': 'Test Student One',
                      'admission_number': 'T/101',
                      'class': 'V',
                      'section': 'A',
                      'father_name': 'Test Father',
                      'mother_name': 'Test Mother',
                    };
                    return http.Response(
                        jsonEncode(route == '/students/me'
                            ? {'student': student}
                            : student),
                        200);
                  }
                  return q.url.path.startsWith('/students/') ||
                          q.url.path == '/StudentsApp/me'
                      ? http.Response('{}', 403)
                      : _answer(q);
                }));
      });
    }
  });

  testWidgets(
      'a sibling\'s dashboard never shows the signed-in student\'s work',
      (t) async {
    signIn(active: 'T/102');
    final asked = <String>[];
    await http.runWithClient(() async {
      await t.pumpWidget(app(const DashboardScreen()));
      await _settle(t);
      expect(find.text('Test Student Two'), findsWidgets);
      expect(find.text('Attendance this month'), findsNothing);
      expect(find.text('Assignments to do'), findsNothing);
      expect(find.textContaining('shown only for the student who'),
          findsOneWidget);
      expect(asked, isNot(contains('/attendance/student/me')));
      expect(asked, isNot(contains('/student-assignments/student')));
      expect(
          asked,
          contains(
              '/period-class-teacher-subject/timetable/by-admission/T-102'));
      await t.pumpWidget(const SizedBox());
    },
        () => MockClient((q) async {
              asked.add(q.url.path);
              return _answer(q);
            }));
  });

  group('messages', () {
    testWidgets('open the conversation a notification points to', (t) async {
      await http.runWithClient(() async {
        await t.pumpWidget(app(const StudentMessagesScreen(openThreadId: 51)));
        await _settle(t);
        expect(find.textContaining('may be your own choice'), findsOneWidget);
      }, () => MockClient((q) async => _answer(q)));
    });

    for (final fails in [false, true]) {
      testWidgets(
          fails
              ? 'keep the text when a reply is not sent'
              : 'send a reply for the chosen child', (t) async {
        signIn(active: 'T/102');
        Object? sent;
        await http.runWithClient(() async {
          await t
              .pumpWidget(app(const StudentMessageThreadScreen(threadId: 51)));
          await _settle(t);
          await t.enterText(find.byType(TextField), 'Thank you');
          await t.pump();
          await t.tap(find.byTooltip('Send'));
          await _settle(t);
          expect(sent, {'body': 'Thank you', 'admissionNumber': 'T/102'});
          expect(t.widget<TextField>(find.byType(TextField)).controller!.text,
              fails ? 'Thank you' : '');
          await t.pump(const Duration(seconds: 6));
        },
            () => MockClient((q) async {
                  if (q.method != 'POST') return _answer(q);
                  sent = jsonDecode(q.body);
                  return fails ? http.Response('{}', 500) : _answer(q);
                }));
      });
    }
  });

  testWidgets('a book due today is not overdue', (t) async {
    await http.runWithClient(() async {
      await t.pumpWidget(app(const LibraryScreen.student()));
      await _settle(t);
      expect(find.text('2 books with you'), findsOneWidget);
      expect(find.text('1 overdue'), findsOneWidget);
    }, () => MockClient((q) async => _answer(q)));
  });

  testWidgets('a lesson plan opens its test with the answers', (t) async {
    t.view.physicalSize = const Size(500, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(app(const StudentLessonPlansScreen()));
      await _settle(t);
      await t.tap(find.textContaining('Adding unlike fractions'));
      await _settle(t);
      await t.tap(find.text('Fractions quiz'));
      await _settle(t);
      expect(find.textContaining('What is 1/2 + 1/4?'), findsOneWidget);
      expect(
          find.byWidgetPredicate(
              (w) => w is Icon && w.semanticLabel == 'Correct answer'),
          findsOneWidget);
      expect(find.textContaining('parts of the same size'), findsOneWidget);
    }, () => MockClient((q) async => _answer(q)));
  });

  testWidgets('teachers can schedule and manage online classes', (t) async {
    SharedPreferences.setMockInitialValues({'activeRole': 'teacher'});
    await http.runWithClient(() async {
      await t.pumpWidget(app(const OnlineClassesScreen()));
      await _settle(t);
      expect(find.text('Zoom is connected'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);
    }, () => MockClient((q) async => _answer(q)));
  });
}
