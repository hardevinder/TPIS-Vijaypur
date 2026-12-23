// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';
import 'catalog_academics.dart';
import 'catalog_exams.dart';

const RSource admissionTypeSource = RSource(
    path: '/admission-types/active',
    label: 'name',
    keys: ['data', 'rows', 'items', 'admissionTypes']);

final Set<String> feeAdmins = {AppRoles.accounts, AppRoles.superadmin};

final List<RChoice> fineTypes = [
  RChoice('percentage', 'Percentage'),
  RChoice('slab', 'Slab')
];

final List<ResourceEntry> finance = [
  ResourceEntry(
      spec: ResourceSpec(
          route: '/fee-structure',
          title: 'Fee Structure',
          symbol: Icons.currency_rupee_rounded,
          listPath: '/fee-structures',
          listKeys: ['fees'],
          titleKey:
              'FeeHeading.fee_heading|feeHeading.fee_heading|fee_heading.name|FeeHeading.name',
          subtitleKeys: [
            'Class.class_name|class.class_name',
            'admissionType',
            'fineType'
          ],
          trailingKey: 'feeDue',
          trailingKind: RKind.money,
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions))
          ],
          fields: [
            RField(
                key: 'Session.name|session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true,
                formKey: 'session_id'),
            RField(
                key: 'Class.class_name|class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key:
                    'FeeHeading.fee_heading|feeHeading.fee_heading|fee_heading_id',
                label: 'Fee heading',
                kind: RKind.lookup(feeHeadings),
                required: true,
                formKey: 'fee_heading_id'),
            const RField(
                key: 'feeDue',
                label: 'Fee due',
                kind: RKind.money,
                required: true),
            RField(
                key: 'AdmissionType.name|admission_type_id',
                label: 'Admission type (empty = All)',
                kind: RKind.lookup(admissionTypeSource),
                formKey: 'admission_type_id'),
            const RField(
                key: 'admissionType',
                label: 'Admission type',
                inDetail: true,
                placeholder: 'All',
                labelOf: 'admission_type_id'),
            RField(
                key: 'fineType',
                label: 'Fine type',
                kind: RKind.select(fineTypes)),
            const RField(
                key: 'finePercentage',
                label: 'Fine % (percentage type)',
                kind: RKind.percent),
            const RField(
                key: 'fineAmountPerSlab',
                label: 'Fine per slab (slab type)',
                kind: RKind.money),
            const RField(
                key: 'fineSlabDuration',
                label: 'Slab duration (days)',
                kind: RKind.number),
            const RField(
                key: 'fineStartDate',
                label: 'Fine start date',
                kind: RKind.date),
            const RField(
                key: 'concessionApplicable',
                label: 'Concession applicable',
                kind: RKind.flag),
            const RField(
                key: 'transportApplicable',
                label: 'Transport applicable',
                kind: RKind.flag)
          ],
          createPath: '/fee-structures',
          updatePath: '/fee-structures/{id}',
          deletePath: '/fee-structures/{id}',
          actions: [
            RAction(
                title: 'Copy to other fee heads',
                symbol: Icons.file_copy_rounded,
                path: '/fee-structures/copy-fee-heads',
                inputs: [
                  RField(
                      key: 'target_fee_heading_ids',
                      label: 'Target fee heads',
                      kind: RKind.multiLookup(feeHeadings),
                      required: true),
                  const RField(
                      key: 'overwrite',
                      label: 'Overwrite existing',
                      kind: RKind.flag)
                ],
                idAs: 'source_fee_structure_id')
          ],
          toolActions: [
            RAction(
                title: 'Copy class structure',
                symbol: Icons.copy_rounded,
                path: '/fee-structures/copy-class',
                inputs: [
                  RField(
                      key: 'from_class_id',
                      label: 'From class',
                      kind: RKind.lookup(classes),
                      required: true),
                  RField(
                      key: 'from_session_id',
                      label: 'From session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'to_session_id',
                      label: 'To session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'to_class_ids',
                      label: 'To classes',
                      kind: RKind.multiLookup(classes),
                      required: true),
                  const RField(
                      key: 'overwrite',
                      label: 'Overwrite existing',
                      kind: RKind.flag)
                ]),
            RAction(
                title: 'Copy to next session',
                symbol: Icons.edit_calendar_rounded,
                path: '/fee-structures/copy-session',
                inputs: [
                  RField(
                      key: 'from_session_id',
                      label: 'From session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'to_session_id',
                      label: 'To session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'class_id',
                      label: 'Class (empty = all)',
                      kind: RKind.lookup(classes)),
                  const RField(
                      key: 'overwrite',
                      label: 'Overwrite existing',
                      kind: RKind.flag)
                ])
          ]),
      roles: feeAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-fee-structure',
          title: 'Student Fee Structure',
          symbol: Icons.badge_rounded,
          listPath: '/student-fee-structures',
          listKeys: ['fees'],
          titleKey: 'Student.name|student.name|student_name',
          subtitleKeys: [
            'FeeHeading.fee_heading|feeHeading.fee_heading',
            'Class.class_name|class.class_name',
            'sourceType'
          ],
          trailingKey: 'feeDue',
          trailingKind: RKind.money,
          statusKey: 'isActive',
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions))
          ],
          fields: [
            RField(
                key: 'student_id',
                label: 'Student',
                kind: RKind.search(studentSearch, param: 'q'),
                required: true,
                inDetail: false,
                editable: false),
            const RField(
                key: 'Student.name|student.name|student_name',
                label: 'Student',
                inForm: false),
            RField(
                key: 'Session.name|session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true,
                formKey: 'session_id'),
            RField(
                key: 'Class.class_name|class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key:
                    'FeeHeading.fee_heading|feeHeading.fee_heading|fee_heading_id',
                label: 'Fee heading',
                kind: RKind.lookup(feeHeadings),
                required: true,
                formKey: 'fee_heading_id'),
            const RField(
                key: 'feeDue',
                label: 'Fee due',
                kind: RKind.money,
                required: true),
            RField(
                key: 'admissionType',
                label: 'Admission type',
                kind: RKind.select(
                    [RChoice('All'), RChoice('New'), RChoice('Old')]),
                required: true),
            RField(
                key: 'fineType',
                label: 'Fine type',
                kind: RKind.select(fineTypes)),
            const RField(
                key: 'finePercentage', label: 'Fine %', kind: RKind.percent),
            const RField(
                key: 'fineAmountPerSlab',
                label: 'Fine per slab',
                kind: RKind.money),
            const RField(
                key: 'fineSlabDuration',
                label: 'Slab duration (days)',
                kind: RKind.number),
            const RField(
                key: 'fineStartDate',
                label: 'Fine start date',
                kind: RKind.date),
            RField(
                key: 'concessionApplicable',
                label: 'Concession applicable',
                kind: RKind.select([RChoice('Yes'), RChoice('No')])),
            RField(
                key: 'transportApplicable',
                label: 'Transport applicable',
                kind: RKind.select([RChoice('Yes'), RChoice('No')])),
            RField(
                key: 'sourceType',
                label: 'Source',
                kind: RKind.select([
                  RChoice('custom', 'Custom'),
                  RChoice('override', 'Override')
                ])),
            const RField(key: 'isActive', label: 'Active', kind: RKind.flag),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline)
          ],
          createPath: '/student-fee-structures',
          updatePath: '/student-fee-structures/{id}',
          deletePath: '/student-fee-structures/{id}'),
      roles: feeAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/opening-balances',
          title: 'Opening Balances',
          symbol: Icons.archive_rounded,
          listPath: '/opening-balances',
          listKeys: ['rows', 'data', 'items'],
          titleKey: 'Student.name|student.name|student_name',
          subtitleKeys: [
            'type',
            'FeeHeading.fee_heading|fee_heading.fee_heading',
            'note'
          ],
          trailingKey: 'amount',
          trailingKind: RKind.money,
          statusKey: 'locked',
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions))
          ],
          fields: [
            RField(
                key: 'student_id',
                label: 'Student',
                kind: RKind.search(studentSearch, param: 'q'),
                required: true,
                inDetail: false,
                editable: false),
            const RField(
                key: 'Student.name|student.name|student_name',
                label: 'Student',
                inForm: false),
            RField(
                key: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true,
                inDetail: false),
            RField(
                key: 'source_session_id',
                label: 'Carried from session',
                kind: RKind.lookup(sessions),
                required: true,
                inDetail: false),
            RField(
                key: 'type',
                label: 'Type',
                kind: RKind.select([
                  RChoice('fee', 'Fee'),
                  RChoice('van', 'Van'),
                  RChoice('generic', 'Generic')
                ]),
                required: true),
            RField(
                key: 'FeeHeading.fee_heading|fee_head_id',
                label: 'Fee head',
                kind: RKind.lookup(feeHeadings),
                formKey: 'fee_head_id'),
            const RField(
                key: 'amount',
                label: 'Amount',
                kind: RKind.money,
                required: true),
            const RField(key: 'note', label: 'Note'),
            const RField(key: 'locked', label: 'Locked', kind: RKind.flag)
          ],
          createPath: '/opening-balances',
          updatePath: '/opening-balances/{id}',
          deletePath: '/opening-balances/{id}'),
      roles: feeAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/cancelled-transactions',
          title: 'Cancelled Transactions',
          symbol: Icons.undo_rounded,
          listPath: '/transactions/cancelled',
          listQuery: {'page': '1', 'limit': '200'},
          listKeys: ['rows'],
          titleKey: 'student_name',
          subtitleKeys: ['admission_number', 'receipt_no', 'cancelled_by'],
          trailingKey: 'amount',
          trailingKind: RKind.money,
          filters: [
            const RFilter(param: 'from', label: 'From', kind: RKind.date),
            const RFilter(param: 'to', label: 'To', kind: RKind.date)
          ],
          fields: readOnly([
            const RField(key: 'student_name', label: 'Student'),
            const RField(key: 'admission_number', label: 'Admission no.'),
            const RField(key: 'receipt_no', label: 'Receipt no.'),
            const RField(key: 'amount', label: 'Amount', kind: RKind.money),
            const RField(
                key: 'cancelled_at',
                label: 'Cancelled at',
                kind: RKind.dateTime),
            const RField(key: 'cancelled_by', label: 'Cancelled by')
          ]),
          deletePath: '/transactions/{id}',
          actions: [
            const RAction(
                title: 'Restore Transaction',
                symbol: Icons.undo_rounded,
                method: 'PATCH',
                path: '/transactions/{id}/restore',
                confirm: 'Restore this cancelled transaction?')
          ],
          summaries: [
            const RSummary(label: 'Cancelled', key: null),
            const RSummary(label: 'Amount', key: 'amount', kind: RKind.money)
          ],
          deleteRoles: {AppRoles.superadmin}),
      roles: feeAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/fee-certificates',
          title: 'Fee Certificates',
          symbol: Icons.description_rounded,
          listPath: '/fee-certificates',
          listQuery: {'page': '1', 'pageSize': '200'},
          listKeys: ['items'],
          titleKey: 'student_name|Student.name',
          subtitleKeys: [
            'certificate_no',
            'admission_no',
            'session_text',
            'issue_date'
          ],
          trailingKey: 'total_due',
          trailingKind: RKind.money,
          statusKey: 'status',
          filters: [
            RFilter(
                param: 'status',
                label: 'Status',
                kind: RKind.select([
                  RChoice('issued', 'Issued'),
                  RChoice('cancelled', 'Cancelled')
                ]))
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
                key: 'student_name|Student.name',
                label: 'Student',
                inForm: false),
            RField(
                key: 'session_text|session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                formKey: 'session_id'),
            const RField(
                key: 'certificate_no', label: 'Certificate no. (optional)'),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline)
          ],
          createPath: '/fee-certificates/{student_id}',
          deletePath: '/fee-certificates/{id}',
          actions: [
            const RAction(
                title: 'Certificate PDF',
                symbol: Icons.picture_as_pdf_outlined,
                method: 'GET',
                path: '/fee-certificates/{id}/pdf',
                opensFile: true),
            const RAction(
                title: 'Cancel Certificate',
                symbol: Icons.cancel_outlined,
                path: '/fee-certificates/{id}/cancel',
                confirm: 'Cancel this certificate?',
                destructive: true,
                visibleKey: 'status',
                visibleValues: ['issued'])
          ],
          deleteRoles: {AppRoles.superadmin}),
      roles: {AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/school-bank-accounts',
          title: 'School Bank Accounts',
          symbol: Icons.account_balance_rounded,
          listPath: '/school-bank-accounts',
          titleKey: 'bank_name',
          subtitleKeys: ['account_name', 'account_type', 'branch_name'],
          statusKey: 'active',
          fields: [
            const RField(key: 'bank_name', label: 'Bank name', required: true),
            const RField(
                key: 'account_name', label: 'Account name', required: true),
            const RField(key: 'account_number', label: 'Account number'),
            const RField(key: 'ifsc_code', label: 'IFSC'),
            const RField(key: 'branch_name', label: 'Branch'),
            const RField(key: 'upi_id', label: 'UPI ID'),
            RField(
                key: 'account_type',
                label: 'Type',
                kind: RKind.select(plainChoices(
                    ['CURRENT', 'SAVINGS', 'COLLECTION', 'OTHER'])),
                required: true),
            const RField(key: 'description', label: 'Description'),
            const RField(
                key: 'sort_order', label: 'Sort order', kind: RKind.number),
            const RField(key: 'active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/school-bank-accounts',
          updatePath: '/school-bank-accounts/{id}',
          deletePath: '/school-bank-accounts/{id}',
          actions: [
            const RAction(
                title: 'Toggle Active',
                symbol: Icons.power_settings_new_rounded,
                method: 'PATCH',
                path: '/school-bank-accounts/{id}/toggle-status')
          ]),
      roles: feeAdmins),
  expenseSpec(
      route: '/expense-management',
      base: '/expenses',
      title: 'Expense Management',
      roles: feeAdmins),
  expenseCategorySpec(
      route: '/expense-management/categories',
      base: '/expenses',
      roles: feeAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/payment-gateway-settings',
          title: 'Payment Gateway Settings',
          symbol: Icons.credit_score_rounded,
          listPath: '/payment-gateway-settings',
          listQuery: {'schoolId': '1'},
          listKeys: ['data'],
          titleKey: 'provider',
          subtitleKeys: ['mode', 'merchantId'],
          statusKey: 'isActive',
          fields: readOnly([
            const RField(key: 'provider', label: 'Provider'),
            const RField(key: 'mode', label: 'Mode'),
            const RField(key: 'merchantId', label: 'Merchant ID'),
            const RField(key: 'apiKeyMasked', label: 'API key (masked)'),
            const RField(
                key: 'saltOrSecretMasked', label: 'Salt / secret (masked)'),
            const RField(key: 'isActive', label: 'Active', kind: RKind.flag)
          ]),
          actions: [
            RAction(
                title: 'Edit settings',
                symbol: Icons.edit_rounded,
                path: '/payment-gateway-settings/save',
                confirm: 'Secrets left blank keep their stored values.',
                inputs: [
                  RField(
                      key: 'provider',
                      label: 'Provider',
                      kind: RKind.select([
                        RChoice('hdfc', 'HDFC SmartGateway'),
                        RChoice('payu', 'PayU')
                      ]),
                      required: true),
                  RField(
                      key: 'mode',
                      label: 'Mode',
                      kind: RKind.select([
                        RChoice('uat', 'UAT / test'),
                        RChoice('production', 'Production')
                      ]),
                      required: true),
                  const RField(
                      key: 'merchantId', label: 'Merchant ID / PayU key'),
                  const RField(key: 'clientId', label: 'Client ID (HDFC)'),
                  const RField(key: 'baseUrl', label: 'Base URL'),
                  const RField(
                      key: 'paymentPageBase', label: 'Payment page base'),
                  const RField(key: 'gatewayUrl', label: 'Gateway URL'),
                  const RField(
                      key: 'createOrderUrl', label: 'Create order URL'),
                  const RField(key: 'successUrl', label: 'Success URL'),
                  const RField(key: 'failureUrl', label: 'Failure URL'),
                  const RField(
                      key: 'apiKey',
                      label: 'API key (blank = keep current)',
                      kind: RKind.password),
                  const RField(
                      key: 'saltOrSecret',
                      label: 'Salt / secret (blank = keep current)',
                      kind: RKind.password),
                  const RField(
                      key: 'configJson',
                      label: 'Config JSON',
                      kind: RKind.multiline),
                  const RField(
                      key: 'makeActive', label: 'Make active', kind: RKind.flag)
                ],
                fixedBody: {'schoolId': '1'},
                prefill: true),
            const RAction(
                title: 'Activate',
                symbol: Icons.check_circle_outline_rounded,
                path: '/payment-gateway-settings/{id}/activate',
                confirm: 'Make this gateway active for online fee payments?',
                visibleKey: 'isActive',
                visibleValues: ['false', '0', '']),
            const RAction(
                title: 'Deactivate',
                symbol: Icons.pause_circle_outline_rounded,
                path: '/payment-gateway-settings/{id}/deactivate',
                confirm: 'Deactivate this gateway?',
                destructive: true,
                visibleKey: 'isActive',
                visibleValues: ['true', '1'])
          ],
          toolActions: [
            RAction(
                title: 'Add / update gateway',
                symbol: Icons.add_circle_outline_rounded,
                path: '/payment-gateway-settings/save',
                confirm:
                    'Saving makes this provider\'s settings live for online fee payments if marked active.',
                inputs: [
                  RField(
                      key: 'provider',
                      label: 'Provider',
                      kind: RKind.select([
                        RChoice('hdfc', 'HDFC SmartGateway'),
                        RChoice('payu', 'PayU')
                      ]),
                      required: true),
                  RField(
                      key: 'mode',
                      label: 'Mode',
                      kind: RKind.select([
                        RChoice('uat', 'UAT / test'),
                        RChoice('production', 'Production')
                      ]),
                      required: true),
                  const RField(
                      key: 'merchantId', label: 'Merchant ID / PayU key'),
                  const RField(key: 'clientId', label: 'Client ID (HDFC)'),
                  const RField(key: 'baseUrl', label: 'Base URL'),
                  const RField(
                      key: 'paymentPageBase', label: 'Payment page base'),
                  const RField(key: 'gatewayUrl', label: 'Gateway URL'),
                  const RField(
                      key: 'createOrderUrl', label: 'Create order URL'),
                  const RField(key: 'successUrl', label: 'Success URL'),
                  const RField(key: 'failureUrl', label: 'Failure URL'),
                  const RField(
                      key: 'apiKey',
                      label: 'API key (blank = keep current)',
                      kind: RKind.password),
                  const RField(
                      key: 'saltOrSecret',
                      label: 'Salt / secret (blank = keep current)',
                      kind: RKind.password),
                  const RField(
                      key: 'configJson',
                      label: 'Config JSON',
                      kind: RKind.multiline),
                  const RField(
                      key: 'makeActive', label: 'Make active', kind: RKind.flag)
                ],
                fixedBody: {
                  'schoolId': '1'
                })
          ]),
      roles: feeAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/whatsapp-api-settings',
          title: 'WhatsApp API Settings',
          symbol: Icons.mark_chat_unread_rounded,
          listPath: '/api/whatsapp/templates/1',
          listKeys: ['templates', 'data'],
          titleKey: 'name',
          subtitleKeys: ['language', 'category'],
          statusKey: 'status',
          fields: readOnly([
            const RField(key: 'name', label: 'Template'),
            const RField(key: 'language', label: 'Language'),
            const RField(key: 'category', label: 'Category'),
            const RField(key: 'status', label: 'Status', kind: RKind.status)
          ]),
          summaries: [const RSummary(label: 'Templates', key: null)],
          note:
              'Linking a new WhatsApp Business number uses Meta\'s browser sign-up (Facebook JavaScript SDK on a registered domain), which iOS apps cannot host. Status sync and templates work here.',
          toolActions: [
            const RAction(
                title: 'Sync status from Meta',
                symbol: Icons.sync_rounded,
                path: '/api/whatsapp/embedded-signup/sync/1',
                confirm:
                    'Refresh the WhatsApp number, quality and templates from Meta?')
          ]),
      roles: feeAdmins)
];
