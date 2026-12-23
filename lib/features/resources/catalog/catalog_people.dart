// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';
import 'catalog_academics.dart';

final Set<String> allStaffRoles = {
  AppRoles.teacher,
  AppRoles.departmentHod,
  AppRoles.coordinator,
  AppRoles.principal,
  AppRoles.superadmin,
  AppRoles.accounts,
  AppRoles.hr,
  AppRoles.transport,
  AppRoles.examination,
  AppRoles.frontoffice,
  AppRoles.librarian,
  AppRoles.admission,
  AppRoles.inventoryAdmin,
  AppRoles.storeIncharge,
  AppRoles.labIncharge,
  AppRoles.healthStaff
};

const RSource leaveTypeSource = RSource(
    path: '/employee-leave-types',
    label: 'name',
    keys: ['data', 'leaveTypes', 'rows']);

final List<ResourceEntry> people = [
  ResourceEntry(
      spec: ResourceSpec(
          route: '/my-payslips',
          title: 'My Payslips',
          symbol: Icons.payments_rounded,
          listPath: '/payroll/my-slips',
          listKeys: ['payslips', 'data'],
          titleKey: 'month',
          subtitleKeys: ['working_days', 'loss_of_pay_days'],
          trailingKey: 'net_salary',
          trailingKind: RKind.money,
          statusKey: 'status',
          fields: readOnly([
            const RField(key: 'month', label: 'Month'),
            const RField(
                key: 'working_days', label: 'Working days', kind: RKind.number),
            const RField(
                key: 'loss_of_pay_days',
                label: 'Loss of pay days',
                kind: RKind.number),
            const RField(
                key: 'gross_earnings',
                label: 'Gross earnings',
                kind: RKind.money),
            const RField(
                key: 'total_deductions',
                label: 'Deductions',
                kind: RKind.money),
            const RField(
                key: 'net_salary', label: 'Net salary', kind: RKind.money),
            const RField(key: 'status', label: 'Status', kind: RKind.status)
          ]),
          actions: [
            const RAction(
                title: 'Download Payslip',
                symbol: Icons.picture_as_pdf_outlined,
                method: 'GET',
                path: '/payroll/my-slips/{id}/pdf',
                opensFile: true)
          ]),
      roles: allStaffRoles),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/payroll',
          title: 'Payroll',
          symbol: Icons.currency_rupee_rounded,
          listPath: '/payroll/slips',
          listKeys: ['payslips', 'slips', 'data'],
          titleKey: 'Employee.name|employee.name',
          subtitleKeys: ['Employee.designation|employee.designation', 'month'],
          trailingKey: 'net_salary',
          trailingKind: RKind.money,
          statusKey: 'status',
          filters: [
            const RFilter(
                param: 'month',
                label: 'Month (YYYY-MM)',
                required: true,
                defaultValue: 'thisMonth')
          ],
          fields: readOnly([
            const RField(key: 'Employee.name|employee.name', label: 'Employee'),
            const RField(
                key: 'Employee.employee_id|employee.employee_id',
                label: 'Employee ID'),
            const RField(key: 'month', label: 'Month'),
            const RField(
                key: 'working_days', label: 'Working days', kind: RKind.number),
            const RField(
                key: 'loss_of_pay_days',
                label: 'Loss of pay days',
                kind: RKind.number),
            const RField(
                key: 'gross_earnings', label: 'Gross', kind: RKind.money),
            const RField(
                key: 'total_deductions',
                label: 'Deductions',
                kind: RKind.money),
            const RField(key: 'net_salary', label: 'Net', kind: RKind.money),
            const RField(key: 'status', label: 'Status', kind: RKind.status)
          ]),
          actions: [
            const RAction(
                title: 'Publish',
                symbol: Icons.send_rounded,
                method: 'PATCH',
                path: '/payroll/slips/{id}/status',
                confirm: 'Publish this payslip to the employee?',
                fixedBody: {'status': 'published'},
                visibleKey: 'status',
                visibleValues: ['draft']),
            const RAction(
                title: 'Mark Paid',
                symbol: Icons.verified_rounded,
                method: 'PATCH',
                path: '/payroll/slips/{id}/status',
                confirm: 'Mark this payslip as paid?',
                fixedBody: {'status': 'paid'},
                visibleKey: 'status',
                visibleValues: ['draft', 'published']),
            const RAction(
                title: 'Cancel Payslip',
                symbol: Icons.cancel_outlined,
                method: 'PATCH',
                path: '/payroll/slips/{id}/status',
                confirm: 'Cancel this payslip?',
                destructive: true,
                fixedBody: {'status': 'cancelled'},
                visibleKey: 'status',
                visibleValues: ['draft', 'published']),
            const RAction(
                title: 'Payslip PDF',
                symbol: Icons.picture_as_pdf_outlined,
                method: 'GET',
                path: '/payroll/slips/{id}/pdf',
                opensFile: true)
          ],
          summaries: [
            const RSummary(label: 'Payslips', key: null),
            const RSummary(
                label: 'Net total', key: 'net_salary', kind: RKind.money)
          ],
          toolActions: [
            const RAction(
                title: 'Generate payroll',
                symbol: Icons.settings_suggest_rounded,
                path: '/payroll/generate',
                confirm: 'Generate payslips for every employee for this month?',
                inputs: [
                  RField(
                      key: 'month',
                      label: 'Month (YYYY-MM)',
                      required: true,
                      placeholder: '2026-12'),
                  RField(
                      key: 'publish',
                      label: 'Publish to employees now',
                      kind: RKind.flag),
                  RField(
                      key: 'treat_unmarked_as_absent',
                      label: 'Deduct unmarked attendance',
                      kind: RKind.flag),
                  RField(
                      key: 'short_leave_fraction',
                      label: 'Short leave fraction (e.g. 0.25)',
                      kind: RKind.number,
                      placeholder: '0.25')
                ])
          ]),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/payroll/salary-structures',
          title: 'Salary Structures',
          symbol: Icons.payments_rounded,
          listPath: '/payroll/salary-structures',
          listKeys: ['structures'],
          titleKey: 'Employee.name|employee.name|employee_id',
          subtitleKeys: [
            'Employee.designation|employee.designation',
            'effective_from'
          ],
          trailingKey: 'basic_salary',
          trailingKind: RKind.money,
          fields: [
            const RField(
                key: 'basic_salary', label: 'Basic', kind: RKind.money),
            const RField(key: 'hra', label: 'HRA', kind: RKind.money),
            const RField(
                key: 'conveyance_allowance',
                label: 'Conveyance',
                kind: RKind.money),
            const RField(
                key: 'medical_allowance', label: 'Medical', kind: RKind.money),
            const RField(
                key: 'special_allowance', label: 'Special', kind: RKind.money),
            const RField(
                key: 'other_allowance',
                label: 'Other allowance',
                kind: RKind.money),
            const RField(key: 'pf_employee', label: 'PF', kind: RKind.money),
            const RField(key: 'esi_employee', label: 'ESI', kind: RKind.money),
            const RField(
                key: 'professional_tax',
                label: 'Professional tax',
                kind: RKind.money),
            const RField(key: 'tds', label: 'TDS', kind: RKind.money),
            const RField(
                key: 'other_deduction',
                label: 'Other deduction',
                kind: RKind.money),
            const RField(
                key: 'effective_from',
                label: 'Effective from',
                kind: RKind.date),
            const RField(key: 'notes', label: 'Notes', kind: RKind.multiline)
          ],
          updatePath: '/payroll/salary-structures/{employee_id}',
          updateMethod: 'PUT',
          toolActions: [
            RAction(
                title: 'Set salary structure',
                symbol: Icons.add_circle_outline_rounded,
                method: 'PUT',
                path: '/payroll/salary-structures/{employee_id}',
                inputs: [
                  RField(
                      key: 'employee_id',
                      label: 'Employee',
                      kind: RKind.lookup(const RSource(
                          path: '/employees',
                          label: 'name',
                          detail: 'employee_id',
                          keys: ['employees', 'data'])),
                      required: true,
                      inBody: false),
                  const RField(
                      key: 'basic_salary', label: 'Basic', kind: RKind.money),
                  const RField(key: 'hra', label: 'HRA', kind: RKind.money),
                  const RField(
                      key: 'conveyance_allowance',
                      label: 'Conveyance',
                      kind: RKind.money),
                  const RField(
                      key: 'medical_allowance',
                      label: 'Medical',
                      kind: RKind.money),
                  const RField(
                      key: 'special_allowance',
                      label: 'Special',
                      kind: RKind.money),
                  const RField(
                      key: 'other_allowance',
                      label: 'Other allowance',
                      kind: RKind.money),
                  const RField(
                      key: 'pf_employee', label: 'PF', kind: RKind.money),
                  const RField(
                      key: 'esi_employee', label: 'ESI', kind: RKind.money),
                  const RField(
                      key: 'professional_tax',
                      label: 'Professional tax',
                      kind: RKind.money),
                  const RField(key: 'tds', label: 'TDS', kind: RKind.money),
                  const RField(
                      key: 'other_deduction',
                      label: 'Other deduction',
                      kind: RKind.money),
                  const RField(
                      key: 'effective_from',
                      label: 'Effective from',
                      kind: RKind.date),
                  const RField(
                      key: 'notes', label: 'Notes', kind: RKind.multiline)
                ])
          ]),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/employee-leave-balances',
          title: 'Employee Leave Balances',
          symbol: Icons.edit_calendar_rounded,
          listPath: '/employee-leave-balances',
          titleKey: 'Employee.name|employee.name',
          subtitleKeys: ['LeaveType.name|leaveType.name', 'year'],
          trailingKey: 'current_balance',
          trailingKind: RKind.number,
          fields: [
            RField(
                key: 'Employee.name|employee_id',
                label: 'Employee',
                kind: RKind.lookup(employees),
                required: true,
                formKey: 'employee_id',
                editable: false),
            RField(
                key: 'LeaveType.name|leave_type_id',
                label: 'Leave type',
                kind: RKind.lookup(leaveTypeSource),
                required: true,
                formKey: 'leave_type_id',
                editable: false),
            const RField(
                key: 'year', label: 'Year', kind: RKind.number, required: true),
            const RField(
                key: 'opening_balance', label: 'Opening', kind: RKind.number),
            const RField(key: 'accrued', label: 'Accrued', kind: RKind.number),
            const RField(key: 'used', label: 'Used', kind: RKind.number),
            const RField(
                key: 'carry_forwarded',
                label: 'Carried forward',
                kind: RKind.number),
            const RField(
                key: 'current_balance',
                label: 'Current balance',
                kind: RKind.number)
          ],
          createPath: '/employee-leave-balances',
          updatePath: '/employee-leave-balances/{id}'),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/registrations',
          title: 'Registrations',
          symbol: Icons.person_add_alt_1_rounded,
          listPath: '/registrations',
          listKeys: ['data', 'rows', 'results', 'items', 'registrations'],
          titleKey: 'student_name',
          subtitleKeys: ['registration_no', 'class_applied', 'phone'],
          statusKey: 'status',
          fields: [
            const RField(key: 'registration_no', label: 'Registration no.'),
            const RField(
                key: 'student_name', label: 'Student name', required: true),
            const RField(key: 'father_name', label: 'Father\'s name'),
            const RField(key: 'mother_name', label: 'Mother\'s name'),
            const RField(
                key: 'phone',
                label: 'Phone',
                kind: RKind.phone,
                required: true),
            const RField(key: 'email', label: 'Email', kind: RKind.email),
            const RField(key: 'dob', label: 'Date of birth', kind: RKind.date),
            RField(
                key: 'gender',
                label: 'Gender',
                kind: RKind.select(
                    [RChoice('Male'), RChoice('Female'), RChoice('Other')])),
            const RField(
                key: 'address', label: 'Address', kind: RKind.multiline),
            RField(
                key: 'class_applied',
                label: 'Class applied',
                kind: RKind.lookup(const RSource(
                    path: '/classes',
                    value: 'class_name',
                    label: 'class_name'))),
            RField(
                key: 'academic_session',
                label: 'Academic session',
                kind: RKind.lookup(const RSource(
                    path: '/sessions',
                    value: 'name',
                    label: 'name',
                    keys: ['sessions', 'data']))),
            const RField(
                key: 'registration_date',
                label: 'Registration date',
                kind: RKind.date),
            const RField(
                key: 'registration_fee',
                label: 'Registration fee',
                kind: RKind.money),
            RField(
                key: 'fee_status',
                label: 'Fee status',
                kind: RKind.select(
                    [RChoice('unpaid', 'Unpaid'), RChoice('paid', 'Paid')])),
            const RField(key: 'payment_ref', label: 'Payment reference'),
            RField(
                key: 'status',
                label: 'Status',
                kind: RKind.select(plainChoices(
                    ['registered', 'selected', 'rejected', 'admitted']))),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline)
          ],
          createPath: '/registrations',
          updatePath: '/registrations/{id}',
          deletePath: '/registrations/{id}',
          actions: [
            RAction(
                title: 'Update Status',
                symbol: Icons.flag_rounded,
                method: 'PATCH',
                path: '/registrations/{id}/status',
                inputs: [
                  RField(
                      key: 'status',
                      label: 'Status',
                      kind: RKind.select(plainChoices(
                          ['registered', 'selected', 'rejected', 'admitted'])),
                      required: true),
                  const RField(
                      key: 'remarks', label: 'Remarks', kind: RKind.multiline)
                ]),
            RAction(
                title: 'Record Fee',
                symbol: Icons.currency_rupee_rounded,
                method: 'PATCH',
                path: '/registrations/{id}/fee',
                inputs: [
                  const RField(
                      key: 'registration_fee', label: 'Fee', kind: RKind.money),
                  RField(
                      key: 'fee_status',
                      label: 'Fee status',
                      kind: RKind.select([
                        RChoice('unpaid', 'Unpaid'),
                        RChoice('paid', 'Paid')
                      ]),
                      required: true),
                  const RField(key: 'payment_ref', label: 'Payment reference'),
                  const RField(key: 'remarks', label: 'Remarks')
                ]),
            RAction(
                title: 'Convert to Student',
                symbol: Icons.person_add_alt_1_rounded,
                path: '/registrations/{id}/convert-to-student',
                confirm: 'Create a student record from this registration?',
                inputs: [
                  const RField(
                      key: 'admission_number', label: 'Admission number'),
                  RField(
                      key: 'class_id',
                      label: 'Class',
                      kind: RKind.lookup(classes)),
                  RField(
                      key: 'section_id',
                      label: 'Section',
                      kind: RKind.lookup(sections)),
                  RField(
                      key: 'session_id',
                      label: 'Session',
                      kind: RKind.lookup(sessions)),
                  const RField(
                      key: 'force',
                      label: 'Override conflicts',
                      kind: RKind.flag)
                ],
                visibleKey: 'status',
                visibleValues: ['registered', 'selected'],
                roles: {
                  AppRoles.admission,
                  AppRoles.frontoffice,
                  AppRoles.superadmin
                }),
            const RAction(
                title: 'Print form',
                symbol: Icons.print_rounded,
                method: 'GET',
                path: '/registrations/{id}/print',
                opensFile: true)
          ],
          deleteRoles: {AppRoles.superadmin},
          exportPath: '/registrations/export',
          exportFormat: 'xlsx',
          importPath: '/registrations/import'),
      roles: {
        AppRoles.superadmin,
        AppRoles.admission,
        AppRoles.frontoffice,
        AppRoles.accounts,
        AppRoles.coordinator,
        AppRoles.hr,
        AppRoles.teacher
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/students/promotion-history',
          title: 'Promotion History',
          symbol: Icons.history_rounded,
          listPath: '/students/promotion-history',
          listKeys: ['rows', 'promotions', 'data'],
          titleKey: 'student.name|student_name|studentName',
          subtitleKeys: [
            'fromClass.class_name',
            'toClass.class_name',
            'promotion_type'
          ],
          statusKey: 'promotion_type',
          filters: [
            RFilter(
                param: 'to_session_id',
                label: 'To session',
                kind: RKind.lookup(sessions)),
            RFilter(
                param: 'promotion_type',
                label: 'Type',
                kind: RKind.select(humanChoices([
                  'promoted',
                  'repeated',
                  'section_changed',
                  'session_rollover',
                  'transferred'
                ])))
          ],
          fields: readOnly([
            const RField(key: 'student.name|student_name', label: 'Student'),
            const RField(
                key: 'student.admission_number|admission_number',
                label: 'Admission no.'),
            const RField(key: 'fromSession.name', label: 'From session'),
            const RField(key: 'fromClass.class_name', label: 'From class'),
            const RField(
                key: 'fromSection.section_name', label: 'From section'),
            const RField(key: 'toSession.name', label: 'To session'),
            const RField(key: 'toClass.class_name', label: 'To class'),
            const RField(key: 'toSection.section_name', label: 'To section'),
            const RField(
                key: 'promotion_type', label: 'Type', kind: RKind.status),
            const RField(
                key: 'promotedByUser.name|promoted_by_name', label: 'By'),
            const RField(
                key: 'promoted_at|createdAt', label: 'On', kind: RKind.dateTime)
          ])),
      roles: {AppRoles.accounts, AppRoles.superadmin}),
  certificateSpec(
      route: '/transfer-certificates',
      title: 'Transfer Certificates',
      base: '/tc',
      symbol: Icons.description_rounded,
      numberKey: 'serial_no',
      createInputs: [],
      editInputs: tcEditFields,
      roles: {AppRoles.superadmin, AppRoles.frontoffice, AppRoles.coordinator}),
  certificateSpec(
      route: '/bonafide-certificates',
      title: 'Bonafide Certificates',
      base: '/bonafide',
      symbol: Icons.task_rounded,
      numberKey: 'bonafide_no',
      createInputs: [
        const RField(key: 'session_text', label: 'Session (e.g. 2024-25)'),
        const RField(
            key: 'purpose',
            label: 'Purpose',
            kind: RKind.multiline,
            placeholder: 'For scholarship / passport / address proof')
      ],
      roles: {
        AppRoles.superadmin
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/institutions',
          title: 'Institutions',
          symbol: Icons.apartment_rounded,
          listPath: '/schools',
          listKeys: ['schools', 'data'],
          subtitleKeys: ['institution_type', 'school_code', 'phone'],
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            RField(
                key: 'institution_type',
                label: 'Type',
                kind: RKind.select([
                  RChoice('school', 'School'),
                  RChoice('college', 'College')
                ]),
                required: true),
            const RField(key: 'description', label: 'Description'),
            const RField(key: 'phone', label: 'Phone', kind: RKind.phone),
            const RField(key: 'email', label: 'Email', kind: RKind.email),
            const RField(key: 'affiliation_number', label: 'Affiliation no.'),
            const RField(key: 'udise_number', label: 'UDISE no.'),
            const RField(key: 'school_code', label: 'School code'),
            const RField(key: 'website', label: 'Website'),
            const RField(key: 'tele_fax', label: 'Tele/Fax'),
            const RField(
                key: 'transport_display_label', label: 'Transport label'),
            const RField(
                key: 'address_line', label: 'Address', kind: RKind.multiline),
            const RField(key: 'latitude', label: 'Latitude'),
            const RField(key: 'longitude', label: 'Longitude'),
            RField(
                key: 'logo',
                label: 'School logo',
                kind: RKind.file(RAccept.image),
                inDetail: false),
            RField(
                key: 'board_logo',
                label: 'Board logo',
                kind: RKind.file(RAccept.image),
                inDetail: false)
          ],
          createPath: '/schools',
          updatePath: '/schools/{id}',
          deletePath: '/schools/{id}',
          multipart: true),
      roles: {AppRoles.superadmin})
];

final List<RField> bonafideEditFields = [
  d('bonafide_no', 'Bonafide no.'),
  d('admission_no', 'Admission no.'),
  d('student_name', 'Student name'),
  d('father_name', 'Father\'s name'),
  d('mother_name', 'Mother\'s name'),
  d('class_name', 'Class'),
  d('dob', 'Date of birth', RKind.date),
  d('dob_words', 'Date of birth in words')
];

final List<RField> tcEditFields = [
  d('serial_no', 'Serial no.'),
  d('pen_number', 'PEN'),
  d('admission_no', 'Admission no.'),
  d('student_name', 'Student name'),
  d('father_name', 'Father\'s name'),
  d('mother_name', 'Mother\'s name'),
  d('dob', 'Date of birth', RKind.date),
  d('dob_words', 'Date of birth in words'),
  d('dob_proof', 'Proof of date of birth'),
  d(
      'category',
      'Category',
      RKind.select([
        RChoice('General', 'General'),
        RChoice('SC/ST/OBC', 'SC / ST / OBC')
      ])),
  d('first_admission_date', 'First admission date', RKind.date),
  d('first_admission_class', 'First admission class'),
  d('last_class_figure', 'Last class (figures)'),
  d('last_class_words', 'Last class (words)'),
  d(
      'last_exam_result',
      'Last exam result',
      RKind.select([
        RChoice(
            'Passed Annual School Examination', 'Passed annual school exam'),
        RChoice('Failed/Studying in Class', 'Failed / studying in class'),
        RChoice('Passed AISSE(X)', 'Passed AISSE (X)')
      ])),
  d('failed_count', 'Times failed in same class', RKind.number),
  d('subjects', 'Subjects studied (comma-separated)', RKind.list),
  d('promoted', 'Qualified for promotion', RKind.flag),
  d('working_days', 'Working days', RKind.number),
  d('presence_days', 'Days present', RKind.number),
  d('fees_paid_upto', 'Fees paid up to'),
  d('fee_concession', 'Fee concession (nature)'),
  d('ncc_scout_guide', 'NCC / Scout / Guide'),
  d('activities', 'Games / extra-curricular activities', RKind.multiline),
  d('application_date', 'Application date', RKind.date),
  d('struck_off_date', 'Struck-off date', RKind.date),
  d('issue_date', 'Issue date', RKind.date),
  d('session_text', 'Session')
];

ResourceEntry certificateSpec(
        {required String route,
        required String title,
        required String base,
        required IconData symbol,
        required String numberKey,
        required List<RField> createInputs,
        List<RField>? editInputs,
        required Set<String> roles}) =>
    ResourceEntry(
        spec: ResourceSpec(
            route: route,
            title: title,
            symbol: symbol,
            listPath: base,
            listQuery: {'page': '1', 'pageSize': '200'},
            listKeys: ['items', 'data'],
            titleKey: 'student_name|Student.name',
            subtitleKeys: [
              numberKey,
              'admission_no',
              'class_name',
              'issue_date|date_issue'
            ],
            statusKey: 'status',
            filters: [
              RFilter(
                  param: 'status',
                  label: 'Status',
                  kind: RKind.select([
                    RChoice('draft', 'Draft'),
                    RChoice('issued', 'Issued'),
                    RChoice('cancelled', 'Cancelled')
                  ]))
            ],
            fields: [
              ...[
                RField(
                    key: 'student_id',
                    label: 'Student',
                    kind: RKind.search(studentSearch, param: 'q'),
                    required: true,
                    inDetail: false,
                    editable: false,
                    inBody: false),
                const RField(
                    key: 'student_name|Student.name',
                    label: 'Student',
                    inForm: false),
                RField(key: numberKey, label: 'Number', inForm: false),
                const RField(
                    key: 'admission_no', label: 'Admission no.', inForm: false),
                const RField(key: 'class_name', label: 'Class', inForm: false),
                const RField(
                    key: 'father_name', label: 'Father', inForm: false),
                const RField(key: 'dob', label: 'Date of birth', inForm: false),
                const RField(
                    key: 'remarks', label: 'Remarks', kind: RKind.multiline)
              ],
              ...createInputs,
              ...(editInputs ?? bonafideEditFields)
                  .map((f) => f.editOnly())
                  .toList()
            ],
            createPath: base + '/{student_id}',
            updatePath: base + '/{id}',
            updateMethod: 'PATCH',
            deletePath: base + '/{id}',
            actions: [
              RAction(
                  title: 'Issue Certificate',
                  symbol: Icons.verified_rounded,
                  path: base + '/{id}/issue',
                  confirm:
                      'Issue this certificate? It can no longer be edited.',
                  visibleKey: 'status',
                  visibleValues: ['draft']),
              RAction(
                  title: 'Cancel Certificate',
                  symbol: Icons.cancel_outlined,
                  path: base + '/{id}/cancel',
                  confirm: 'Cancel this certificate?',
                  destructive: true,
                  visibleKey: 'status',
                  visibleValues: ['draft', 'issued']),
              RAction(
                  title: 'Certificate PDF',
                  symbol: Icons.picture_as_pdf_outlined,
                  method: 'GET',
                  path: base + '/{id}/pdf',
                  opensFile: true)
            ],
            deleteRoles: {AppRoles.superadmin}),
        roles: roles);
