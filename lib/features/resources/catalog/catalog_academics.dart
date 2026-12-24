// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';

/// The server stores a teacher's user id. `id` in this list is the employee's
/// id, which can belong to somebody else's user account.
const RSource teacherSource = RSource(
    path: '/teachers',
    value: 'user_id',
    label: 'name|user.name|employee.name|full_name',
    detail: 'email');

const RSource studentSearch = RSource(
    path: '/students/search',
    query: {'limit': '20'},
    label: 'name',
    detail: 'admission_number');

final List<ResourceEntry> academics = [
  const ResourceEntry(
      spec: ResourceSpec(
          route: '/classes',
          title: 'Classes',
          symbol: Icons.layers_rounded,
          listPath: '/classes',
          listQuery: {'withSections': 'true'},
          titleKey: 'class_name|name',
          subtitleKeys: ['Sections|sections'],
          fields: [
            RField(key: 'class_name', label: 'Class name', required: true),
            RField(key: 'Sections|sections', label: 'Sections', inForm: false),
            RField(
                key: 'Sections|sections',
                label: 'Sections (comma-separated, e.g. A, B, C)',
                kind: RKind.list,
                formKey: 'sections',
                inDetail: false,
                placeholder: 'A, B, C')
          ],
          createPath: '/classes',
          updatePath: '/classes/{id}',
          deletePath: '/classes/{id}',
          writeRoles: {AppRoles.superadmin}),
      roles: {
        AppRoles.superadmin,
        AppRoles.teacher,
        AppRoles.departmentHod,
        AppRoles.coordinator
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/subjects',
          title: 'Subjects',
          symbol: Icons.menu_book_rounded,
          listPath: '/subjects',
          listKeys: ['subjects', 'data'],
          subtitleKeys: ['type', 'description'],
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            RField(
                key: 'type',
                label: 'Type',
                kind: RKind.select([
                  RChoice('scholastic', 'Scholastic'),
                  RChoice('co-scholastic', 'Co-Scholastic')
                ])),
            const RField(
                key: 'description', label: 'Description', kind: RKind.multiline)
          ],
          createPath: '/subjects',
          updatePath: '/subjects/{id}',
          deletePath: '/subjects/{id}',
          writeRoles: {
            AppRoles.superadmin,
            AppRoles.coordinator,
            AppRoles.examination
          }),
      roles: {
        AppRoles.superadmin,
        AppRoles.coordinator,
        AppRoles.examination,
        AppRoles.teacher,
        AppRoles.departmentHod
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/teacher-assignment',
          title: 'Teacher Assignment',
          symbol: Icons.badge_rounded,
          listPath: '/class-subject-teachers',
          titleKey: 'Teacher.name|teacher.name|Teacher.user.name|teacher_name',
          subtitleKeys: [
            'Class.class_name|class.class_name|class_name',
            'Section.section_name|section.section_name|section_name',
            'Subject.name|subject.name|subject_name'
          ],
          searchKeys: [
            'Teacher.name|teacher.name|teacher_name',
            'Class.class_name|class_name',
            'Subject.name|subject.name|subject_name'
          ],
          fields: [
            RField(
                key: 'Class.class_name|class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key: 'Section.section_name|section.section_name|section_id',
                label: 'Section',
                kind: RKind.lookup(sections),
                required: true,
                formKey: 'section_id'),
            RField(
                key: 'Subject.name|subject.name|subject_id',
                label: 'Subject',
                kind: RKind.lookup(subjects),
                required: true,
                formKey: 'subject_id'),
            RField(
                key: 'Teacher.name|teacher.name|teacher_id',
                label: 'Teacher',
                kind: RKind.lookup(teacherSource),
                required: true,
                formKey: 'teacher_id')
          ],
          createPath: '/class-subject-teachers',
          updatePath: '/class-subject-teachers/{id}',
          deletePath: '/class-subject-teachers/{id}'),
      roles: academic),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/incharge-assignment',
          title: 'Incharge Assignment',
          symbol: Icons.how_to_reg_rounded,
          listPath: '/incharges/all',
          titleKey: 'Teacher.name|teacher.name|teacher.user.name|teacher_name',
          subtitleKeys: [
            'Class.class_name|class.class_name|class_name',
            'Section.section_name|section.section_name|section_name'
          ],
          fields: [
            RField(
                key: 'Class.class_name|class.class_name|classId',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'classId'),
            RField(
                key: 'Section.section_name|section.section_name|sectionId',
                label: 'Section',
                kind: RKind.lookup(sections),
                required: true,
                formKey: 'sectionId'),
            RField(
                key: 'Teacher.name|teacher.name|teacherId',
                label: 'Teacher',
                kind: RKind.lookup(teacherSource),
                required: true,
                formKey: 'teacherId')
          ],
          createPath: '/incharges/assign',
          updatePath: '/incharges/update/{id}',
          deletePath: '/incharges/remove/{id}'),
      roles: examRoles),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/holiday-marking',
          title: 'Holiday Marking',
          symbol: Icons.wb_sunny_rounded,
          listPath: '/holidays',
          titleKey: 'description',
          subtitleKeys: [
            'date|holiday_date',
            'Class.class_name|class.class_name|className'
          ],
          filters: [
            const RFilter(
                param: 'startDate',
                label: 'From',
                kind: RKind.date,
                defaultValue: 'monthStart'),
            const RFilter(param: 'endDate', label: 'To', kind: RKind.date)
          ],
          fields: [
            const RField(
                    key: 'date|holiday_date',
                    label: 'Date',
                    kind: RKind.date,
                    required: true,
                    formKey: 'date')
                .editOnly(),
            RField(
                    key: 'Class.class_name|class.class_name|classId',
                    label: 'Class',
                    kind: RKind.lookup(classes),
                    required: true,
                    formKey: 'classId')
                .editOnly(),
            RField(
                    key: 'classIds',
                    label: 'Classes',
                    kind: RKind.multiLookup(classes),
                    required: true,
                    inDetail: false)
                .createOnly(),
            const RField(
                    key: 'startDate',
                    label: 'From',
                    kind: RKind.date,
                    required: true,
                    inDetail: false)
                .createOnly(),
            const RField(
                    key: 'endDate',
                    label: 'To',
                    kind: RKind.date,
                    required: true,
                    inDetail: false)
                .createOnly(),
            const RField(
                key: 'description', label: 'Description', required: true)
          ],
          createPath: '/holidays',
          updatePath: '/holidays/{id}',
          deletePath: '/holidays/{id}'),
      roles: academic),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/roll-numbers',
          title: 'Roll Numbers',
          symbol: Icons.pin_rounded,
          listPath: '/student-roll/roll-numbers',
          listKeys: ['students', 'data'],
          titleKey: 'name',
          subtitleKeys: [
            'admission_number',
            'class_name|Class.class_name',
            'section_name|Section.section_name'
          ],
          trailingKey: 'roll_number',
          filters: [
            RFilter(
                param: 'showHidden',
                label: 'Show',
                kind: RKind.select(
                    [RChoice('false', 'Visible'), RChoice('true', 'Hidden')]),
                defaultValue: 'false')
          ],
          fields: [
            const RField(key: 'name', label: 'Student', inForm: false),
            const RField(
                key: 'admission_number', label: 'Admission no.', inForm: false),
            const RField(
                key: 'roll_number', label: 'Roll number', inForm: false)
          ],
          actions: [
            const RAction(
                title: 'Change Roll Number',
                symbol: Icons.tag_rounded,
                path: '/student-roll/roll-numbers/update',
                inputs: [
                  RField(
                      key: 'roll_number',
                      label: 'New roll number',
                      kind: RKind.number,
                      required: true)
                ],
                wrapKey: 'updates',
                idAs: 'id'),
            const RAction(
                title: 'Toggle Visibility',
                symbol: Icons.visibility_off_rounded,
                method: 'PUT',
                path: '/student-roll/{id}/toggle-visibility')
          ]),
      roles: {
        AppRoles.examination,
        AppRoles.teacher,
        AppRoles.departmentHod,
        AppRoles.coordinator,
        AppRoles.superadmin
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-user-accounts',
          title: 'Student User Accounts',
          symbol: Icons.manage_accounts_rounded,
          listPath: '/users/students',
          listQuery: {'page': '1', 'limit': '500'},
          listKeys: ['students', 'data', 'rows'],
          titleKey: 'name',
          subtitleKeys: [
            'admission_number',
            'user.username|username',
            'class_name|Class.class_name'
          ],
          statusKey: 'user.status|status',
          filters: [
            RFilter(
                param: 'class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true),
            RFilter(
                param: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections))
          ],
          fields: [
            const RField(key: 'name', label: 'Student', inForm: false),
            const RField(
                key: 'admission_number', label: 'Admission no.', inForm: false),
            const RField(
                key: 'user.username|username', label: 'Username', inForm: false)
          ],
          actions: [
            const RAction(
                title: 'Disable Login',
                symbol: Icons.person_off_rounded,
                method: 'PUT',
                path: '/users/{user.id|user_id}/disable',
                destructive: true,
                inputs: [
                  RField(key: 'reason', label: 'Reason', required: true)
                ]),
            const RAction(
                title: 'Enable Login',
                symbol: Icons.how_to_reg_rounded,
                method: 'PUT',
                path: '/users/{user.id|user_id}/enable')
          ]),
      roles: academic),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/monthly-attendance-register',
          title: 'Monthly Attendance Register',
          symbol: Icons.table_chart_rounded,
          listPath: '/attendance/monthly-register',
          listKeys: ['students'],
          titleKey: 'name',
          subtitleKeys: [
            'roll_number',
            'admission_number',
            'totals.present',
            'totals.absent'
          ],
          trailingKey: 'attendance_percentage',
          trailingKind: RKind.percent,
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions)),
            RFilter(
                param: 'class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true),
            RFilter(
                param: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections),
                required: true),
            RFilter(
                param: 'month',
                label: 'Month',
                kind: RKind.select(monthChoices),
                required: true,
                defaultValue: 'thisMonthNumber'),
            const RFilter(
                param: 'year',
                label: 'Year',
                kind: RKind.number,
                required: true,
                defaultValue: 'thisYear')
          ],
          fields: readOnly([
            const RField(key: 'name', label: 'Student'),
            const RField(key: 'roll_number', label: 'Roll'),
            const RField(key: 'admission_number', label: 'Admission no.'),
            const RField(key: 'father_name', label: 'Father'),
            const RField(
                key: 'totals.marked', label: 'Marked', kind: RKind.number),
            const RField(
                key: 'totals.present', label: 'Present', kind: RKind.number),
            const RField(
                key: 'totals.absent', label: 'Absent', kind: RKind.number),
            const RField(
                key: 'totals.leave', label: 'Leave', kind: RKind.number),
            const RField(key: 'totals.late', label: 'Late', kind: RKind.number),
            const RField(
                key: 'attendance_percentage',
                label: 'Month %',
                kind: RKind.percent),
            const RField(
                key: 'cumulative_totals.attendance_percentage',
                label: 'Till month %',
                kind: RKind.percent)
          ]),
          summaries: [const RSummary(label: 'Students', key: null)]),
      roles: {AppRoles.coordinator, AppRoles.superadmin, AppRoles.principal}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/attendance-calendar',
          title: 'Attendance Calendar',
          symbol: Icons.event_available_rounded,
          listPath: '/attendance/date/{date}/{class_id}',
          titleKey: 'student.name|Student.name|name',
          subtitleKeys: [
            'student.admission_number|Student.admission_number|admission_number',
            'remarks'
          ],
          statusKey: 'status',
          filters: [
            const RFilter(
                param: 'date',
                label: 'Date',
                kind: RKind.date,
                required: true,
                defaultValue: 'today'),
            RFilter(
                param: 'class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true)
          ],
          fields: readOnly([
            const RField(
                key: 'student.name|Student.name|name', label: 'Student'),
            const RField(key: 'status', label: 'Status', kind: RKind.status),
            const RField(key: 'remarks', label: 'Remarks')
          ]),
          summaries: [const RSummary(label: 'Records', key: null)]),
      roles: {AppRoles.teacher, AppRoles.departmentHod, AppRoles.coordinator}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/disciplinary-actions',
          title: 'Disciplinary Actions',
          symbol: Icons.gpp_maybe_rounded,
          listPath: '/discipline',
          listQuery: {'page': '1', 'pageSize': '200'},
          listKeys: ['items', 'data'],
          titleKey: 'student.name|Student.name|student_name',
          subtitleKeys: ['category', 'severity', 'incident_date'],
          statusKey: 'status',
          filters: [
            RFilter(
                param: 'status',
                label: 'Status',
                kind: RKind.select(humanChoices([
                  'reported',
                  'under_review',
                  'notice_issued',
                  'closed',
                  'cancelled'
                ]))),
            RFilter(
                param: 'severity',
                label: 'Severity',
                kind: RKind.select(disciplineSeverity)),
            const RFilter(param: 'fromDate', label: 'From', kind: RKind.date),
            const RFilter(param: 'toDate', label: 'To', kind: RKind.date)
          ],
          fields: [
            RField(
                key: 'student_id',
                label: 'Student',
                kind: RKind.search(studentSearch, param: 'q'),
                required: true,
                inDetail: false,
                editable: false,
                inBody: false),
            const RField(
                key: 'student.name|Student.name|student_name',
                label: 'Student',
                inForm: false),
            RField(
                key: 'category',
                label: 'Category',
                kind: RKind.select(humanChoices([
                  'behaviour',
                  'homework',
                  'uniform',
                  'transport',
                  'bullying',
                  'attendance',
                  'other'
                ])),
                required: true),
            RField(
                key: 'severity',
                label: 'Severity',
                kind: RKind.select(disciplineSeverity),
                required: true),
            const RField(
                key: 'incident_date',
                label: 'Incident date',
                kind: RKind.date,
                required: true),
            const RField(key: 'incident_time', label: 'Incident time (HH:MM)'),
            const RField(key: 'location', label: 'Location'),
            const RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline,
                required: true),
            const RField(
                key: 'parent_notified',
                label: 'Parent notified',
                kind: RKind.flag),
            RField(
                key: 'parent_notification_mode',
                label: 'Notified by',
                kind: RKind.select(parentModes)),
            const RField(
                key: 'parent_meeting_date',
                label: 'Parent meeting',
                kind: RKind.date),
            const RField(
                key: 'action_type', label: 'Action taken', inForm: false),
            const RField(
                key: 'action_details', label: 'Action details', inForm: false),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline)
          ],
          createPath: '/discipline/{student_id}',
          updatePath: '/discipline/{id}',
          updateMethod: 'PATCH',
          deletePath: '/discipline/{id}',
          actions: [
            const RAction(
                title: 'Move to Under Review',
                symbol: Icons.visibility_rounded,
                path: '/discipline/{id}/under-review',
                confirm: 'Move this record to Under Review?',
                visibleKey: 'status',
                visibleValues: ['reported']),
            RAction(
                title: 'Issue Notice / Action',
                symbol: Icons.mark_email_unread_rounded,
                path: '/discipline/{id}/issue-notice',
                inputs: [
                  RField(
                      key: 'action_type',
                      label: 'Action',
                      kind: RKind.select(humanChoices([
                        'none',
                        'verbal_warning',
                        'written_warning',
                        'parent_call',
                        'parent_meeting',
                        'suspension',
                        'expulsion',
                        'other'
                      ])),
                      required: true),
                  const RField(
                      key: 'parent_notified',
                      label: 'Parent notified',
                      kind: RKind.flag),
                  RField(
                      key: 'parent_notification_mode',
                      label: 'Notified by',
                      kind: RKind.select(parentModes)),
                  const RField(
                      key: 'parent_meeting_date',
                      label: 'Parent meeting',
                      kind: RKind.date),
                  const RField(
                      key: 'action_details',
                      label: 'Action details',
                      kind: RKind.multiline),
                  const RField(
                      key: 'remarks', label: 'Remarks', kind: RKind.multiline)
                ],
                visibleKey: 'status',
                visibleValues: ['reported', 'under_review']),
            const RAction(
                title: 'Close Record',
                symbol: Icons.verified_rounded,
                path: '/discipline/{id}/close',
                confirm: 'This will mark the record as CLOSED.',
                visibleKey: 'status',
                visibleValues: ['reported', 'under_review', 'notice_issued']),
            const RAction(
                title: 'Cancel Record',
                symbol: Icons.cancel_outlined,
                path: '/discipline/{id}/cancel',
                confirm: 'Cancel this disciplinary record?',
                destructive: true,
                visibleKey: 'status',
                visibleValues: ['reported', 'under_review', 'notice_issued']),
            const RAction(
                title: 'Record PDF',
                symbol: Icons.picture_as_pdf_outlined,
                method: 'GET',
                path: '/discipline/{id}/pdf',
                opensFile: true)
          ],
          deleteRoles: {AppRoles.superadmin},
          readOnlyRoles: {AppRoles.coordinator, AppRoles.principal}),
      roles: {AppRoles.coordinator, AppRoles.principal, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-leadership',
          title: 'Student Leadership & Council',
          symbol: Icons.workspace_premium_rounded,
          listPath: '/student-leadership/appointments',
          listKeys: ['appointments'],
          titleKey: 'student.name|Student.name|student_name',
          subtitleKeys: [
            'position.title|Position.title|position_title',
            'house.name|wing.name',
            'start_date'
          ],
          statusKey: 'status',
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(const RSource(
                    path: '/student-leadership/bootstrap',
                    label: 'name',
                    keys: ['sessions'])),
                required: true)
          ],
          fields: [
            RField(
                key: 'student_id',
                label: 'Student',
                kind: RKind.search(
                    const RSource(
                        path: '/student-leadership/students',
                        label: 'name',
                        detail: 'admission_number',
                        keys: ['students', 'data']),
                    param: 'search'),
                required: true,
                inDetail: false,
                editable: false),
            const RField(
                key: 'student.name|Student.name|student_name',
                label: 'Student',
                inForm: false),
            RField(
                key: 'position.title|Position.title|position_id',
                label: 'Position',
                kind: RKind.lookup(const RSource(
                    path: '/student-leadership/bootstrap',
                    label: 'title|name',
                    keys: ['positions'])),
                required: true,
                formKey: 'position_id'),
            RField(
                key: 'wing.name|wing_id',
                label: 'Wing',
                kind: RKind.lookup(const RSource(
                    path: '/student-leadership/bootstrap',
                    label: 'name',
                    keys: ['wings'])),
                formKey: 'wing_id'),
            RField(
                key: 'house.name|house_id',
                label: 'House',
                kind: RKind.lookup(const RSource(
                    path: '/student-leadership/bootstrap',
                    label: 'name|house_name',
                    keys: ['houses'])),
                formKey: 'house_id'),
            const RField(
                key: 'start_date', label: 'Start date', kind: RKind.date),
            const RField(key: 'end_date', label: 'End date', kind: RKind.date),
            const RField(key: 'selection_method', label: 'Selection method'),
            const RField(
                key: 'appointment_note', label: 'Note', kind: RKind.multiline)
          ],
          createPath: '/student-leadership/appointments',
          actions: [
            const RAction(
                title: 'Add Duty',
                symbol: Icons.checklist_rounded,
                path: '/student-leadership/appointments/{id}/duties',
                inputs: [
                  RField(key: 'title', label: 'Duty', required: true),
                  RField(
                      key: 'description',
                      label: 'Details',
                      kind: RKind.multiline),
                  RField(key: 'due_date', label: 'Due', kind: RKind.date)
                ]),
            const RAction(
                title: 'End Appointment',
                symbol: Icons.stop_circle_outlined,
                path: '/student-leadership/appointments/{id}/end',
                destructive: true,
                inputs: [RField(key: 'end_reason', label: 'Reason')]),
            const RAction(
                title: 'Certificate PDF',
                symbol: Icons.picture_as_pdf_outlined,
                method: 'GET',
                path: '/student-leadership/appointments/{id}/certificate.pdf',
                opensFile: true)
          ],
          exportPath: '/student-leadership/council.pdf',
          exportLabel: 'Council PDF'),
      roles: {AppRoles.coordinator, AppRoles.principal, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-leadership/wings',
          title: 'Council Wings',
          symbol: Icons.window_rounded,
          listPath: '/student-leadership/bootstrap',
          listKeys: ['wings'],
          titleKey: 'name',
          subtitleKeys: ['code', 'description'],
          statusKey: 'active',
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(key: 'code', label: 'Code'),
            const RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(
                key: 'eligible_class_ids',
                label: 'Eligible classes',
                kind: RKind.multiLookup(classes)),
            const RField(key: 'active', label: 'Active', kind: RKind.flag)
                .editOnly()
          ],
          createPath: '/student-leadership/wings',
          updatePath: '/student-leadership/wings/{id}',
          updateMethod: 'PATCH'),
      roles: {AppRoles.coordinator, AppRoles.principal, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-leadership/positions',
          title: 'Council Positions',
          symbol: Icons.badge_rounded,
          listPath: '/student-leadership/bootstrap',
          listKeys: ['positions'],
          titleKey: 'name',
          subtitleKeys: ['scope_type', 'gender_restriction'],
          statusKey: 'active',
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(key: 'code', label: 'Code'),
            RField(
                key: 'scope_type',
                label: 'Scope',
                kind: RKind.select([
                  RChoice('school', 'School'),
                  RChoice('wing', 'Wing'),
                  RChoice('house', 'House'),
                  RChoice('house_wing', 'House + Wing')
                ]),
                required: true),
            RField(
                key: 'gender_restriction',
                label: 'Gender',
                kind: RKind.select([
                  RChoice('any', 'Any'),
                  RChoice('male', 'Male'),
                  RChoice('female', 'Female'),
                  RChoice('other', 'Other')
                ])),
            const RField(
                key: 'max_holders_per_scope',
                label: 'Max holders per scope',
                kind: RKind.number),
            RField(
                key: 'eligible_class_ids',
                label: 'Eligible classes',
                kind: RKind.multiLookup(classes)),
            const RField(key: 'active', label: 'Active', kind: RKind.flag)
                .editOnly()
          ],
          createPath: '/student-leadership/positions',
          updatePath: '/student-leadership/positions/{id}',
          updateMethod: 'PATCH'),
      roles: {AppRoles.coordinator, AppRoles.principal, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-health',
          title: 'Student Health & Growth',
          symbol: Icons.health_and_safety_rounded,
          listPath: '/student-health/students',
          listKeys: ['students'],
          titleKey: 'name',
          subtitleKeys: [
            'admission_number',
            'class_name|Class.class_name',
            'section_name|Section.section_name'
          ],
          filters: [
            RFilter(
                param: 'class_id',
                label: 'Class',
                kind: RKind.lookup(const RSource(
                    path: '/student-health/classes',
                    label: 'class_name|name',
                    keys: ['classes', 'data']))),
            RFilter(
                param: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections)),
            const RFilter(param: 'search', label: 'Search')
          ],
          fields: readOnly([
            const RField(key: 'name', label: 'Student'),
            const RField(key: 'admission_number', label: 'Admission no.'),
            const RField(
                key: 'profile.blood_group|blood_group', label: 'Blood group'),
            const RField(
                key: 'profile.allergies|allergies', label: 'Allergies'),
            const RField(
                key: 'latest_measurement.height_cm|height_cm',
                label: 'Height (cm)',
                kind: RKind.number),
            const RField(
                key: 'latest_measurement.weight_kg|weight_kg',
                label: 'Weight (kg)',
                kind: RKind.number),
            const RField(
                key: 'latest_measurement.bmi|bmi',
                label: 'BMI',
                kind: RKind.number)
          ]),
          actions: [
            const RAction(
                title: 'Add Measurement',
                symbol: Icons.straighten_rounded,
                path: '/student-health/students/{id}/measurements',
                inputs: [
                  RField(
                      key: 'measurement_date',
                      label: 'Date',
                      kind: RKind.date,
                      required: true),
                  RField(
                      key: 'height_cm',
                      label: 'Height (cm)',
                      kind: RKind.number),
                  RField(
                      key: 'weight_kg',
                      label: 'Weight (kg)',
                      kind: RKind.number),
                  RField(key: 'notes', label: 'Notes', kind: RKind.multiline)
                ]),
            RAction(
                title: 'Add Screening',
                symbol: Icons.medical_services_rounded,
                path: '/student-health/students/{id}/screenings',
                inputs: [
                  const RField(
                      key: 'screening_date',
                      label: 'Date',
                      kind: RKind.date,
                      required: true),
                  const RField(
                      key: 'screening_type',
                      label: 'Screening',
                      placeholder: 'General Health Screening'),
                  RField(
                      key: 'dental_status',
                      label: 'Dental',
                      kind: RKind.select(healthStatus)),
                  RField(
                      key: 'vision_status',
                      label: 'Vision',
                      kind: RKind.select(healthStatus)),
                  RField(
                      key: 'hearing_status',
                      label: 'Hearing',
                      kind: RKind.select(healthStatus)),
                  RField(
                      key: 'general_status',
                      label: 'General',
                      kind: RKind.select(healthStatus)),
                  const RField(
                      key: 'followup_recommended',
                      label: 'Follow-up recommended',
                      kind: RKind.flag),
                  const RField(
                      key: 'followup_notes',
                      label: 'Follow-up notes',
                      kind: RKind.multiline)
                ]),
            const RAction(
                title: 'Verify Profile',
                symbol: Icons.verified_user_outlined,
                path: '/student-health/students/{id}/profile/verify'),
            const RAction(
                title: 'Health Card PDF',
                symbol: Icons.picture_as_pdf_outlined,
                method: 'GET',
                path: '/student-health/students/{id}/health-card.pdf',
                opensFile: true)
          ]),
      roles: {AppRoles.principal, AppRoles.superadmin, AppRoles.healthStaff})
];

final List<RChoice> disciplineSeverity =
    humanChoices(['low', 'medium', 'high', 'critical']);

final List<RChoice> parentModes = humanChoices([
  'none',
  'note_in_diary',
  'sms',
  'call',
  'meeting',
  'app_notification',
  'email',
  'multiple'
]);

final List<RChoice> healthStatus = [
  RChoice('normal', 'Normal'),
  RChoice('review_advised', 'Review advised'),
  RChoice('not_checked', 'Not checked')
];
