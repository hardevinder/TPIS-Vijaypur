import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/design/theme.dart';
import '../../screens/accounts/accounts_dashboard.dart';
import '../../screens/accounts/collect_fee_screen.dart';
import '../../screens/accounts/day_wise_report_screen.dart';
import '../../screens/accounts/fee_head_collection_report_screen.dart';
import '../../screens/accounts/student_due_report_screen.dart';
import '../../screens/admin/role_feature_screens.dart';
import '../../screens/assessments_screen.dart';
import '../../screens/common/action_inbox_screen.dart';
import '../../screens/common/anecdotal_records_screen.dart';
import '../../screens/common/change_password_screen.dart';
import '../../screens/common/daily_readiness_screen.dart';
import '../../screens/common/document_vault_screen.dart';
import '../../screens/common/house_duty_screen.dart';
import '../../screens/common/lost_found_screen.dart';
import '../../screens/common/official_issued_documents_screen.dart';
import '../../screens/common/parent_consent_screen.dart';
import '../../screens/common/student_teacher_academic_calendar_screen.dart';
import '../../screens/common/support_center_screen.dart';
import '../../screens/common/teacher_performance_screen.dart';
import '../../screens/coordinator_academic_calendar_screen.dart';
import '../../screens/coordinator_attendance_summary_screen.dart';
import '../../screens/coordinator_circular_management_screen.dart';
import '../../screens/coordinator_dashboard.dart';
import '../../screens/coordinator_digital_diary_monitor_screen.dart';
import '../../screens/coordinator_incharge_assignment_screen.dart';
import '../../screens/coordinator_students_view_screen.dart';
import '../../screens/coordinator_subject_management_screen.dart';
import '../../screens/coordinator_substitution_assignment_screen.dart';
import '../../screens/coordinator_substitutions_screen.dart';
import '../../screens/coordinator_syllabus_approval_screen.dart';
import '../../screens/coordinator_timetable_screen.dart';
import '../../screens/dashboard_screen.dart';
import '../../screens/department/department_management_screen.dart';
import '../../screens/driver/driver_dashboard.dart';
import '../../screens/examination/examination_dashboard.dart';
import '../../screens/frontoffice/frontoffice_dashboard.dart';
import '../../screens/frontoffice/visitor_checkin_screen.dart';
import '../../screens/hr/employee_leave_requests_screen.dart';
import '../../screens/hr/employee_management_screen.dart';
import '../../screens/hr/hr_dashboard.dart';
import '../../screens/hr/leave_attendance_screen.dart';
import '../../screens/leave_page.dart';
import '../../screens/library_screen.dart';
import '../../screens/my_visitors_screen.dart';
import '../../screens/online_classes_screen.dart';
import '../chat/chat_page.dart';
import '../../screens/student/student_answer_script_status_screen.dart';
import '../../screens/student/student_bus_live_screen.dart';
import '../../screens/student/student_date_sheet_screen.dart';
import '../../screens/student/student_department_activities_screen.dart';
import '../../screens/student/student_exam_seat_screen.dart';
import '../../screens/student/student_health_growth_screen.dart';
import '../../screens/student/student_leadership_screen.dart';
import '../../screens/student_assignments_screen.dart';
import '../../screens/student_attendance_screen.dart';
import '../../screens/student_circulars_screen.dart';
import '../../screens/student_diary_screen.dart';
import '../../screens/student_fee_screen.dart';
import '../../screens/student_lesson_plans_screen.dart';
import '../../screens/student_messages_screen.dart';
import '../../screens/student_timetable_screen.dart';
import '../../screens/superadmin/superadmin_dashboard.dart';
import '../../screens/superadmin/superadmin_transactions_screen.dart';
import '../../screens/teacher/evaluation_bundles_screen.dart';
import '../../screens/teacher/invigilation_duties_screen.dart';
import '../../screens/teacher/mark_attendance.dart';
import '../../screens/teacher/my_attendance_calendar.dart';
import '../../screens/teacher/room_script_collections_screen.dart';
import '../../screens/teacher/staff_leadership_screen.dart';
import '../../screens/teacher/substituted_listing.dart';
import '../../screens/teacher/substitution_listing.dart';
import '../../screens/teacher/teacher_circulars_screen.dart';
import '../../screens/teacher/teacher_dashboard.dart';
import '../../screens/teacher/teacher_digital_diary_screen.dart';
import '../../screens/teacher/teacher_leave_requests.dart';
import '../../screens/teacher/teacher_lesson_plan_screen.dart';
import '../../screens/teacher/teacher_marks_entry_screen.dart';
import '../../screens/teacher/teacher_messages_screen.dart';
import '../../screens/teacher/teacher_my_leave_requests_screen.dart';
import '../../screens/teacher/teacher_ptm_screen.dart';
import '../../screens/teacher/teacher_timetable_display.dart';
import '../../screens/transport/transport_dashboard.dart';
import '../resources/resource_spec.dart';
import 'app_router.dart';
import 'module_item.dart';

// Role sets, from the web route guards and the Apple app's resolver.
const _s = AppRoles.superadmin;
const _student = {AppRoles.student};
const _teachers = {AppRoles.teacher, AppRoles.departmentHod};
const _academicStaff = {..._teachers, AppRoles.coordinator};
const _academicLeads = {..._academicStaff, AppRoles.principal};
const _coordinator = {AppRoles.coordinator};
const _accounts = {AppRoles.accounts, _s};
const _hr = {AppRoles.hr, _s};
final _staff = everyMobileRole.difference(_student);

/// Older pages drawn with fixed light colours. In dark mode their text would be
/// white on white, so they always use the light theme. Take a page off this list
/// once it takes its colours from the theme.
const _lightOnly = <Type>{
  AccountsDayWiseReportScreen,
  AccountsFeeHeadCollectionReportScreen,
  AccountsStudentDueReportScreen,
  ActionInboxScreen,
  CollectFeeScreen,
  CoordinatorAcademicCalendarScreen,
  CoordinatorAttendanceSummaryScreen,
  CoordinatorCircularManagementScreen,
  CoordinatorDashboard,
  CoordinatorDigitalDiaryMonitorScreen,
  CoordinatorInchargeAssignmentScreen,
  CoordinatorStudentsViewScreen,
  CoordinatorSubjectManagementScreen,
  CoordinatorSubstitutionAssignmentScreen,
  CoordinatorSubstitutionsScreen,
  CoordinatorSyllabusApprovalScreen,
  CoordinatorTimetableScreen,
  DashboardScreen,
  DepartmentManagementScreen,
  DocumentVaultScreen,
  EvaluationBundlesScreen,
  HrEmployeeLeaveRequestsScreen,
  HrEmployeeManagementScreen,
  HrLeaveAttendanceScreen,
  LibraryScreen,
  LostFoundScreen,
  MarkAttendanceScreen,
  MyAttendanceCalendarScreen,
  OfficialIssuedDocumentsScreen,
  OnlineClassesScreen,
  ParentConsentScreen,
  RoomScriptCollectionsScreen,
  StaffLeadershipScreen,
  StudentAnswerScriptStatusScreen,
  StudentDepartmentActivitiesScreen,
  StudentLeadershipScreen,
  StudentLessonPlansScreen,
  StudentMessagesScreen,
  SuperAdminTransactionsScreen,
  SupportCenterScreen,
  TeacherCircularsScreen,
  TeacherDashboard,
  TeacherDigitalDiaryScreen,
  TeacherLeaveRequestsScreen,
  TeacherLessonPlanScreen,
  TeacherMarksEntryScreen,
  TeacherMessagesScreen,
  TeacherMyLeaveRequestsScreen,
  TeacherPerformanceScreen,
  TeacherPtmScreen,
  TeacherSubstitutedListing,
  TeacherSubstitutionListing,
  TeacherTimetableDisplayScreen,
};

Widget legible(Widget page) => _lightOnly.contains(page.runtimeType)
    ? Theme(data: _light, child: page)
    : page;
final _light = buildTheme(Brightness.light);

AppPage _p(Set<String> roles, Widget Function() w) =>
    AppPage(roles, (_, __) => w());

String? _id(Map<String, dynamic> a, List<String> keys) {
  for (final k in keys) {
    final v = '${a[k] ?? ''}';
    if (v.isNotEmpty) return v;
  }
  return null;
}

/// Older addresses and the pages that replaced them.
const Map<String, String> routeAliases = {
  '/fees': '/fee-details',
  '/student-diary': '/diaries',
  '/student/diary': '/diaries',
  '/diary': '/diaries',
  '/student/messages': '/messages',
  '/documents': '/document-vault',
  '/student/documents': '/document-vault',
  '/teacher/documents': '/document-vault',
  '/teacher/official-documents': '/official-documents',
  '/health': '/student-health',
  '/student/health': '/student-health',
  '/exam-seat': '/student/exam-seat',
  '/student/exam-seating': '/student/exam-seat',
  '/student/leave': '/leave',
  '/student-leave': '/leave',
  '/student-lesson-plans': '/student/lesson-plans',
  '/teacher/timetable': '/teacher-timetable-display',
  '/teacher/digital-diary': '/teacher/diary',
  '/lesson-plan': '/teacher/lesson-plan',
  '/teacher/marks-entry': '/marks-entry',
  '/examination/marks-entry': '/marks-entry',
  '/view-circulars': '/teacher/circulars',
  '/hr/academic-calendar': '/academic-calendar',
  '/transport-fees': '/reports/van-fee',
  '/academic-coordinator': '/coordinator',
  '/accounts/fee-structure': '/fee-structure',
  '/accounts/student-fee-structure': '/student-fee-structure',
  '/accounts/opening-balances': '/opening-balances',
  '/accounts/fee-headings': '/fee-headings',
  '/accounts/fee-category': '/fee-category',
  '/accounts/concessions': '/concessions',
  '/accounts/bulk-concessions': '/students/bulk-concession',
  '/accounts/payment-setup': '/mode-of-transactions',
  '/accounts/cancelled-receipts': '/cancelled-transactions',
  '/accounts/concession-report': '/reports/concession',
  '/accounts/transport-fee': '/reports/van-fee',
  '/accounts/session-summary': '/reports/school-fee-summary',
  '/accounts/collect-fee': '/transactions',
  '/accounts/messages': '/school-chat',
  '/examination/exams': '/exams',
  '/examination/schemes': '/exam-schemes',
  '/examination/schedule': '/exam-schedules',
  '/examination/co-scholastic': '/co-scholastic-entry',
  '/examination/remarks': '/student-remarks-entry',
  '/examination/final-result': '/reports/final-result-summary',
  '/examination/report-cards': '/report-card-generator',
  '/examination/promotion': '/student-promotion-decision-entry',
  '/examination/result-moderation': '/marks-access-management',
  '/examination/reports': '/reports/classwise-result-summary',
  '/transport/buses': '/buses',
  '/transport/routes': '/transportations',
  '/transport/student-assignments': '/student-transport-assignments',
  '/transport/vehicle-status': '/live-bus-tracking',
  '/transport/pickup-tracking': '/transport-live-operations',
  '/transport/staff': '/transport-staff',
  '/transport/attendance': '/transport-attendance-report',
  '/transport/attendance-report': '/transport-attendance-report',
  '/transport/fee-overrides': '/student-transport-fee-head-amounts',
  '/superadmin/academic-year': '/academic-years',
  '/superadmin/bank-accounts': '/school-bank-accounts',
  '/superadmin/classes-sections': '/sections',
  '/superadmin/user-management': '/users',
  '/superadmin/user-tracking': '/users-tracking',
  '/superadmin/ai-settings': '/ai-settings',
  '/superadmin/permissions': '/role-permissions',
  '/superadmin/school-settings': '/institutions',
  '/superadmin/school-reports': '/reports/student-summary',
  '/hr/departments': '/departments',
  '/hr/employee-accounts': '/employee-user-accounts',
  '/hr/onboarding': '/employees',
  '/hr/attendance-calendar': '/employee-attendance-summary',
};

/// Full native screens. Where one exists it is preferred over the generic
/// record engine because it has a richer workflow.
final Map<String, AppPage> nativePages = {
  // Student
  '/attendance': _p(_student, () => const StudentAttendanceScreen()),
  '/fee-details': _p(_student, () => const StudentFeeScreen()),
  '/diaries': AppPage(
      _student,
      (_, a) => StudentDiaryScreen(
          initialDiaryId: _id(a, const ['diaryId', 'diary_id']))),
  '/assignments': _p(_student, () => const StudentAssignmentsScreen()),
  '/timetable': _p(_student, () => const StudentTimetableScreen()),
  '/circulars': AppPage(
      _student,
      (_, a) => StudentCircularsScreen(
          initialCircularId: _id(a, const ['circularId', 'circular_id']))),
  '/student/bus-live': _p(_student, () => const StudentBusLiveScreen()),
  '/student/exam-seat': _p(_student, () => const StudentExamSeatScreen()),
  '/leave': _p(_student, () => const LeavePage()),
  '/student/date-sheet': _p(_student, () => const StudentDateSheetScreen()),
  '/student/answer-script-status':
      _p(_student, () => const StudentAnswerScriptStatusScreen()),
  '/student/activities-achievements':
      _p(_student, () => const StudentDepartmentActivitiesScreen()),
  '/student/leadership': _p(_student, () => const StudentLeadershipScreen()),
  '/student/lesson-plans': _p(_student, () => const StudentLessonPlansScreen()),
  '/student/library': _p(_student, () => const LibraryScreen.student()),
  '/student/academic-calendar':
      _p(_student, () => const StudentTeacherAcademicCalendarScreen()),
  '/student-health': _p(_student, () => const StudentHealthGrowthScreen()),
  '/messages': AppPage(
      {..._student, ..._academicStaff},
      (role, a) => role == AppRoles.student
          ? const StudentMessagesScreen()
          : const TeacherMessagesScreen()),

  // Teacher
  '/teacher/attendance': _p(_teachers, () => const MarkAttendanceScreen()),
  '/teacher/ptm': _p(_academicLeads, () => const TeacherPtmScreen()),
  '/ptm-management': _p({AppRoles.coordinator, AppRoles.principal, _s},
      () => const TeacherPtmScreen()),
  '/teacher/invigilation-duties':
      _p(_teachers, () => const InvigilationDutiesScreen()),
  '/teacher/room-script-collections':
      _p(_teachers, () => const RoomScriptCollectionsScreen()),
  '/teacher/evaluation-bundles':
      _p(_teachers, () => const EvaluationBundlesScreen()),
  '/teacher/leave-requests':
      _p(_academicStaff, () => const TeacherLeaveRequestsScreen()),
  '/teacher/my-leaves':
      _p(_academicStaff, () => const TeacherMyLeaveRequestsScreen()),
  '/employee-leave-request':
      _p(_staff, () => const TeacherMyLeaveRequestsScreen()),
  '/teacher/circulars': AppPage(
      _academicStaff,
      (_, a) => TeacherCircularsScreen(
          initialCircularId: _id(a, const ['circularId', 'circular_id']))),
  '/combined-circulars': AppPage(
      _staff,
      (_, a) => TeacherCircularsScreen(
          initialCircularId: _id(a, const ['circularId', 'circular_id']))),
  '/teacher-timetable-display':
      _p(_academicStaff, () => const TeacherTimetableDisplayScreen()),
  '/teacher/substitutions':
      _p(_academicStaff, () => const TeacherSubstitutionListing()),
  '/teacher/substituted':
      _p(_academicStaff, () => const TeacherSubstitutedListing()),
  '/teacher/diary': _p(_teachers, () => const TeacherDigitalDiaryScreen()),
  '/teacher/messages': _p(_academicStaff, () => const TeacherMessagesScreen()),
  '/marks-entry': _p({..._academicStaff, AppRoles.examination, _s},
      () => const TeacherMarksEntryScreen()),
  '/teacher/lesson-plan':
      _p(_academicStaff, () => const TeacherLessonPlanScreen()),
  '/teacher/library': _p(_academicStaff, () => const LibraryScreen.teacher()),
  '/my-library': _p(_staff, () => const LibraryScreen.teacher()),
  '/my-attendance-calendar':
      _p(_staff, () => const MyAttendanceCalendarScreen()),
  '/teacher/academic-calendar':
      _p(_academicStaff, () => const StudentTeacherAcademicCalendarScreen()),
  '/academic-calendar-view':
      _p(_staff, () => const StudentTeacherAcademicCalendarScreen()),
  '/teacher/assignments-hub': _p(_academicStaff,
      () => const AssessmentsScreen(assessmentType: 'assignment')),
  '/assessments?assessment_type=worksheet': _p(
      {AppRoles.teacher, AppRoles.coordinator, AppRoles.principal, _s},
      () => const AssessmentsScreen(assessmentType: 'worksheet')),
  '/teacher/staff-leadership':
      _p(_academicStaff, () => const StaffLeadershipScreen()),
  '/staff-leadership':
      _p({..._academicLeads, ..._hr}, () => const StaffLeadershipScreen()),
  // Roles from the server's passenger guard.
  '/teacher/bus-live': _p({AppRoles.teacher, AppRoles.coordinator, AppRoles.hr},
      () => const StudentBusLiveScreen()),

  // Shared
  '/online-classes': _p(
      {..._student, ..._academicLeads, _s}, () => const OnlineClassesScreen()),
  '/assessments':
      _p({..._student, ..._academicLeads, _s}, () => const AssessmentsScreen()),
  '/house-duty': _p(
      {..._student, ..._academicLeads, ..._hr}, () => const HouseDutyScreen()),
  '/department-management':
      _p({..._academicLeads, ..._hr}, () => const DepartmentManagementScreen()),
  '/anecdotal-records': _p({..._student, ..._academicLeads, _s},
      () => const AnecdotalRecordsScreen()),
  '/daily-readiness': _p(
      {..._student, ..._academicLeads, _s}, () => const DailyReadinessScreen()),
  '/lost-found': _p({..._student, ..._academicLeads, AppRoles.frontoffice, _s},
      () => const LostFoundScreen()),
  '/parent-consents': _p(_student, () => const ParentConsentScreen()),
  '/document-vault': _p({
    ..._student,
    ..._academicLeads,
    ..._hr,
    AppRoles.transport,
    AppRoles.driver,
    AppRoles.accounts,
    AppRoles.examination,
    AppRoles.frontoffice
  }, () => const DocumentVaultScreen()),
  '/official-documents': _p({..._student, ..._academicStaff},
      () => const OfficialIssuedDocumentsScreen()),
  '/teacher-performance':
      _p({..._academicLeads, ..._hr}, () => const TeacherPerformanceScreen()),
  '/action-inbox': _p(
      _staff.difference({AppRoles.healthStaff, AppRoles.admission}),
      () => const ActionInboxScreen()),
  '/school-chat': AppPage(
      everyMobileRole,
      (_, a) => ChatListPage(
          openThreadId:
              int.tryParse(_id(a, const ['threadId', 'thread_id']) ?? ''))),
  '/change-password': _p(everyMobileRole, () => const ChangePasswordScreen()),
  '/support-center': _p(everyMobileRole, () => const SupportCenterScreen()),
  '/support': _p(everyMobileRole, () => const SupportCenterScreen()),
  '/my-visitors': _p(_academicStaff, () => const MyVisitorsScreen()),
  '/frontoffice/visitor-checkin':
      _p({AppRoles.frontoffice, _s}, () => const VisitorCheckinScreen()),

  // Coordinator
  '/coordinator/attendance-summary':
      _p(_coordinator, () => const CoordinatorAttendanceSummaryScreen()),
  '/coordinator/academic-calendar':
      _p(_coordinator, () => const CoordinatorAcademicCalendarScreen()),
  '/academic-calendar': _p({AppRoles.coordinator, ..._hr},
      () => const CoordinatorAcademicCalendarScreen()),
  '/coordinator/circulars':
      _p(_coordinator, () => const CoordinatorCircularManagementScreen()),
  '/coordinator/digital-diary': _p({AppRoles.coordinator, AppRoles.principal},
      () => const CoordinatorDigitalDiaryMonitorScreen()),
  '/coordinator/incharge-assignment':
      _p(_coordinator, () => const CoordinatorInchargeAssignmentScreen()),
  '/coordinator/subjects':
      _p(_coordinator, () => const CoordinatorSubjectManagementScreen()),
  '/coordinator/students':
      _p(_coordinator, () => const CoordinatorStudentsViewScreen()),
  '/students': _p({
    _s,
    AppRoles.principal,
    AppRoles.admission,
    AppRoles.frontoffice,
    AppRoles.coordinator
  }, () => const CoordinatorStudentsViewScreen()),
  '/coordinator/syllabus-approvals': _p(
      {AppRoles.coordinator, AppRoles.principal},
      () => const CoordinatorSyllabusApprovalScreen()),
  '/coordinator/substitution-assignment':
      _p(_coordinator, () => const CoordinatorSubstitutionAssignmentScreen()),
  '/coordinator/substitutions':
      _p(_coordinator, () => const CoordinatorSubstitutionsScreen()),
  '/coordinator/timetable':
      _p(_coordinator, () => const CoordinatorTimetableScreen()),

  // Accounts, HR, transport
  '/transactions': _p(_accounts, () => const CollectFeeScreen()),
  '/superadmin/transactions':
      _p({_s}, () => const SuperAdminTransactionsScreen()),
  '/accounts/day-collection':
      _p(_accounts, () => const AccountsDayWiseReportScreen()),
  '/accounts/fee-due':
      _p(_accounts, () => const AccountsStudentDueReportScreen()),
  '/accounts/fee-head-collection':
      _p(_accounts, () => const AccountsFeeHeadCollectionReportScreen()),
  '/hr/employees': _p(_hr, () => const HrEmployeeManagementScreen()),
  '/hr/leave-attendance': _p(_hr, () => const HrLeaveAttendanceScreen()),
  '/hr/leave-requests': _p(_hr, () => const HrEmployeeLeaveRequestsScreen()),
  '/hr/messages': _p({AppRoles.hr}, () => const HrMessagesScreen()),

  // The detailed dashboards that existed before the new Home tab.
  '/dashboard': _p(_student, () => const DashboardScreen()),
  '/teacher': _p(_teachers, () => const TeacherDashboard()),
  '/coordinator': _p(_coordinator, () => const CoordinatorDashboard()),
  '/superadmin': _p({_s}, () => const SuperadminDashboardScreen()),
  '/accounts': _p(_accounts, () => const AccountsDashboardScreen()),
  '/hr': _p(_hr, () => const HrDashboardScreen()),
  '/transport':
      _p({AppRoles.transport, _s}, () => const TransportDashboardScreen()),
  '/transport-dashboard': _p({AppRoles.transport, AppRoles.principal, _s},
      () => const TransportDashboardScreen()),
  '/driver': _p({AppRoles.driver}, () => const DriverDashboardScreen()),
  '/examination':
      _p({AppRoles.examination, _s}, () => const ExaminationDashboardScreen()),
  '/exam-dashboard': _p({AppRoles.examination, AppRoles.principal, _s},
      () => const ExaminationDashboardScreen()),
  '/frontoffice':
      _p({AppRoles.frontoffice, _s}, () => const FrontOfficeDashboard()),
};

/// The detailed dashboard behind each role's Home tab, when there is one.
const Map<String, String> detailedDashboards = {
  AppRoles.student: '/dashboard',
  AppRoles.teacher: '/teacher',
  AppRoles.departmentHod: '/teacher',
  AppRoles.coordinator: '/coordinator',
  AppRoles.superadmin: '/superadmin',
  AppRoles.accounts: '/accounts',
  AppRoles.hr: '/hr',
  AppRoles.transport: '/transport',
  AppRoles.driver: '/driver',
  AppRoles.examination: '/examination',
  AppRoles.frontoffice: '/frontoffice',
};

/// Android menu entries the Apple menus do not list.
const Map<String, List<ModuleItem>> androidExtras = {
  AppRoles.student: [
    ModuleItem('Digital Diary', '/diaries', Icons.menu_book_rounded),
    ModuleItem('Messages', '/messages', Icons.chat_rounded),
    ModuleItem('Academic Calendar', '/student/academic-calendar',
        Icons.calendar_month_rounded),
    ModuleItem(
        'Official Documents', '/official-documents', Icons.verified_rounded),
  ],
  AppRoles.teacher: _teacherExtras,
  AppRoles.departmentHod: _teacherExtras,
  AppRoles.coordinator: [
    ModuleItem('Substitution Records', '/coordinator/substitutions',
        Icons.history_rounded),
    ModuleItem('Exam Command Centre', '/exam-command-centre',
        Icons.monitor_heart_rounded),
    ..._newCoordinator,
    _student360,
    ModuleItem('Exam Command Centre', '/exam-command-centre',
        Icons.monitor_heart_rounded),
  ],
  AppRoles.accounts: [
    ModuleItem('Collection Report & Receipts', '/accounts/day-collection',
        Icons.receipt_long_rounded),
    ModuleItem(
        'Defaulter Report', '/accounts/fee-due', Icons.assignment_late_rounded),
    ModuleItem('Fee Head Report', '/accounts/fee-head-collection',
        Icons.insert_chart_rounded),
    ..._financeExtras,
  ],
  AppRoles.hr: [
    ModuleItem('Employee Directory', '/hr/employees', Icons.groups_rounded),
    ModuleItem('Leave & Attendance Desk', '/hr/leave-attendance',
        Icons.event_available_rounded),
  ],
  AppRoles.examination: [
    ModuleItem('Exam Command Centre', '/exam-command-centre',
        Icons.monitor_heart_rounded),
  ],
  AppRoles.superadmin: [
    ..._adminExtras,
    ModuleItem('Access Control', '/access-control', Icons.security_rounded),
  ],
  AppRoles.admin: _adminExtras,
  AppRoles.principal: [
    ModuleItem('Exam Command Centre', '/exam-command-centre',
        Icons.monitor_heart_rounded),
    ModuleItem('Chat Moderation', '/chat-moderation', Icons.gpp_maybe_rounded),
    _student360,
  ],
};

const _student360 =
    ModuleItem('Student 360', '/student-360', Icons.person_search_rounded);

const _teacherExtras = [
  ModuleItem('Digital Diary', '/teacher/diary', Icons.menu_book_rounded),
  ModuleItem('Circulars', '/teacher/circulars', Icons.campaign_rounded),
  ModuleItem(
      'Official Documents', '/official-documents', Icons.verified_rounded),
];
const _newCoordinator = [
  ModuleItem(
      'Official Documents', '/official-documents', Icons.verified_rounded),
];
const _financeExtras = [
  ModuleItem('Fee Insights', '/reports/fee-insights', Icons.insights_rounded),
  ModuleItem('Collection Outlook', '/reports/collection-outlook',
      Icons.trending_up_rounded),
];
const _adminExtras = [
  ModuleItem('Transaction Explorer', '/superadmin/transactions',
      Icons.receipt_long_rounded),
  ModuleItem('Collection Report & Receipts', '/accounts/day-collection',
      Icons.receipt_long_rounded),
  ModuleItem(
      'Defaulter Report', '/accounts/fee-due', Icons.assignment_late_rounded),
  ModuleItem('Employee Directory', '/hr/employees', Icons.groups_rounded),
  _student360,
  ModuleItem('Chat Moderation', '/chat-moderation', Icons.gpp_maybe_rounded),
  ModuleItem('Exam Command Centre', '/exam-command-centre',
      Icons.monitor_heart_rounded),
  ..._financeExtras,
];

/// Offered to every role that may open them.
const commonExtras = [
  ModuleItem(
      'Safety & Grievances', '/student-grievances', Icons.shield_outlined),
  ModuleItem('Clubs & Activities', '/clubs-activities', Icons.groups_2_rounded),
  ModuleItem('Scholarships', '/scholarships', Icons.school_rounded),
  ModuleItem('Class Working Days', '/class-working-days',
      Icons.calendar_view_month_rounded),
  ModuleItem(
      'Combined Exam Schemes', '/combined-exam-schemes', Icons.merge_rounded),
  ModuleItem('Syllabus Teachers', '/syllabus-teacher-assignment',
      Icons.assignment_ind_rounded),
  ModuleItem('My Tasks', '/my-tasks', Icons.task_alt_rounded),
  ModuleItem('Notifications', '/notifications', Icons.notifications_rounded),
  ModuleItem('Change Password', '/change-password', Icons.key_rounded),
  ModuleItem('Help & Support', '/support', Icons.contact_support_rounded),
  ModuleItem('Help', '/help', Icons.help_outline_rounded),
  ModuleItem('Settings', '/settings', Icons.settings_rounded),
];
