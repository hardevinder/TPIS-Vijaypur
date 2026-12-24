import 'package:flutter_test/flutter_test.dart';
import 'package:studentapp_new/features/chat/chat_page.dart';
import 'package:studentapp_new/features/custom/admin_tools.dart';
import 'package:studentapp_new/features/custom/admissions.dart';
import 'package:studentapp_new/features/custom/entries.dart';
import 'package:studentapp_new/features/custom/finance.dart';
import 'package:studentapp_new/features/custom/insight.dart';
import 'package:studentapp_new/features/custom/staff_ops.dart';

void main() {
  group('employee attendance', () {
    final staff = [
      {'id': 1, 'status': 'enabled', 'joining_date': '2025-01-01'},
      {'id': 2, 'status': 'disabled', 'joining_date': '2025-01-01'},
      {'id': 3, 'status': 'enabled', 'joining_date': '2026-06-01T00:00:00Z'},
    ];
    test('leaves out disabled and not yet joined employees', () {
      expect(
          EmployeeAttendanceRules.eligible(staff, '2026-05-31', '')
              .map((e) => e['id']),
          [1]);
      expect(
          EmployeeAttendanceRules.eligible(staff, '2026-06-01', '')
              .map((e) => e['id']),
          [1, 3]);
    });
    test('drops times for absence and skips unmarked employees', () {
      final body = EmployeeAttendanceRules.payload('2026-06-01', {
        '1': {'status': 'Medical-Leave', 'in_time': '09:00'},
        '2': {'status': 'present', 'in_time': '09:00', 'out_time': ''},
        '3': {'status': ''},
      });
      final rows = body['attendances'] as List;
      expect(rows, hasLength(2));
      expect(rows[0]['status'], 'medical_leave');
      expect(rows[0]['in_time'], isNull);
      expect(rows[1]['in_time'], '09:00');
      expect(rows[1]['out_time'], isNull);
    });
  });

  group('report card attendance', () {
    test('accepts blank and valid rows', () {
      expect(attendanceProblem({}, 1), isNull);
      expect(
          attendanceProblem(
              {'total': '100', 'present': '99.5', 'max': '100'}, 1),
          isNull);
    });
    test('refuses more present days than total', () {
      expect(attendanceProblem({'total': '10', 'present': '11'}, 1), isNotNull);
      expect(attendanceProblem({'present': '5'}, 2), contains('term 2'));
    });
  });

  test('a promoted student needs a target class', () {
    final s = [
      {'id': 7}
    ];
    expect(
        promotionPayload(s, {
          '7': {'status': 'PROMOTED', 'to': ''}
        }, const {}),
        isNull);
    final held = promotionPayload(s, {
      '7': {'status': 'NOT_PROMOTED', 'to': '9'}
    }, const {
      'session_id': 1
    })!;
    expect(held.single['promoted_to_class_id'], isNull);
    expect(held.single['session_id'], 1);
  });

  test('transport receipts contain only heads with an amount', () {
    final t = transportTransactions({
      'student_id': 5,
      'admission_number': 'A1',
      'heads': [
        {'fee_heading_id': 1},
        {'fee_heading_id': 2}
      ]
    }, {
      '1': 0,
      '2': 750
    }, 3);
    expect(t.single['Fee_Head'], 2);
    expect(t.single['VanFee'], 750);
    expect(t.single['Fee_Recieved'], 0);
  });

  group('collection outlook matches the web portal', () {
    final payload = {
      'tillDate': '2026-06-30',
      'students': [
        {
          'studentId': 1,
          'name': 'B',
          'admissionNumber': 'A1',
          'className': 'V',
          'totalDueTillDate': 500,
          'totalDueAllTime': 900,
          'heads': [
            {'remaining': 300, 'fine': 20, 'dueDate': '2026-06-30'},
            {'remaining': 400, 'dueDate': '2026-07-10'},
            {'remaining': 200, 'isTransport': true, 'dueDate': '2026-05-01'},
          ]
        }
      ],
      'receipts': [
        {'Student_ID': 1, 'Fee_Recieved': 1000, 'VanFee': 150},
        {'AdmissionNumber': 'A1', 'Fee_Recieved': '10.50'},
        {'AdmissionNumber': 'GONE', 'Fee_Recieved': 5},
      ]
    };
    test('all fees use the server totals', () {
      final r = CollectionOutlook.rows(payload)
          .firstWhere((r) => r['admissionNumber'] == 'A1');
      expect(r['received'], 1160.5);
      expect(r['pending'], 500);
      expect(r['expected'], 2060.5);
      expect(r['tillTotal'], 1660.5);
    });
    test('one fee type is summed from its heads', () {
      final a = CollectionOutlook.rows(payload, 'academic')
          .firstWhere((r) => r['admissionNumber'] == 'A1');
      expect(a['pending'], 320);
      expect(a['sessionPending'], 720);
      expect(a['received'], 1010.5);
      final v = CollectionOutlook.rows(payload, 'van')
          .firstWhere((r) => r['admissionNumber'] == 'A1');
      expect(v['pending'], 200);
      expect(v['received'], 150);
    });
    test('receipts of unknown students are kept', () {
      expect(CollectionOutlook.rows(payload), hasLength(2));
      expect(
          CollectionOutlook.total(CollectionOutlook.rows(payload), 'received'),
          1165.5);
    });
  });

  group('access control', () {
    test('a role sends only what changed', () {
      final d = AccessDraft(false, {}, {'a': 'grant', 'b': 'grant'});
      d.next.remove('a');
      d.next['c'] = 'grant';
      expect(d.body('why'), {
        'grant': ['c'],
        'revoke': ['a'],
        'reason': 'why'
      });
    });
    test('a person can lose what the role gives', () {
      final d = AccessDraft(true, {'a'}, {'b': 'grant'});
      expect(d.allowed('a'), isTrue);
      d.next['a'] = 'deny';
      d.next.remove('b');
      expect(d.allowed('a'), isFalse);
      expect(d.body('x')['changes'], [
        {'permission': 'a', 'effect': 'deny'},
        {'permission': 'b', 'effect': 'inherit'}
      ]);
    });
  });

  group('admission questions', () {
    test('the answer follows its text when blank options are dropped', () {
      final q = AssessmentQuestion(
          question: 'Capital?', options: ['', 'Delhi', '', 'Pune'], correct: 3);
      expect(q.problem, isNull);
      final j = q.toJson(1);
      expect(j['options'], ['Delhi', 'Pune']);
      expect(j['correctIndex'], 1);
      expect(j['answerKey'], 'Pune');
    });
    test('incomplete questions are refused', () {
      expect(AssessmentQuestion().problem, isNotNull);
      expect(
          AssessmentQuestion(question: 'x', options: ['a', ''], correct: 0)
              .problem,
          isNotNull);
      expect(
          AssessmentQuestion(question: 'x', type: 'SHORT', marks: '0').problem,
          isNotNull);
    });
    test('reads AI answers given as text', () {
      final q = AssessmentQuestion.from({
        'type': 'mcq',
        'question': 'Q',
        'options': ['1', '2'],
        'answer': '2'
      });
      expect(q.correct, 1);
    });
  });

  group('chat messages', () {
    test('the server copy replaces the unsent one', () {
      final list = <Map<String, dynamic>>[
        {'id': 4, 'body': 'old'},
        {'id': 0, 'clientNonce': 'n', 'body': 'hi', 'own': true}
      ];
      mergeMessage(list, {'id': 5, 'clientNonce': 'n', 'body': 'hi'});
      expect(list, hasLength(2));
      expect(list.last['id'], 5);
      expect(list.last['own'], isTrue);
      mergeMessage(list, {'id': 5, 'body': 'hi', 'editedAt': 'x'});
      expect(list, hasLength(2));
    });
    test('missed messages are put in order, unsent last', () {
      final list = <Map<String, dynamic>>[
        {'id': 9},
        {'id': 0, 'clientNonce': 'n'}
      ];
      mergeMessage(list, {'id': 7});
      expect(list.map((m) => m['id']), [7, 9, 0]);
    });
  });
}
