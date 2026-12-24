import '../../auth/role_manager.dart';
import '../../screens/driver/driver_dashboard.dart';
import '../notifications/notifications_page.dart';
import '../profile/profile_tab.dart';
import '../resources/resource_spec.dart';
import '../search/search_page.dart';
import '../shell/app_router.dart';
import '../tasks/tasks_page.dart';
import 'academics.dart';
import 'admin_tools.dart';
import 'admissions.dart';
import 'ai.dart';
import 'care.dart';
import 'entries.dart';
import 'exams.dart';
import 'finance.dart';
import 'insight.dart';
import 'operations.dart';
import 'results.dart';
import 'staff_ops.dart';
import 'support.dart';

const _teacher = AppRoles.teacher;
const _hod = AppRoles.departmentHod;
const _coord = AppRoles.coordinator;
const _exam = AppRoles.examination;
const _principal = AppRoles.principal;
const _super = AppRoles.superadmin;
const _accounts = AppRoles.accounts;
const _hr = AppRoles.hr;
const _front = AppRoles.frontoffice;
const _admission = AppRoles.admission;

const _results = {_teacher, _hod, _coord, _exam, _principal, _super};
const _entry = {_teacher, _hod, _coord, _exam, _super};
const _finance = {_accounts, _super};
const _leads = {_principal, _coord, _super};
const _staffHr = {_hr, _super};

/// Dedicated screens for workflows that are more than a list of records.
/// Roles come from the web route guards.
final Map<String, AppPage> customPages = {
  '/notifications':
      AppPage(everyMobileRole, (_, __) => const NotificationsPage()),
  '/settings': AppPage(everyMobileRole, (_, __) => const SettingsPage()),
  '/profile': AppPage(everyMobileRole, (_, __) => const ProfileTab()),
  '/search': AppPage(everyMobileRole, (_, __) => const SearchPage()),
  '/my-tasks': AppPage(everyMobileRole, (_, __) => const TasksPage()),
  '/student-grievances': AppPage({AppRoles.student, _teacher, _hod, ..._leads},
      (r, __) => GrievancesPage(r)),
  '/clubs-activities': AppPage(
      {AppRoles.student, _teacher, _hod, ..._leads}, (r, __) => ClubsPage(r)),
  '/scholarships': AppPage({
    AppRoles.student,
    AppRoles.frontoffice,
    AppRoles.admission,
    _accounts,
    _hod,
    ..._leads
  }, (r, __) => ScholarshipsPage(r)),
  '/class-working-days':
      AppPage({_teacher, ..._leads}, (_, __) => const WorkingDaysPage()),
  '/help': AppPage(everyMobileRole, (_, __) => const HelpPage()),

  // Results and report cards
  '/reports/classwise-result-summary':
      AppPage(_results, (_, __) => const ResultSummaryPage(finalResult: false)),
  '/reports/final-result-summary':
      AppPage(_results, (_, __) => const ResultSummaryPage(finalResult: true)),
  '/report-card-generator': AppPage(_results,
      (_, __) => const ResultSummaryPage(finalResult: false, generator: true)),
  '/report-card-subject-order':
      AppPage({_exam, _coord, _super}, (_, __) => const SubjectOrderPage()),
  '/student-performance-analytics': AppPage({
    _exam,
    ..._leads
  }, (r, __) => PerformanceAnalyticsPage(mode: AnalyticsMode.student, role: r)),
  '/class-performance-analytics': AppPage(
      {_exam, ..._leads},
      (r, __) =>
          PerformanceAnalyticsPage(mode: AnalyticsMode.classwise, role: r)),
  '/teacher-performance-analytics': AppPage({
    _teacher,
    ..._leads
  }, (r, __) => PerformanceAnalyticsPage(mode: AnalyticsMode.teacher, role: r)),
  '/co-scholastic-entry':
      AppPage(_entry, (_, __) => const CoScholasticEntryPage()),
  '/student-remarks-entry':
      AppPage(_entry, (_, __) => const StudentRemarksPage()),
  '/attendance-entry': AppPage(
      {_teacher, ..._leads}, (_, __) => const ReportCardAttendancePage()),
  '/report-card-health': AppPage(
      {_teacher, _exam, ..._leads}, (_, __) => const ReportCardHealthPage()),
  '/student-promotion-decision-entry':
      AppPage(_results, (_, __) => const PromotionDecisionPage()),
  '/assignment-marking':
      AppPage({_teacher}, (_, __) => const AssignmentMarkingPage()),

  // Fees and promotion
  '/students/bulk-promotion':
      AppPage(_finance, (_, __) => const BulkPromotionPage()),
  '/students/bulk-concession':
      AppPage(_finance, (_, __) => const BulkConcessionPage()),
  '/transport-fee-collection':
      AppPage(_finance, (_, __) => const TransportFeeCollectionPage()),
  '/reports/fee-insights':
      AppPage(_finance, (_, __) => const FeeReportPage(outlook: false)),
  '/reports/collection-outlook':
      AppPage(_finance, (_, __) => const FeeReportPage(outlook: true)),

  // AI
  '/school-ai':
      AppPage({_principal}, (_, __) => const AssistantPage(grounded: true)),
  '/ai-chat': AppPage(_leads, (_, __) => const AssistantPage(grounded: false)),
  '/ai-settings': AppPage({_super}, (_, __) => const AiSettingsPage()),

  // Teaching
  '/academic-intelligence':
      AppPage(_leads, (_, __) => const AcademicInsightsPage()),
  '/syllabus-tracker':
      AppPage(_leads, (_, __) => const AcademicInsightsPage(tracker: true)),
  '/notebook-checking': AppPage(
      {_teacher, _hod, ..._leads}, (r, __) => NotebookCheckingPage(role: r)),
  '/syllabus-breakdown': AppPage({_teacher, ..._leads},
      (r, __) => SyllabusPage(admission: false, role: r)),
  '/learning-resources': AppPage({AppRoles.student, _teacher, _hod, ..._leads},
      (r, __) => LearningResourcesPage(role: r)),
  '/substitution-listing':
      AppPage({_coord}, (_, __) => const SubstitutionListPage()),

  // Admissions
  '/admission-syllabus': AppPage({_teacher, _admission, _front, ..._leads},
      (r, __) => SyllabusPage(admission: true, role: r)),
  '/admission-assessments': AppPage({_admission, _front, _exam, ..._leads},
      (_, __) => const AdmissionAssessmentsPage()),

  // Examinations
  '/exam-seating': AppPage(examManagers, (_, __) => const ExamSeatingPage()),
  '/answer-script-management':
      AppPage(examManagers, (_, __) => const AnswerScriptsPage()),
  '/exam-command-centre':
      AppPage(examManagers, (_, __) => const ExamCommandCentrePage()),

  // Student care
  '/student-mentoring': AppPage({AppRoles.student, _teacher, _hod, ..._leads},
      (r, __) => MentoringPage(role: r)),
  '/hpe': AppPage({_principal, _super}, (_, __) => const HpePage()),
  '/student-360': AppPage(
      _leads,
      (_, a) => StudentTimelinePage(
          studentId:
              (a['studentId'] ?? a['student_id'] ?? a['id'])?.toString())),
  // Students have their own consent screen in nativePages.
  '/parent-consents':
      AppPage({_hr, ..._leads}, (_, __) => const ParentConsentsPage()),

  // People and records
  '/employee-attendance':
      AppPage(_staffHr, (_, __) => const EmployeeAttendancePage()),
  '/employee-monthly-attendance-register':
      AppPage(_staffHr, (_, __) => const EmployeeMonthlyRegisterPage()),
  '/employee-id-cards':
      AppPage(_staffHr, (_, __) => const EmployeeIdCardsPage()),
  '/student-id-cards': AppPage({_super, _accounts, _coord, _teacher, _front},
      (_, __) => const StudentIdCardsPage()),
  '/reports/student-summary': AppPage({_super, _accounts, _coord, _teacher},
      (_, __) => const StudentSummaryPage()),
  '/library/members': AppPage(
      {AppRoles.librarian, _super}, (_, __) => const LibraryMembersPage()),

  // Transport
  '/driver/trip':
      AppPage({AppRoles.driver}, (_, __) => const DriverDashboardScreen()),
  '/transport-attendance-report': AppPage(
      {AppRoles.transport, _super, _accounts},
      (_, __) => const TransportAttendanceReportPage()),
  '/transport-live-operations': AppPage(
      {AppRoles.transport, _super}, (_, __) => const TransportLiveOpsPage()),

  // Administration
  '/command-center':
      AppPage({_hr, ..._leads}, (_, __) => const CommandCenterPage()),
  '/website-manager': AppPage({_super}, (_, __) => const WebsiteManagerPage()),
  '/portal-theme': AppPage({_super}, (_, __) => const PortalThemePage()),
  // The web portal redirects the older page here too.
  '/role-permissions': AppPage({_super}, (_, __) => const AccessControlPage()),
  '/access-control': AppPage({_super}, (_, __) => const AccessControlPage()),
  '/chat-moderation':
      AppPage({_super, _principal}, (_, __) => const ChatModerationPage()),
};
