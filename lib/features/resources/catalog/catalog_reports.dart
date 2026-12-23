// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';

final List<ResourceEntry> reports = [
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/caste-gender',
          title: 'Caste & Gender Report',
          symbol: Icons.groups_rounded,
          listPath: '/student-caste-report/caste-gender-report',
          listKeys: ['matrix'],
          idKey: 'class_name',
          titleKey: 'class_name',
          subtitleKeys: ['Total.Boys', 'Total.Girls'],
          trailingKey: 'Total.Total',
          fields: readOnly([
            const RField(key: 'class_name', label: 'Class'),
            const RField(key: 'Total.Boys', label: 'Boys', kind: RKind.number),
            const RField(
                key: 'Total.Girls', label: 'Girls', kind: RKind.number),
            const RField(key: 'Total.Total', label: 'Total', kind: RKind.number)
          ]),
          summaries: [const RSummary(label: 'Classes', key: null)]),
      roles: {AppRoles.coordinator, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/concession',
          title: 'Concession Report',
          symbol: Icons.percent_rounded,
          listPath: '/feedue/concession-report',
          idKey: 'className',
          titleKey: 'className',
          fields: readOnly([const RField(key: 'className', label: 'Class')]),
          summaries: [const RSummary(label: 'Classes', key: null)]),
      roles: {AppRoles.superadmin, AppRoles.accounts}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/day-wise',
          title: 'Day-wise Collection',
          symbol: Icons.view_timeline_rounded,
          listPath: '/reports/day-wise',
          listQuery: {'includeCancelled': 'true'},
          idKey: 'Serial|id',
          titleKey: 'Student.name|StudentName',
          subtitleKeys: ['Slip_ID', 'PaymentMode', 'DateOfTransaction'],
          trailingKey: 'Fee_Recieved',
          trailingKind: RKind.money,
          statusKey: 'status',
          searchKeys: ['Student.name', 'Student.admission_number', 'Slip_ID'],
          filters: [
            const RFilter(
                param: 'startDate',
                label: 'From',
                kind: RKind.date,
                required: true,
                defaultValue: 'today'),
            const RFilter(
                param: 'endDate',
                label: 'To',
                kind: RKind.date,
                required: true,
                defaultValue: 'today')
          ],
          fields: readOnly([
            const RField(key: 'Student.name', label: 'Student'),
            const RField(
                key: 'Student.admission_number', label: 'Admission no.'),
            const RField(key: 'Slip_ID', label: 'Slip'),
            const RField(
                key: 'DateOfTransaction', label: 'Date', kind: RKind.dateTime),
            const RField(key: 'PaymentMode', label: 'Mode'),
            const RField(
                key: 'Fee_Recieved', label: 'Fee received', kind: RKind.money),
            const RField(
                key: 'Concession', label: 'Concession', kind: RKind.money),
            const RField(key: 'VanFee', label: 'Van fee', kind: RKind.money),
            const RField(key: 'Fine_Amount', label: 'Fine', kind: RKind.money),
            const RField(key: 'Transaction_ID', label: 'Transaction ID'),
            const RField(key: 'BankName', label: 'Bank'),
            const RField(key: 'ChequeNumber', label: 'Cheque no.'),
            const RField(key: 'Remarks', label: 'Remarks'),
            const RField(key: 'status', label: 'Status', kind: RKind.status)
          ]),
          actions: [
            RAction(
                title: 'Edit Receipt',
                symbol: Icons.edit_rounded,
                method: 'PUT',
                path: '/transactions/{Serial|id}',
                confirm:
                    'Update this receipt? Totals and the student\'s dues will change.',
                inputs: [
                  const RField(
                      key: 'Fee_Recieved',
                      label: 'Fee received',
                      kind: RKind.money,
                      required: true),
                  const RField(
                      key: 'Concession',
                      label: 'Concession',
                      kind: RKind.money),
                  const RField(
                      key: 'VanFee', label: 'Van fee', kind: RKind.money),
                  const RField(
                      key: 'Fine_Amount', label: 'Fine', kind: RKind.money),
                  RField(
                      key: 'PaymentMode',
                      label: 'Payment mode',
                      kind: RKind.lookup(const RSource(
                          path: '/mode-of-transactions',
                          value: 'name',
                          label: 'name',
                          keys: ['data', 'modes'])),
                      required: true),
                  const RField(
                      key: 'Transaction_ID',
                      label: 'Reference / transaction no.'),
                  const RField(key: 'BankName', label: 'Bank'),
                  const RField(key: 'ChequeNumber', label: 'Cheque no.'),
                  const RField(
                      key: 'ChequeDate',
                      label: 'Cheque date',
                      kind: RKind.date),
                  const RField(
                      key: 'DateOfTransaction',
                      label: 'Transaction date',
                      kind: RKind.date,
                      required: true),
                  const RField(key: 'Remarks', label: 'Remarks')
                ],
                visibleKey: 'status',
                visibleValues: ['!cancelled'],
                roles: {AppRoles.superadmin, AppRoles.accounts},
                prefill: true),
            const RAction(
                title: 'Cancel Transaction',
                symbol: Icons.cancel_outlined,
                path: '/transactions/{Serial|id}/cancel',
                confirm:
                    'Cancel this fee transaction? It will move to Cancelled Transactions.',
                destructive: true,
                roles: {AppRoles.superadmin, AppRoles.accounts}),
            const RAction(
                title: 'Delete Cancelled Receipt',
                symbol: Icons.delete_outline_rounded,
                method: 'DELETE',
                path: '/transactions/{Serial|id}',
                confirm: 'Permanently delete this cancelled receipt?',
                destructive: true,
                visibleKey: 'status',
                visibleValues: ['cancelled'],
                roles: {AppRoles.superadmin, AppRoles.accounts})
          ],
          summaries: [
            const RSummary(label: 'Receipts', key: null),
            const RSummary(
                label: 'Fee', key: 'Fee_Recieved', kind: RKind.money),
            const RSummary(label: 'Van fee', key: 'VanFee', kind: RKind.money),
            const RSummary(label: 'Fine', key: 'Fine_Amount', kind: RKind.money)
          ],
          exportPath: '/reports/day-wise?format=excel&includeCancelled=true',
          exportFormat: 'xlsx'),
      roles: {AppRoles.superadmin, AppRoles.accounts}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/day-wise-category',
          title: 'Day-wise Category Report',
          symbol: Icons.layers_rounded,
          listPath: '/reports/day-wise',
          idKey: 'Serial|id',
          titleKey: 'FeeHeading.fee_heading|feeHeadingName|Student.name',
          subtitleKeys: ['Student.name', 'PaymentMode', 'DateOfTransaction'],
          trailingKey: 'Fee_Recieved',
          trailingKind: RKind.money,
          searchKeys: [
            'FeeHeading.fee_heading',
            'feeHeadingName',
            'Student.name',
            'PaymentMode'
          ],
          filters: [
            const RFilter(
                param: 'startDate',
                label: 'From',
                kind: RKind.date,
                required: true,
                defaultValue: 'today'),
            const RFilter(
                param: 'endDate',
                label: 'To',
                kind: RKind.date,
                required: true,
                defaultValue: 'today')
          ],
          fields: readOnly([
            const RField(
                key: 'FeeHeading.fee_heading|feeHeadingName',
                label: 'Category'),
            const RField(key: 'Student.name', label: 'Student'),
            const RField(key: 'PaymentMode', label: 'Mode'),
            const RField(key: 'Fee_Recieved', label: 'Fee', kind: RKind.money),
            const RField(key: 'VanFee', label: 'Van fee', kind: RKind.money),
            const RField(key: 'Fine_Amount', label: 'Fine', kind: RKind.money)
          ]),
          summaries: [
            const RSummary(label: 'Receipts', key: null),
            const RSummary(
                label: 'Fee', key: 'Fee_Recieved', kind: RKind.money),
            const RSummary(label: 'Van fee', key: 'VanFee', kind: RKind.money),
            const RSummary(label: 'Fine', key: 'Fine_Amount', kind: RKind.money)
          ]),
      roles: {AppRoles.accounts, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/student-total-due',
          title: 'Student Total Due',
          symbol: Icons.error_rounded,
          listPath: '/reports/student-total-due',
          listKeys: ['data'],
          titleKey: 'name|studentName',
          subtitleKeys: [
            'admissionNumber|admission_number',
            'className',
            'sectionName'
          ],
          trailingKey: 'totalDueTillDate',
          trailingKind: RKind.money,
          searchKeys: ['name', 'admissionNumber', 'className'],
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true),
            const RFilter(
                param: 'tillDate',
                label: 'Till date',
                kind: RKind.date,
                defaultValue: 'today')
          ],
          fields: readOnly([
            const RField(key: 'name|studentName', label: 'Student'),
            const RField(
                key: 'admissionNumber|admission_number',
                label: 'Admission no.'),
            const RField(key: 'className', label: 'Class'),
            const RField(key: 'sectionName', label: 'Section'),
            const RField(
                key: 'totalDueTillDate',
                label: 'Due till date',
                kind: RKind.money)
          ]),
          actions: [
            const RAction(
                title: 'App fee reminder',
                symbol: Icons.notifications_active_rounded,
                path: '/api/messages/fee-reminder',
                confirm:
                    'Send a fee reminder notification to this student\'s family in the app?',
                inputs: [
                  RField(key: 'customTitle', label: 'Custom title (optional)'),
                  RField(
                      key: 'customMessage',
                      label: 'Custom message (optional)',
                      kind: RKind.multiline)
                ],
                bodyBuilder: 'feeReminderApp'),
            const RAction(
                title: 'WhatsApp father',
                symbol: Icons.chat_rounded,
                path: '/whatsapp/fee-reminder',
                confirm:
                    'Send a WhatsApp fee reminder to the father\'s number?',
                bodyBuilder: 'feeReminderWhatsAppFather'),
            const RAction(
                title: 'WhatsApp mother',
                symbol: Icons.chat_rounded,
                path: '/whatsapp/fee-reminder',
                confirm:
                    'Send a WhatsApp fee reminder to the mother\'s number?',
                bodyBuilder: 'feeReminderWhatsAppMother')
          ],
          summaries: [
            const RSummary(label: 'Students', key: null),
            const RSummary(
                label: 'Total due', key: 'totalDueTillDate', kind: RKind.money)
          ],
          exportPath: '/reports/student-total-due/excel',
          exportFormat: 'xlsx',
          pdfExportPath: '/reports/student-total-due/pdf'),
      roles: {AppRoles.accounts, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/transport-summary',
          title: 'Transport Summary',
          symbol: Icons.directions_bus_rounded,
          listPath: '/transport/pending-per-head',
          listQuery: {'includeZeroPending': 'true'},
          listKeys: ['data', 'rows'],
          titleKey: 'name',
          subtitleKeys: [
            'admissionNumber',
            'className',
            'routeName',
            'fee_heading_name'
          ],
          trailingKey: 'totalPending|pending',
          trailingKind: RKind.money,
          searchKeys: ['name', 'admissionNumber', 'routeName'],
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions))
          ],
          fields: readOnly([
            const RField(key: 'name', label: 'Student'),
            const RField(key: 'admissionNumber', label: 'Admission no.'),
            const RField(key: 'className', label: 'Class'),
            const RField(key: 'routeName', label: 'Route'),
            const RField(key: 'fee_heading_name', label: 'Fee head'),
            const RField(key: 'totalDue|due', label: 'Due', kind: RKind.money),
            const RField(
                key: 'totalReceived|received',
                label: 'Received',
                kind: RKind.money),
            const RField(
                key: 'totalPending|pending',
                label: 'Pending',
                kind: RKind.money)
          ]),
          summaries: [
            const RSummary(label: 'Rows', key: null),
            const RSummary(
                label: 'Pending', key: 'totalPending', kind: RKind.money)
          ]),
      roles: {AppRoles.accounts, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/van-fee',
          title: 'Van Fee Detailed Report',
          symbol: Icons.airport_shuttle_rounded,
          listPath: '/feedue/van-fee-detailed-report',
          listKeys: ['data'],
          idKey: 'classId|className',
          titleKey: 'className',
          subtitleKeys: ['feeHeading', 'studentCount'],
          trailingKey: 'totalPending',
          trailingKind: RKind.money,
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true)
          ],
          fields: readOnly([
            const RField(key: 'className', label: 'Class'),
            const RField(key: 'feeHeading', label: 'Fee head'),
            const RField(
                key: 'studentCount', label: 'Students', kind: RKind.number),
            const RField(key: 'totalDue', label: 'Due', kind: RKind.money),
            const RField(
                key: 'totalReceived', label: 'Received', kind: RKind.money),
            const RField(
                key: 'totalConcession', label: 'Concession', kind: RKind.money),
            const RField(
                key: 'totalPending', label: 'Pending', kind: RKind.money)
          ]),
          summaries: [
            const RSummary(label: 'Due', key: 'totalDue', kind: RKind.money),
            const RSummary(
                label: 'Received', key: 'totalReceived', kind: RKind.money),
            const RSummary(
                label: 'Pending', key: 'totalPending', kind: RKind.money)
          ]),
      roles: {AppRoles.superadmin, AppRoles.accounts}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/reports/student-strength-projection',
          title: 'Student Strength Projection',
          symbol: Icons.trending_up_rounded,
          listPath: '/api/student-strength/preview',
          listKeys: ['rows', 'data'],
          idKey: 'class_name',
          titleKey: 'class_name|class.class_name',
          subtitleKeys: ['current_total', 'new_admissions', 'basis'],
          trailingKey: 'next_total',
          filters: [
            RFilter(
                param: 'from_session_id',
                label: 'From session',
                kind: RKind.lookup(sessions),
                required: true),
            RFilter(
                param: 'to_session_id',
                label: 'To session',
                kind: RKind.lookup(sessions),
                required: true)
          ],
          fields: readOnly([
            const RField(key: 'class_name|class.class_name', label: 'Class'),
            const RField(
                key: 'current_total', label: 'Current', kind: RKind.number),
            const RField(
                key: 'new_admissions',
                label: 'New admissions',
                kind: RKind.number),
            const RField(
                key: 'next_total', label: 'Projected', kind: RKind.number),
            const RField(key: 'basis', label: 'Basis'),
            const RField(key: 'note', label: 'Note')
          ]),
          summaries: [
            const RSummary(label: 'Current', key: 'current_total'),
            const RSummary(label: 'Projected', key: 'next_total')
          ]),
      roles: {
        AppRoles.admission,
        AppRoles.superadmin,
        AppRoles.coordinator,
        AppRoles.frontoffice,
        AppRoles.accounts
      })
];
