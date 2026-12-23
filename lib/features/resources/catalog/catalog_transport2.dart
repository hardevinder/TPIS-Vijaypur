// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';
import 'catalog_academics.dart';
import 'catalog_admin.dart';

final List<RChoice> staffTypes = [
  RChoice('driver', 'Driver'),
  RChoice('conductor', 'Conductor')
];

final List<RChoice> userStatuses = [
  RChoice('active', 'Active'),
  RChoice('disabled', 'Disabled')
];

final List<RChoice> staffStatuses = [
  RChoice('active', 'Active'),
  RChoice('inactive', 'Inactive')
];

final List<RChoice> transportExpenseCategories = [
  RChoice('fuel', 'Fuel'),
  RChoice('repair', 'Repair'),
  RChoice('service', 'Service'),
  RChoice('salary', 'Driver / Conductor Salary'),
  RChoice('insurance', 'Insurance'),
  RChoice('permit_tax', 'Permit / Tax'),
  RChoice('tyres_spares', 'Tyres / Spare Parts'),
  RChoice('toll_parking', 'Toll / Parking'),
  RChoice('other', 'Other')
];

final Set<String> transportManagers = {AppRoles.transport, AppRoles.superadmin};

final List<ResourceEntry> transportPages = [
  ResourceEntry(
      spec: ResourceSpec(
          route: '/transport-staff',
          title: 'Transport Staff',
          symbol: Icons.badge_rounded,
          listPath: '/transport-staff',
          listKeys: ['staff', 'data'],
          titleKey: 'user.name|name',
          subtitleKeys: ['staff_type', 'user.username', 'phone'],
          statusKey: 'status',
          searchKeys: [
            'user.name',
            'user.username',
            'phone',
            'license_no',
            'staff_type'
          ],
          fields: [
            RField(
                key: 'staff_type',
                label: 'Staff type',
                kind: RKind.select(staffTypes),
                required: true),
            const RField(
                key: 'user.username',
                label: 'Username',
                required: true,
                formKey: 'username',
                editable: false),
            const RField(
                key: 'user.name',
                label: 'Name',
                required: true,
                formKey: 'name'),
            const RField(
                key: 'user.email',
                label: 'Email',
                kind: RKind.email,
                formKey: 'email'),
            const RField(
                key: 'password',
                label: 'Password (e.g. last 4 of phone + @123)',
                kind: RKind.password,
                required: true,
                inDetail: false,
                editable: false),
            const RField(key: 'phone', label: 'Phone', kind: RKind.phone),
            const RField(key: 'aadhaar_no', label: 'Aadhaar no.'),
            const RField(
                key: 'address', label: 'Address', kind: RKind.multiline),
            const RField(key: 'license_no', label: 'Licence no.'),
            const RField(
                key: 'license_expiry',
                label: 'Licence expiry',
                kind: RKind.date),
            RField(
                key: 'user.status',
                label: 'Login status',
                kind: RKind.select(userStatuses),
                formKey: 'status'),
            RField(
                key: 'status',
                label: 'Staff status',
                kind: RKind.select(staffStatuses),
                formKey: 'staff_status'),
            const RField(
                key: 'disableReason',
                label: 'Disable reason (when login disabled)',
                inDetail: false)
          ],
          createPath: '/transport-staff',
          updatePath: '/transport-staff/{id}',
          deletePath: '/transport-staff/{id}',
          actions: [
            const RAction(
                title: 'Reset password',
                symbol: Icons.key_rounded,
                method: 'PATCH',
                path: '/transport-staff/{id}/password',
                inputs: [
                  RField(
                      key: 'password',
                      label: 'New password (min 4)',
                      kind: RKind.password,
                      required: true)
                ]),
            const RAction(
                title: 'Delete profile and login',
                symbol: Icons.person_off_rounded,
                method: 'DELETE',
                path: '/transport-staff/{id}?deleteUser=true',
                confirm:
                    'Deletes this staff profile and the user login account.',
                destructive: true)
          ],
          writeRoles: transportManagers,
          deleteRoles: transportManagers,
          note:
              'Delete removes only the staff profile; use “Delete profile and login” to also remove the user account.'),
      roles: {
        AppRoles.transport,
        AppRoles.superadmin,
        AppRoles.principal,
        AppRoles.accounts
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/transport-expenses',
          title: 'Transport Expenses',
          symbol: Icons.local_gas_station_rounded,
          listPath: '/transport-expenses',
          listKeys: ['expenses'],
          titleKey: 'vendor|category',
          subtitleKeys: ['category', 'expense_date', 'payment_mode'],
          trailingKey: 'amount',
          trailingKind: RKind.money,
          statusKey: 'status',
          searchKeys: ['vendor', 'category', 'reference_no', 'description'],
          filters: [
            RFilter(
                param: 'status',
                label: 'Status',
                kind: RKind.select([
                  RChoice('active', 'Active'),
                  RChoice('cancelled', 'Cancelled')
                ]),
                defaultValue: 'active'),
            RFilter(
                param: 'category',
                label: 'Category',
                kind: RKind.select(transportExpenseCategories)),
            RFilter(
                param: 'bus_id', label: 'Vehicle', kind: RKind.lookup(buses)),
            RFilter(
                param: 'transportation_id',
                label: 'Route',
                kind: RKind.lookup(transportations)),
            const RFilter(param: 'date_from', label: 'From', kind: RKind.date),
            const RFilter(param: 'date_to', label: 'To', kind: RKind.date),
            const RFilter(param: 'search', label: 'Search')
          ],
          fields: [
            const RField(
                key: 'expense_date',
                label: 'Date',
                kind: RKind.date,
                required: true),
            RField(
                key: 'category',
                label: 'Category',
                kind: RKind.select(transportExpenseCategories),
                required: true),
            const RField(
                key: 'amount',
                label: 'Amount',
                kind: RKind.money,
                required: true),
            RField(
                key: 'bus_id',
                label: 'Vehicle',
                kind: RKind.lookup(buses),
                required: true),
            RField(
                key: 'transportation_id',
                label: 'Route',
                kind: RKind.lookup(transportations),
                required: true),
            RField(
                key: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions)),
            const RField(key: 'vendor', label: 'Vendor'),
            const RField(key: 'payment_mode', label: 'Payment mode'),
            const RField(key: 'reference_no', label: 'Reference no.'),
            const RField(
                key: 'odometer_reading',
                label: 'Odometer reading',
                kind: RKind.number),
            const RField(
                key: 'fuel_quantity',
                label: 'Fuel quantity (L)',
                kind: RKind.number),
            const RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(
                key: 'bill',
                label: 'Bill image / PDF',
                kind: RKind.file(RAccept.document),
                inDetail: false),
            const RField(key: 'bill_url', label: 'Bill', inForm: false),
            const RField(
                key: 'cancel_reason', label: 'Cancel reason', inForm: false)
          ],
          createPath: '/transport-expenses',
          updatePath: '/transport-expenses/{id}',
          actions: [
            const RAction(
                title: 'Cancel expense',
                symbol: Icons.cancel_outlined,
                path: '/transport-expenses/{id}/cancel',
                confirm:
                    'The expense is kept for audit but excluded from totals.',
                destructive: true,
                inputs: [
                  RField(
                      key: 'reason',
                      label: 'Cancellation reason',
                      required: true)
                ],
                visibleKey: 'status',
                visibleValues: ['active'])
          ],
          summaries: [
            const RSummary(label: 'Expenses', key: null),
            const RSummary(label: 'Total', key: 'amount', kind: RKind.money)
          ],
          multipart: true),
      roles: {AppRoles.transport, AppRoles.superadmin, AppRoles.accounts}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-transport-fee-head-amounts',
          title: 'Transport Fee Overrides',
          symbol: Icons.currency_rupee_rounded,
          listPath: '/student-transport-fee-head-amounts',
          titleKey: 'Student.name',
          subtitleKeys: [
            'Student.admission_number',
            'FeeHeading.fee_heading',
            'Session.name'
          ],
          trailingKey: 'amount',
          trailingKind: RKind.money,
          searchKeys: [
            'Student.name',
            'Student.admission_number',
            'FeeHeading.fee_heading'
          ],
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions)),
            RFilter(
                param: 'fee_head_id',
                label: 'Fee head',
                kind: RKind.lookup(feeHeadings)),
            const RFilter(param: 'q', label: 'Search')
          ],
          fields: [
            RField(
                key: 'student_id',
                label: 'Student',
                kind: RKind.search(studentSearch, param: 'q'),
                required: true,
                inDetail: false,
                editable: false),
            RField(
                key: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true,
                inDetail: false),
            RField(
                key: 'fee_head_id',
                label: 'Fee head',
                kind: RKind.lookup(feeHeadings),
                required: true,
                inDetail: false),
            const RField(
                key: 'amount',
                label: 'Amount',
                kind: RKind.money,
                required: true),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline)
          ],
          createPath: '/student-transport-fee-head-amounts/upsert',
          updatePath: '/student-transport-fee-head-amounts/upsert',
          updateMethod: 'POST',
          deletePath: '/student-transport-fee-head-amounts/{id}',
          note:
              'Saving the same student, session and fee head again updates the existing override (upsert).'),
      roles: {AppRoles.transport, AppRoles.superadmin, AppRoles.accounts}),
  const ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/religion-gender',
          title: 'Religion & Gender Report',
          symbol: Icons.groups_rounded,
          listPath: '/student-caste-report/caste-gender-report',
          listKeys: ['religionMatrix'],
          idKey: 'class_name',
          titleKey: 'class_name',
          subtitleKeys: ['Total.Boys', 'Total.Girls'],
          trailingKey: 'Total.Total',
          fields: [
            ...[
              RField(
                  key: 'Hindu.Total',
                  label: 'Hindu (total)',
                  kind: RKind.number,
                  inForm: false),
              RField(
                  key: 'Sikh.Total',
                  label: 'Sikh (total)',
                  kind: RKind.number,
                  inForm: false),
              RField(
                  key: 'Muslim.Total',
                  label: 'Muslim (total)',
                  kind: RKind.number,
                  inForm: false),
              RField(
                  key: 'Christian.Total',
                  label: 'Christian (total)',
                  kind: RKind.number,
                  inForm: false),
              RField(
                  key: 'Other.Total',
                  label: 'Other (total)',
                  kind: RKind.number,
                  inForm: false)
            ],
            ...[
              RField(
                  key: 'Total.Boys',
                  label: 'Boys',
                  kind: RKind.number,
                  inForm: false),
              RField(
                  key: 'Total.Girls',
                  label: 'Girls',
                  kind: RKind.number,
                  inForm: false),
              RField(
                  key: 'Total.Total',
                  label: 'Total',
                  kind: RKind.number,
                  inForm: false)
            ]
          ],
          summaries: [
            RSummary(label: 'Classes', key: null),
            RSummary(label: 'Students', key: 'Total.Total')
          ]),
      roles: {AppRoles.coordinator, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/employees',
          title: 'Employees',
          symbol: Icons.badge_rounded,
          listPath: '/employees',
          listKeys: ['employees'],
          titleKey: 'name',
          subtitleKeys: ['employee_id', 'designation', 'department.name'],
          statusKey: 'status',
          searchKeys: [
            'name',
            'employee_id',
            'phone',
            'email',
            'designation',
            'department.name'
          ],
          fields: [
            const RField(
                key: 'employee_id', label: 'Employee ID', inForm: false),
            const RField(key: 'name', label: 'Name', required: true),
            const RField(
                key: 'phone',
                label: 'Phone',
                kind: RKind.phone,
                required: true),
            const RField(
                key: 'email',
                label: 'Email',
                kind: RKind.email,
                required: true),
            RField(key: 'gender', label: 'Gender', kind: RKind.select(genders)),
            const RField(key: 'dob', label: 'Date of birth', kind: RKind.date),
            RField(
                key: 'department_id',
                label: 'Department',
                kind: RKind.lookup(departments)),
            const RField(key: 'designation', label: 'Designation'),
            const RField(
                key: 'joining_date', label: 'Joining date', kind: RKind.date),
            const RField(
                key: 'address', label: 'Address', kind: RKind.multiline),
            const RField(key: 'aadhaar_number', label: 'Aadhaar no.'),
            const RField(key: 'pan_number', label: 'PAN'),
            const RField(
                key: 'educational_qualification',
                label: 'Educational qualification'),
            const RField(
                key: 'professional_qualification',
                label: 'Professional qualification'),
            const RField(
                key: 'experience_years',
                label: 'Experience (years)',
                kind: RKind.number),
            const RField(
                key: 'emergency_contact',
                label: 'Emergency contact',
                kind: RKind.phone),
            RField(
                key: 'blood_group',
                label: 'Blood group',
                kind: RKind.select(sameChoices(
                    ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']))),
            RField(
                key: 'marital_status',
                label: 'Marital status',
                kind: RKind.select(
                    sameChoices(['Single', 'Married', 'Divorced', 'Widowed']))),
            const RField(key: 'bank_account_number', label: 'Bank account no.'),
            const RField(key: 'ifsc_code', label: 'IFSC'),
            const RField(key: 'bank_name', label: 'Bank name'),
            const RField(key: 'account_holder_name', label: 'Account holder'),
            RField(
                key: 'status',
                label: 'Status',
                kind: RKind.select([
                  RChoice('enabled', 'Enabled'),
                  RChoice('disabled', 'Disabled')
                ])),
            RField(
                key: 'photo',
                label: 'Photo',
                kind: RKind.file(RAccept.image),
                inDetail: false),
            const RField(
                key: 'userAccount.username',
                label: 'Login username',
                inForm: false)
          ],
          createPath: '/employees',
          updatePath: '/employees/{id}',
          actions: [
            const RAction(
                title: 'Disable',
                symbol: Icons.person_off_rounded,
                method: 'PUT',
                path: '/employees/{id}',
                confirm: 'Disable this employee?',
                destructive: true,
                fixedBody: {'status': 'disabled'},
                visibleKey: 'status',
                visibleValues: ['enabled']),
            const RAction(
                title: 'Enable',
                symbol: Icons.how_to_reg_rounded,
                method: 'PUT',
                path: '/employees/{id}',
                fixedBody: {'status': 'enabled'},
                visibleKey: 'status',
                visibleValues: ['disabled'])
          ],
          summaries: [const RSummary(label: 'Employees', key: null)],
          multipart: true,
          exportPath: '/employees/export-template',
          exportFormat: 'xlsx',
          exportLabel: 'Download import template',
          importPath: '/employees/import'),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/assignments',
          title: 'Assignments',
          symbol: Icons.description_rounded,
          listPath: '/assignments',
          listKeys: ['assignments'],
          titleKey: 'title',
          subtitleKeys: ['Subject.name', 'createdAt'],
          searchKeys: ['title', 'content', 'Subject.name'],
          fields: [
            const RField(key: 'title', label: 'Title', required: true),
            RField(
                key: 'subjectId',
                label: 'Subject',
                kind: RKind.lookup(const RSource(
                    path: '/class-subject-teachers/teacher/class-subjects',
                    value: 'subject.id',
                    label: 'subject.name',
                    detail: 'class.class_name',
                    keys: ['assignments'])),
                required: true,
                inDetail: false),
            const RField(
                key: 'content', label: 'Instructions', kind: RKind.multiline),
            const RField(key: 'youtubeUrl', label: 'YouTube link'),
            RField(
                key: 'files',
                label: 'Attachment',
                kind: RKind.file(RAccept.any),
                inDetail: false),
            const RField(
                key: 'createdAt',
                label: 'Created',
                kind: RKind.dateTime,
                inForm: false)
          ],
          createPath: '/assignments',
          updatePath: '/assignments/{id}',
          deletePath: '/assignments/{id}',
          actions: [
            RAction(
                title: 'Assign to students',
                symbol: Icons.groups_rounded,
                path: '/student-assignments/{id}/assign',
                inputs: [
                  RField(
                      key: 'studentIds',
                      label: 'Students',
                      kind: RKind.multiLookup(const RSource(
                          path: '/teacher-students/students',
                          label: 'name',
                          detail: 'admission_number',
                          keys: ['students'])),
                      required: true)
                ])
          ],
          note: 'Grade submissions in Assignment Marking.',
          multipart: true),
      roles: {AppRoles.teacher}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/admission-syllabus-assignee',
          title: 'Admission Syllabus Assignees',
          symbol: Icons.manage_accounts_rounded,
          listPath: '/admission-syllabus-assignees',
          titleKey: 'AssignedUser.name|AssignedUser.username',
          subtitleKeys: ['ApplyingClass.class_name', 'Subject.name'],
          statusKey: 'status',
          searchKeys: [
            'AssignedUser.name',
            'ApplyingClass.class_name',
            'Subject.name',
            'remarks'
          ],
          fields: [
            RField(
                key: 'applying_class_id',
                label: 'Applying class',
                kind: RKind.lookup(classes),
                required: true,
                inDetail: false),
            RField(
                key: 'subject_id',
                label: 'Subject',
                kind: RKind.lookup(subjects),
                required: true,
                inDetail: false),
            RField(
                key: 'assigned_to',
                label: 'Assigned to',
                kind: RKind.lookup(const RSource(
                    path: '/teachers',
                    value: 'user_id',
                    label: 'name',
                    detail: 'designation',
                    keys: ['teachers'])),
                required: true,
                inDetail: false),
            RField(
                key: 'status',
                label: 'Status',
                kind: RKind.select([
                  RChoice('active', 'Active'),
                  RChoice('inactive', 'Inactive')
                ])),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline)
          ],
          createPath: '/admission-syllabus-assignees',
          updatePath: '/admission-syllabus-assignees/{id}',
          deletePath: '/admission-syllabus-assignees/{id}'),
      roles: {
        AppRoles.superadmin,
        AppRoles.coordinator,
        AppRoles.admission,
        AppRoles.frontoffice
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-transport',
          title: 'Student Transport',
          symbol: Icons.airport_shuttle_rounded,
          listPath: '/student-transport',
          listQuery: {'limit': '500'},
          listKeys: ['data'],
          titleKey: 'Student.name',
          subtitleKeys: [
            'Student.admission_number',
            'Transportation.RouteName',
            'Class.class_name|Student.class_name'
          ],
          statusKey: 'status',
          searchKeys: [
            'Student.name',
            'Student.admission_number',
            'Transportation.RouteName'
          ],
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions)),
            RFilter(
                param: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RFilter(
                param: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections)),
            RFilter(
                param: 'transport_id',
                label: 'Route',
                kind: RKind.lookup(transportations)),
            RFilter(
                param: 'status',
                label: 'Status',
                kind: RKind.select(staffStatuses))
          ],
          fields: [
            RField(
                key: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true),
            RField(
                key: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RField(
                key: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections)),
            RField(
                key: 'Student.name|student_id',
                label: 'Student',
                kind: RKind.search(studentSearch, param: 'q'),
                required: true,
                formKey: 'student_id',
                editable: false),
            RField(
                key: 'Transportation.RouteName|transport_id',
                label: 'Route',
                kind: RKind.lookup(transportations),
                required: true,
                formKey: 'transport_id'),
            const RField(
                key: 'start_date', label: 'Start date', kind: RKind.date),
            const RField(key: 'end_date', label: 'End date', kind: RKind.date),
            RField(
                key: 'status',
                label: 'Status',
                kind: RKind.select(staffStatuses))
          ],
          createPath: '/student-transport',
          updatePath: '/student-transport/{id}',
          deletePath: '/student-transport/{id}',
          actions: [
            const RAction(
                title: 'Deactivate',
                symbol: Icons.pause_circle_outline_rounded,
                method: 'PATCH',
                path: '/student-transport/{id}/status',
                fixedBody: {'status': 'inactive'},
                visibleKey: 'status',
                visibleValues: ['active']),
            const RAction(
                title: 'Activate',
                symbol: Icons.check_circle_outline_rounded,
                method: 'PATCH',
                path: '/student-transport/{id}/status',
                fixedBody: {'status': 'active'},
                visibleKey: 'status',
                visibleValues: ['inactive'])
          ],
          deleteRoles: {AppRoles.superadmin},
          exportPath: '/student-transport/export',
          exportFormat: 'xlsx',
          importPath: '/student-transport/import'),
      roles: {AppRoles.superadmin})
];
