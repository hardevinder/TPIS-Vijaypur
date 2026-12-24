/// Pure mapping from a push payload to a page and a category. Payload names
/// come from the backend's notification senders.
class NotificationTarget {
  final String route;
  final Map<String, String> args;
  final NotificationCategory category;
  const NotificationTarget(this.route, this.category, [this.args = const {}]);
}

enum NotificationCategory {
  academics('Academics'),
  examinations('Examinations'),
  attendance('Attendance'),
  fees('Fees'),
  transport('Transport'),
  communication('Communication'),
  health('Health'),
  approvals('Approvals'),
  documents('Documents'),
  general('General');

  final String label;
  const NotificationCategory(this.label);
}

String _norm(Object? v) =>
    '${v ?? ''}'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

String? _first(Map data, List<String> keys) {
  for (final k in keys) {
    final v = '${data[k] ?? ''}'.trim();
    if (v.isNotEmpty && v != 'null') return v;
  }
  return null;
}

/// (screen names, types) → page. The first match wins.
const _rules =
    <(Set<String>, Set<String>, String, String?, NotificationCategory)>[
  // screens, types, student page, staff page (null = same), category
  (
    {'schoolchatscreen', 'schoolchat'},
    {'schoolchat', 'schoolchatmessage'},
    '/school-chat',
    null,
    NotificationCategory.communication
  ),
  (
    {'diaryscreen'},
    {'studentdiary', 'diary', 'diaryreminder'},
    '/diaries',
    '/teacher/diary',
    NotificationCategory.academics
  ),
  (
    {'circularscreen', 'circulars'},
    {'circular'},
    '/circulars',
    '/combined-circulars',
    NotificationCategory.communication
  ),
  (
    {},
    {'studentgrievance', 'studentgrievancestaff'},
    '/student-grievances',
    null,
    NotificationCategory.approvals
  ),
  (
    {},
    {'studentactivity'},
    '/clubs-activities',
    null,
    NotificationCategory.academics
  ),
  ({}, {'scholarship'}, '/scholarships', null, NotificationCategory.fees),
  (
    {},
    {'visitorrequest'},
    '/my-visitors',
    null,
    NotificationCategory.approvals
  ),
  (
    {'parentconsentscreen'},
    {'parentconsentissued', 'parentconsentreminder'},
    '/parent-consents',
    null,
    NotificationCategory.approvals
  ),
  (
    {'documentvaultscreen', 'officialissueddocumentsscreen'},
    {'officialdocumentissued'},
    '/official-documents',
    null,
    NotificationCategory.documents
  ),
  (
    {
      'studentbuslive',
      'bustracking',
      'studentbustracking',
      'bustrackingscreen'
    },
    {'busapproaching', 'studentboarded', 'studentdropped'},
    '/student/bus-live',
    '/teacher/bus-live',
    NotificationCategory.transport
  ),
  (
    {'examseatscreen'},
    {'examseatpublished', 'examattendanceupdated'},
    '/student/exam-seat',
    null,
    NotificationCategory.examinations
  ),
  (
    {'studentdatesheetscreen'},
    {'examdatesheetpublished'},
    '/student/date-sheet',
    null,
    NotificationCategory.examinations
  ),
  (
    {'invigilationdutiesscreen'},
    {'examinvigilationduty', 'examdutyrequest', 'examdutyexchange'},
    '/teacher/invigilation-duties',
    null,
    NotificationCategory.examinations
  ),
  (
    {'evaluationbundlesscreen'},
    {'examscriptbundleassigned'},
    '/teacher/evaluation-bundles',
    null,
    NotificationCategory.examinations
  ),
  (
    {'studentanswerscriptstatusscreen'},
    {'examscriptstatusupdated'},
    '/student/answer-script-status',
    null,
    NotificationCategory.examinations
  ),
  (
    {'teachersubstitutions'},
    {'teachersubstitution'},
    '/teacher/substitutions',
    null,
    NotificationCategory.academics
  ),
  (
    {'studentattendance'},
    {'studentattendance'},
    '/attendance',
    null,
    NotificationCategory.attendance
  ),
  (
    {'myattendancecalendar'},
    {'employeeattendance'},
    '/my-attendance-calendar',
    null,
    NotificationCategory.attendance
  ),
  (
    {'studentassignments'},
    {'studentassignment', 'assignment'},
    '/assignments',
    '/teacher/assignments-hub',
    NotificationCategory.academics
  ),
  (
    {'departmentmanagement'},
    {'departmenttask'},
    '/department-management',
    null,
    NotificationCategory.approvals
  ),
  (
    {'studentfees', 'feepaymentscreen'},
    {'feepaymentreceived', 'feereminder', 'feedue'},
    '/fee-details',
    null,
    NotificationCategory.fees
  ),
  (
    {'studenthealthgrowthscreen'},
    {'studenthealthupdated'},
    '/student-health',
    null,
    NotificationCategory.health
  ),
  (
    {'onlineclasses', 'onlineclassesscreen'},
    {'onlineclass'},
    '/online-classes',
    null,
    NotificationCategory.academics
  ),
  (
    {'learningresources'},
    {'learningresource'},
    '/learning-resources',
    null,
    NotificationCategory.academics
  ),
  (
    {'assessments', 'assessmentsscreen'},
    {'assessment'},
    '/assessments',
    null,
    NotificationCategory.academics
  ),
  (
    {'lostfoundscreen'},
    {'lostfoundclaim', 'lostfound'},
    '/lost-found',
    null,
    NotificationCategory.general
  ),
  (
    {
      'chatscreen',
      'messagescreen',
      'messages',
      'studentmessages',
      'messagethread'
    },
    {'message', 'newmessage', 'studentmessage', 'teachermessage'},
    '/messages',
    null,
    NotificationCategory.communication
  ),
  (
    {'leavescreen', 'studentleave'},
    {'studentleave', 'leaveupdate'},
    '/leave',
    '/teacher/leave-requests',
    NotificationCategory.approvals
  ),
  (
    {},
    {'employeeleave', 'employeeleaverequest'},
    '/employee-leave-request',
    null,
    NotificationCategory.approvals
  ),
  (
    {'mytasks'},
    {'taskreminder'},
    '/my-tasks',
    null,
    NotificationCategory.general
  ),
];

const _idKeys = {
  'threadId': ['threadId', 'thread_id'],
  'diaryId': ['diaryId', 'diary_id'],
  'circularId': ['circularId', 'circular_id'],
};

NotificationTarget? routeForNotification(Map data, {required bool isStudent}) {
  final screen = _norm(data['screen']);
  final type = _norm(data['type'] ?? data['notification_type']);
  final args = <String, String>{
    for (final e in _idKeys.entries)
      if (_first(data, e.value) case final String v) e.key: v
  };
  for (final (screens, types, student, staff, category) in _rules) {
    if (screens.contains(screen) || types.contains(type)) {
      return NotificationTarget(
          isStudent ? student : staff ?? student, category, args);
    }
  }
  return null;
}

NotificationCategory categoryFor(Map data) =>
    routeForNotification(data, isStudent: true)?.category ??
    NotificationCategory.general;

/// Payment links open outside the app, so only secure web links are accepted.
Uri? paymentLinkFrom(Map data) {
  if (_norm(data['screen']) != 'paymentlink') return null;
  final uri = Uri.tryParse('${data['paymentLink'] ?? ''}'.trim());
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
      ? uri
      : null;
}
