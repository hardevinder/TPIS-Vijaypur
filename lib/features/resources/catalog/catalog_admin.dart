// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';
import 'catalog_academics.dart';

const RSource roleSlugs = RSource(
    path: '/roles', value: 'slug', label: 'name|slug', keys: ['roles', 'data']);

const RSource departments =
    RSource(path: '/departments', label: 'name', keys: ['departments', 'data']);

final List<RChoice> visitorStatuses = humanChoices(
    ['CHECKED_IN', 'INSIDE', 'CHECKED_OUT', 'CANCELLED', 'BLACKLISTED']);

final List<RChoice> idProofTypes =
    sameChoices(['Aadhaar', 'PAN', 'Driving License', 'Voter ID', 'Other']);

final List<RChoice> genders = sameChoices(['Male', 'Female', 'Other']);

final List<RChoice> employeeAccountRoles =
    humanChoices(['teacher', 'hr', 'admin', 'academic_coordinator']);

final List<ResourceEntry> adminPages = [
  ResourceEntry(
      spec: ResourceSpec(
          route: '/users',
          title: 'Users',
          symbol: Icons.groups_rounded,
          listPath: '/users/all',
          listKeys: ['users'],
          titleKey: 'name|username',
          subtitleKeys: ['username', 'email'],
          statusKey: 'status',
          searchKeys: ['name', 'username', 'email', 'admission_number'],
          fields: [
            const RField(key: 'name', label: 'Full name', required: true),
            const RField(key: 'username', label: 'Username', required: true),
            const RField(key: 'email', label: 'Email', kind: RKind.email),
            RField(
                key: 'roles',
                label: 'Roles',
                kind: RKind.multiLookup(roleSlugs),
                required: true),
            const RField(
                key: 'password',
                label: 'Password (leave blank to keep)',
                kind: RKind.password,
                required: true,
                inDetail: false),
            const RField(
                key: 'admission_number', label: 'Admission no.', inForm: false),
            const RField(
                key: 'status',
                label: 'Status',
                kind: RKind.status,
                inForm: false)
          ],
          createPath: '/users/register',
          updatePath: '/users/{id}',
          deletePath: '/users/{id}',
          note:
              'Passwords are never shown. Leave the password empty when editing to keep the current one.'),
      roles: {AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/users-tracking',
          title: 'User Tracking',
          symbol: Icons.sensors_rounded,
          listPath: '/users/sessions',
          listKeys: ['sessions'],
          titleKey: 'name|username',
          subtitleKeys: ['primary_role', 'device', 'ip'],
          trailingKey: 'last_seen_at',
          trailingKind: RKind.dateTime,
          searchKeys: ['name', 'username', 'primary_role', 'device', 'ip'],
          fields: readOnly([
            const RField(key: 'username', label: 'Username'),
            const RField(key: 'primary_role', label: 'Role'),
            const RField(key: 'class_name', label: 'Class'),
            const RField(key: 'device', label: 'Device'),
            const RField(key: 'ip', label: 'IP address'),
            const RField(
                key: 'created_at', label: 'Signed in', kind: RKind.dateTime),
            const RField(
                key: 'last_seen_at', label: 'Last seen', kind: RKind.dateTime),
            const RField(
                key: 'expires_at', label: 'Expires', kind: RKind.dateTime)
          ]),
          deletePath: '/users/sessions/{id}',
          actions: [
            const RAction(
                title: 'Sign out all devices',
                symbol: Icons.logout_rounded,
                method: 'DELETE',
                path: '/users/{user_id}/sessions',
                confirm: 'Ends every active session of this user.',
                destructive: true)
          ],
          summaries: [const RSummary(label: 'Active sessions', key: null)],
          note: 'Delete ends this one session.'),
      roles: {AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/visitors',
          title: 'Visitors',
          symbol: Icons.badge_rounded,
          listPath: '/visitors',
          titleKey: 'name',
          subtitleKeys: ['visitor_no', 'purpose', 'whom_to_meet'],
          trailingKey: 'check_in_at',
          trailingKind: RKind.dateTime,
          statusKey: 'status',
          searchKeys: [
            'name',
            'phone',
            'visitor_no',
            'purpose',
            'whom_to_meet'
          ],
          filters: [
            RFilter(
                param: 'status',
                label: 'Status',
                kind: RKind.select(visitorStatuses)),
            const RFilter(param: 'q', label: 'Search')
          ],
          fields: [
            const RField(key: 'name', label: 'Visitor name', required: true),
            const RField(key: 'phone', label: 'Phone', kind: RKind.phone),
            RField(key: 'gender', label: 'Gender', kind: RKind.select(genders)),
            const RField(
                key: 'address', label: 'Address', kind: RKind.multiline),
            const RField(key: 'purpose', label: 'Purpose', required: true),
            const RField(key: 'whom_to_meet', label: 'Whom to meet'),
            const RField(key: 'department', label: 'Department'),
            RField(
                key: 'student_id',
                label: 'Meeting student',
                kind: RKind.search(studentSearch, param: 'q'),
                inDetail: false),
            RField(
                key: 'employee_id',
                label: 'Meeting employee',
                kind: RKind.lookup(employees),
                inDetail: false),
            RField(
                key: 'id_proof_type',
                label: 'ID proof',
                kind: RKind.select(idProofTypes)),
            const RField(key: 'id_proof_no', label: 'ID proof number'),
            const RField(
                key: 'expected_out_at',
                label: 'Expected out',
                kind: RKind.dateTime),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline),
            const RField(
                key: 'visitor_no', label: 'Visitor no.', inForm: false),
            const RField(
                key: 'check_in_at',
                label: 'Checked in',
                kind: RKind.dateTime,
                inForm: false),
            const RField(
                key: 'check_out_at',
                label: 'Checked out',
                kind: RKind.dateTime,
                inForm: false),
            const RField(
                key: 'cancel_reason', label: 'Cancel reason', inForm: false)
          ],
          createPath: '/visitors',
          updatePath: '/visitors/{id}',
          actions: [
            const RAction(
                title: 'Check out',
                symbol: Icons.meeting_room_rounded,
                path: '/visitors/{id}/out',
                confirm: 'Mark this visitor as checked out?',
                visibleKey: 'status',
                visibleValues: ['CHECKED_IN', 'INSIDE', 'BLACKLISTED']),
            const RAction(
                title: 'Cancel visit',
                symbol: Icons.cancel_outlined,
                path: '/visitors/{id}/cancel',
                destructive: true,
                inputs: [RField(key: 'cancel_reason', label: 'Reason')],
                visibleKey: 'status',
                visibleValues: ['CHECKED_IN', 'INSIDE', 'BLACKLISTED']),
            const RAction(
                title: 'Visitor pass',
                symbol: Icons.qr_code_rounded,
                method: 'GET',
                path: '/visitors/{id}/pdf',
                opensFile: true)
          ]),
      roles: {AppRoles.frontoffice, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/departments',
          title: 'Departments',
          symbol: Icons.apartment_rounded,
          listPath: '/departments{view}',
          listKeys: ['departments', 'data'],
          titleKey: 'name',
          subtitleKeys: ['description', 'code'],
          statusKey: 'is_active',
          filters: [
            RFilter(
                param: 'view',
                label: 'Show',
                kind: RKind.select([RChoice('/trashed', 'Archived')]))
          ],
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            const RField(
                key: 'deletedAt',
                label: 'Archived on',
                kind: RKind.dateTime,
                inForm: false)
          ],
          createPath: '/departments',
          updatePath: '/departments/{id}',
          actions: [
            const RAction(
                title: 'Archive',
                symbol: Icons.archive_rounded,
                method: 'DELETE',
                path: '/departments/{id}',
                confirm: 'Archive this department? It can be restored later.',
                destructive: true,
                visibleKey: 'deletedAt',
                visibleValues: ['empty']),
            const RAction(
                title: 'Restore',
                symbol: Icons.undo_rounded,
                path: '/departments/{id}/restore',
                visibleKey: 'deletedAt',
                visibleValues: ['!empty']),
            const RAction(
                title: 'Delete permanently',
                symbol: Icons.delete_outline_rounded,
                method: 'DELETE',
                path: '/departments/{id}/force',
                confirm: 'This permanently deletes the department.',
                destructive: true,
                visibleKey: 'deletedAt',
                visibleValues: ['!empty'])
          ],
          note:
              'Choose Archived above to restore or permanently delete archived departments.'),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/employee-user-accounts',
          title: 'Employee Login Accounts',
          symbol: Icons.manage_accounts_rounded,
          listPath: '/users/employees',
          listQuery: {'limit': '500', 'page': '1'},
          listKeys: ['employees'],
          titleKey: 'name|username',
          subtitleKeys: ['username', 'department_name'],
          statusKey: 'status',
          searchKeys: ['name', 'username', 'email', 'department_name'],
          filters: [
            RFilter(
                param: 'department_id',
                label: 'Department',
                kind: RKind.lookup(departments))
          ],
          fields: [
            const RField(key: 'name', label: 'Full name', required: true),
            const RField(key: 'username', label: 'Username', required: true),
            const RField(key: 'email', label: 'Email', kind: RKind.email),
            RField(
                key: 'employee.id|employee_id',
                label: 'Employee',
                kind: RKind.lookup(employees),
                formKey: 'employee_id',
                editable: false),
            RField(
                key: 'roles',
                label: 'Roles',
                kind: RKind.multiSelect(employeeAccountRoles),
                required: true),
            const RField(
                key: 'password',
                label: 'Password (leave blank to keep)',
                kind: RKind.password,
                required: true,
                inDetail: false),
            const RField(
                key: 'department_name', label: 'Department', inForm: false),
            const RField(
                key: 'status',
                label: 'Status',
                kind: RKind.status,
                inForm: false)
          ],
          createPath: '/users/register',
          updatePath: '/users/{id}',
          actions: [
            const RAction(
                title: 'Disable login',
                symbol: Icons.lock_rounded,
                method: 'PUT',
                path: '/users/{id}/disable',
                destructive: true,
                inputs: [RField(key: 'reason', label: 'Reason')],
                visibleKey: 'status',
                visibleValues: ['active']),
            const RAction(
                title: 'Enable login',
                symbol: Icons.lock_open_rounded,
                method: 'PUT',
                path: '/users/{id}/enable',
                visibleKey: 'status',
                visibleValues: ['disabled', 'inactive', 'blocked'])
          ]),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/employee-attendance-summary',
          title: 'Employee Attendance Summary',
          symbol: Icons.event_available_rounded,
          listPath: '/employee-attendance/summary/month',
          listKeys: ['summary'],
          titleKey: 'employee',
          subtitleKeys: ['counts.present', 'counts.absent', 'counts.leave'],
          trailingKey: 'counts.present',
          trailingKind: RKind.number,
          filters: [
            const RFilter(
                param: 'month',
                label: 'Month (YYYY-MM)',
                required: true,
                defaultValue: 'thisMonth')
          ],
          fields: readOnly([
            const RField(key: 'employee', label: 'Employee'),
            const RField(
                key: 'counts.present', label: 'Present', kind: RKind.number),
            const RField(
                key: 'counts.absent', label: 'Absent', kind: RKind.number),
            const RField(
                key: 'counts.leave', label: 'Leave', kind: RKind.number),
            const RField(
                key: 'counts.full_day_leave',
                label: 'Full-day leave',
                kind: RKind.number),
            const RField(
                key: 'counts.first_half_day_leave',
                label: '1st half leave',
                kind: RKind.number),
            const RField(
                key: 'counts.second_half_day_leave',
                label: '2nd half leave',
                kind: RKind.number),
            const RField(
                key: 'counts.half_day_without_pay',
                label: 'Half-day (no pay)',
                kind: RKind.number),
            const RField(
                key: 'counts.short_leave',
                label: 'Short leave',
                kind: RKind.number),
            const RField(
                key: 'counts.medical_leave',
                label: 'Medical leave',
                kind: RKind.number),
            const RField(
                key: 'counts.holiday', label: 'Holiday', kind: RKind.number)
          ]),
          summaries: [
            const RSummary(label: 'Employees', key: null),
            const RSummary(label: 'Present days', key: 'counts.present')
          ]),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-due',
          title: 'Fee Due Report',
          symbol: Icons.feedback_rounded,
          listPath: '/feedue/class/{class_id}/fees',
          titleKey: 'name',
          subtitleKeys: ['admission_number', 'className', 'sectionName'],
          trailingKey: 'sum:feeDetails.finalAmountDue+finalVanAmountDue',
          trailingKind: RKind.money,
          searchKeys: ['name', 'admission_number'],
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true),
            RFilter(
                param: 'class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true)
          ],
          fields: readOnly([
            const RField(key: 'admission_number', label: 'Admission no.'),
            const RField(key: 'className', label: 'Class'),
            const RField(key: 'sectionName', label: 'Section'),
            const RField(
                key: 'fatherPhone|father_phone',
                label: 'Father phone',
                kind: RKind.phone),
            const RField(key: 'route_name', label: 'Route'),
            const RField(
                key: 'sum:feeDetails.finalAmountDue',
                label: 'Academic due',
                kind: RKind.money),
            const RField(
                key: 'sum:feeDetails.finalVanAmountDue',
                label: 'Transport due',
                kind: RKind.money),
            const RField(
                key: 'sum:feeDetails.totalFeeReceived+totalVanFeeReceived',
                label: 'Received',
                kind: RKind.money)
          ]),
          summaries: [
            const RSummary(label: 'Students', key: null),
            const RSummary(
                label: 'Total due',
                key: 'sum:feeDetails.finalAmountDue+finalVanAmountDue',
                kind: RKind.money)
          ],
          note: 'Open a student to see the due for every fee head.'),
      roles: {AppRoles.accounts, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/school-fee-summary',
          title: 'Session Summary',
          symbol: Icons.assessment_rounded,
          listPath: '/feedue/school-fee-summary',
          titleKey: 'fee_heading',
          subtitleKeys: ['studentsPending', 'studentsPaidFull'],
          trailingKey: 'totalRemainingDue',
          trailingKind: RKind.money,
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true)
          ],
          fields: readOnly([
            const RField(
                key: 'totalDue', label: 'Total due', kind: RKind.money),
            const RField(
                key: 'totalReceived', label: 'Received', kind: RKind.money),
            const RField(
                key: 'totalConcession', label: 'Concession', kind: RKind.money),
            const RField(
                key: 'totalRemainingDue',
                label: 'Remaining',
                kind: RKind.money),
            const RField(
                key: 'studentsPaidFull',
                label: 'Paid in full',
                kind: RKind.number),
            const RField(
                key: 'studentsPaidPartial',
                label: 'Paid partly',
                kind: RKind.number),
            const RField(
                key: 'studentsPending', label: 'Pending', kind: RKind.number),
            const RField(
                key: 'vanFeeReceived',
                label: 'Transport received',
                kind: RKind.money),
            const RField(
                key: 'vanStudents',
                label: 'Transport students',
                kind: RKind.number)
          ]),
          summaries: [
            const RSummary(
                label: 'Total due', key: 'totalDue', kind: RKind.money),
            const RSummary(
                label: 'Received', key: 'totalReceived', kind: RKind.money),
            const RSummary(
                label: 'Concession', key: 'totalConcession', kind: RKind.money),
            const RSummary(
                label: 'Remaining', key: 'totalRemainingDue', kind: RKind.money)
          ],
          note:
              'WhatsApp due reminders from this page are not available on mobile.'),
      roles: {AppRoles.accounts, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-fee-head-collection',
          title: 'Fee Head Collection',
          symbol: Icons.table_chart_rounded,
          listPath: '/student-fee-head-collection',
          listKeys: ['rows'],
          titleKey: 'studentName',
          subtitleKeys: ['admissionNumber', 'className', 'sectionName'],
          trailingKey: 'totals.grandTotal',
          trailingKind: RKind.money,
          searchKeys: ['studentName', 'admissionNumber'],
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true),
            RFilter(
                param: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RFilter(
                param: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections)),
            const RFilter(param: 'from_date', label: 'From', kind: RKind.date),
            const RFilter(param: 'to_date', label: 'To', kind: RKind.date)
          ],
          fields: readOnly([
            const RField(key: 'admissionNumber', label: 'Admission no.'),
            const RField(key: 'className', label: 'Class'),
            const RField(key: 'sectionName', label: 'Section'),
            const RField(
                key: 'fatherPhone', label: 'Father phone', kind: RKind.phone),
            const RField(
                key: 'totals.totalReceived',
                label: 'Received',
                kind: RKind.money),
            const RField(
                key: 'totals.totalConcession',
                label: 'Concession',
                kind: RKind.money),
            const RField(
                key: 'totals.grandTotal',
                label: 'Grand total',
                kind: RKind.money)
          ]),
          summaries: [
            const RSummary(label: 'Students', key: null),
            const RSummary(
                label: 'Received',
                key: 'totals.totalReceived',
                kind: RKind.money)
          ],
          exportPath: '/student-fee-head-collection/pdf'),
      roles: {AppRoles.accounts, AppRoles.superadmin})
];
