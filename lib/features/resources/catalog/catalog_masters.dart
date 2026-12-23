// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';

final Set<String> admin = {AppRoles.superadmin};

final Set<String> academic = {AppRoles.superadmin, AppRoles.coordinator};

final Set<String> examRoles = {
  AppRoles.superadmin,
  AppRoles.coordinator,
  AppRoles.examination
};

final Set<String> financeRoles = {AppRoles.superadmin, AppRoles.accounts};

const RSource classes = RSource(path: '/classes', label: 'class_name|name');

const RSource sections = RSource(path: '/sections', label: 'section_name|name');

const RSource subjects = RSource(path: '/subjects', label: 'name|subject_name');

const RSource sessions = RSource(path: '/sessions', label: 'name');

const RSource feeCategories = RSource(path: '/fee_categories', label: 'name');

const RSource feeHeadings =
    RSource(path: '/fee-headings', label: 'fee_heading|name');

const RSource academicYears = RSource(path: '/academic-years', label: 'name');

const RSource examSource = RSource(path: '/exams', label: 'name|exam_name');

const RSource terms = RSource(path: '/terms', label: 'name');

const RSource employees = RSource(
    path: '/employees',
    query: {'limit': '5000'},
    label: 'name',
    detail: 'designation');

const RSource transportations =
    RSource(path: '/transportations', label: 'RouteName|route_name|name');

const RSource buses = RSource(path: '/buses', label: 'bus_no|bus_number|name');

const RSource concessionsSource =
    RSource(path: '/concessions', label: 'concession_name');

final List<RChoice> activeChoices = [
  RChoice('true', 'Active'),
  RChoice('false', 'Inactive')
];

final List<ResourceEntry> masters = [
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/academic-years',
          title: 'Academic Years',
          symbol: Icons.pending_actions_rounded,
          listPath: '/academic-years',
          subtitleKeys: ['start_date', 'end_date'],
          fields: [
            RField(key: 'name', label: 'Name', required: true),
            RField(
                key: 'start_date',
                label: 'Start date',
                kind: RKind.date,
                required: true),
            RField(
                key: 'end_date',
                label: 'End date',
                kind: RKind.date,
                required: true)
          ],
          createPath: '/academic-years',
          updatePath: '/academic-years/{id}',
          deletePath: '/academic-years/{id}'),
      roles: academic),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/admission-types',
          title: 'Admission Types',
          symbol: Icons.person_add_alt_1_rounded,
          listPath: '/admission-types',
          listKeys: ['admissionTypes', 'data', 'rows'],
          subtitleKeys: ['code', 'description'],
          statusKey: null,
          fields: [
            RField(key: 'name', label: 'Name', required: true),
            RField(key: 'code', label: 'Code'),
            RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(key: 'sort_order', label: 'Sort order', kind: RKind.number),
            RField(key: 'is_active', label: 'Active', kind: RKind.flag),
            RField(key: 'is_default', label: 'Default', kind: RKind.flag)
          ],
          createPath: '/admission-types',
          updatePath: '/admission-types/{id}',
          deletePath: '/admission-types/{id}',
          actions: [
            RAction(
                title: 'Make Default',
                symbol: Icons.star_rounded,
                method: 'PUT',
                path: '/admission-types/{id}',
                fixedBody: {'is_default': 'true'}),
            RAction(
                title: 'Restore',
                symbol: Icons.undo_rounded,
                method: 'PATCH',
                path: '/admission-types/restore/{id}',
                visibleKey: 'is_active',
                visibleValues: ['false', '0', 'No'])
          ]),
      roles: admin),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/branches',
          title: 'Branches',
          symbol: Icons.apartment_rounded,
          listPath: '/branches',
          subtitleKeys: ['code', 'medium', 'phone'],
          fields: [
            RField(key: 'name', label: 'Name', required: true),
            RField(key: 'code', label: 'Code'),
            RField(key: 'medium', label: 'Medium'),
            RField(key: 'phone', label: 'Phone', kind: RKind.phone),
            RField(key: 'email', label: 'Email', kind: RKind.email),
            RField(key: 'address', label: 'Address', kind: RKind.multiline),
            RField(key: 'is_default', label: 'Default', kind: RKind.flag),
            RField(key: 'is_active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/branches',
          updatePath: '/branches/{id}',
          deletePath: '/branches/{id}',
          actions: [
            RAction(
                title: 'Make Default',
                symbol: Icons.star_rounded,
                path: '/branches/{id}/make-default')
          ]),
      roles: admin),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/houses',
          title: 'Houses',
          symbol: Icons.flag_rounded,
          listPath: '/houses',
          titleKey: 'house_name|name',
          subtitleKeys: ['house_code', 'color'],
          fields: [
            RField(key: 'house_name', label: 'House name', required: true),
            RField(key: 'house_code', label: 'House code'),
            RField(key: 'color', label: 'Colour'),
            RField(
                key: 'description', label: 'Description', kind: RKind.multiline)
          ],
          createPath: '/houses/add',
          updatePath: '/houses/edit/{id}',
          deletePath: '/houses/delete/{id}'),
      roles: admin),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/sections',
          title: 'Sections',
          symbol: Icons.view_quilt_rounded,
          listPath: '/sections',
          titleKey: 'section_name|name',
          fields: [
            RField(key: 'section_name', label: 'Section name', required: true)
          ],
          createPath: '/sections',
          updatePath: '/sections/{id}',
          deletePath: '/sections/{id}'),
      roles: admin),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/sessions',
          title: 'Sessions',
          symbol: Icons.calendar_month_rounded,
          listPath: '/sessions',
          subtitleKeys: ['start_date', 'end_date'],
          statusKey: null,
          fields: [
            RField(key: 'name', label: 'Name', required: true),
            RField(key: 'start_date', label: 'Start date', kind: RKind.date),
            RField(key: 'end_date', label: 'End date', kind: RKind.date),
            RField(key: 'is_active', label: 'Active', kind: RKind.flag),
            RField(key: 'visible', label: 'Visible', kind: RKind.flag),
            RField(
                key: 'description', label: 'Description', kind: RKind.multiline)
          ],
          createPath: '/sessions',
          updatePath: '/sessions/{id}',
          deletePath: '/sessions/{id}',
          actions: [
            RAction(
                title: 'Set Active Session',
                symbol: Icons.check_circle_rounded,
                path: '/sessions/{id}/set-active',
                confirm: 'Make this the active session for the whole school?')
          ]),
      roles: academic),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/fee-category',
          title: 'Fee Categories',
          symbol: Icons.sell_rounded,
          listPath: '/fee_categories',
          subtitleKeys: ['description'],
          fields: [
            RField(key: 'name', label: 'Name', required: true),
            RField(
                key: 'description', label: 'Description', kind: RKind.multiline)
          ],
          createPath: '/fee_categories',
          updatePath: '/fee_categories/{id}',
          deletePath: '/fee_categories/{id}'),
      roles: financeRoles),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/fee-headings',
          title: 'Fee Headings',
          symbol: Icons.format_list_bulleted_rounded,
          listPath: '/fee-headings',
          titleKey: 'fee_heading|name',
          subtitleKeys: ['FeeCategory.name|fee_category.name|category_name'],
          fields: [
            const RField(
                key: 'fee_heading', label: 'Fee heading', required: true),
            RField(
                key: 'FeeCategory.name|fee_category.name|fee_category_id',
                label: 'Fee category',
                kind: RKind.lookup(feeCategories),
                required: true,
                formKey: 'fee_category_id')
          ],
          createPath: '/fee-headings',
          updatePath: '/fee-headings/{id}',
          deletePath: '/fee-headings/{id}'),
      roles: financeRoles),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/concessions',
          title: 'Concessions',
          symbol: Icons.percent_rounded,
          listPath: '/concessions',
          titleKey: 'concession_name|name',
          subtitleKeys: ['concession_remarks'],
          trailingKey: 'concession_percentage',
          trailingKind: RKind.percent,
          fields: [
            RField(key: 'concession_name', label: 'Name', required: true),
            RField(
                key: 'concession_percentage',
                label: 'Percentage',
                kind: RKind.percent,
                required: true),
            RField(
                key: 'concession_remarks',
                label: 'Remarks',
                kind: RKind.multiline)
          ],
          createPath: '/concessions',
          updatePath: '/concessions/{id}',
          deletePath: '/concessions/{id}'),
      roles: financeRoles),
  const ResourceEntry(
      spec: ResourceSpec(
          route: '/mode-of-transactions',
          title: 'Modes of Transaction',
          symbol: Icons.credit_card_rounded,
          listPath: '/mode-of-transactions',
          listKeys: ['rows', 'items', 'modes', 'mode_of_transactions', 'data'],
          subtitleKeys: ['code', 'description'],
          fields: [
            RField(key: 'name', label: 'Name', required: true),
            RField(key: 'code', label: 'Code'),
            RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(key: 'sort_order', label: 'Sort order', kind: RKind.number),
            RField(
                key: 'requires_bank', label: 'Requires bank', kind: RKind.flag),
            RField(
                key: 'requires_reference_no',
                label: 'Requires reference no.',
                kind: RKind.flag),
            RField(
                key: 'requires_cheque_no',
                label: 'Requires cheque no.',
                kind: RKind.flag),
            RField(
                key: 'requires_cheque_date',
                label: 'Requires cheque date',
                kind: RKind.flag),
            RField(key: 'active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/mode-of-transactions',
          updatePath: '/mode-of-transactions/{id}',
          deletePath: '/mode-of-transactions/{id}'),
      roles: {AppRoles.superadmin, AppRoles.accounts}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/leave-types',
          title: 'Leave Types',
          symbol: Icons.event_busy_rounded,
          listPath: '/employee-leave-types',
          subtitleKeys: ['abbreviation', 'accrual_frequency'],
          trailingKey: 'max_per_year',
          trailingKind: RKind.number,
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(key: 'abbreviation', label: 'Abbreviation'),
            RField(
                key: 'accrual_frequency',
                label: 'Accrual',
                kind: RKind.select([
                  RChoice('monthly'),
                  RChoice('yearly'),
                  RChoice('per_days_worked', 'Per days worked')
                ])),
            const RField(
                key: 'accrual_amount',
                label: 'Accrual amount',
                kind: RKind.number),
            const RField(
                key: 'days_interval',
                label: 'Days interval',
                kind: RKind.number),
            const RField(
                key: 'max_per_year', label: 'Max per year', kind: RKind.number),
            const RField(
                key: 'carry_forward', label: 'Carry forward', kind: RKind.flag),
            const RField(key: 'is_active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/employee-leave-types',
          updatePath: '/employee-leave-types/{id}',
          deletePath: '/employee-leave-types/{id}',
          deleteRoles: {AppRoles.superadmin}),
      roles: {AppRoles.hr, AppRoles.superadmin}),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/periods',
          title: 'Periods',
          symbol: Icons.schedule_rounded,
          listPath: '/periods',
          listKeys: ['periods', 'data'],
          titleKey: 'period_name|name',
          subtitleKeys: ['start_time', 'end_time'],
          fields: [
            RField(key: 'period_name', label: 'Period name', required: true),
            RField(
                key: 'start_time',
                label: 'Start time (24h HH:MM)',
                required: true,
                placeholder: '08:00'),
            RField(
                key: 'end_time',
                label: 'End time (24h HH:MM)',
                required: true,
                placeholder: '08:40')
          ],
          createPath: '/periods',
          updatePath: '/periods/{id}',
          deletePath: '/periods/{id}'),
      roles: academic),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/term-management',
          title: 'Terms',
          symbol: Icons.view_timeline_rounded,
          listPath: '/terms',
          subtitleKeys: [
            'AcademicYear.name|academic_year.name',
            'start_date',
            'end_date'
          ],
          fields: [
            RField(
                key: 'AcademicYear.name|academic_year.name|academic_year_id',
                label: 'Academic year',
                kind: RKind.lookup(academicYears),
                required: true,
                formKey: 'academic_year_id'),
            const RField(key: 'name', label: 'Name', required: true),
            const RField(
                key: 'start_date', label: 'Start date', kind: RKind.date),
            const RField(key: 'end_date', label: 'End date', kind: RKind.date)
          ],
          createPath: '/terms',
          updatePath: '/terms/{id}',
          deletePath: '/terms/{id}'),
      roles: examRoles),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/grade-schemes',
          title: 'Grade Schemes',
          symbol: Icons.abc_rounded,
          listPath: '/grade-schemes',
          titleKey: 'grade',
          subtitleKeys: ['min_percent', 'max_percent', 'description'],
          fields: [
            RField(key: 'grade', label: 'Grade', required: true),
            RField(
                key: 'min_percent',
                label: 'Min %',
                kind: RKind.number,
                required: true),
            RField(
                key: 'max_percent',
                label: 'Max %',
                kind: RKind.number,
                required: true),
            RField(key: 'description', label: 'Description')
          ],
          createPath: '/grade-schemes',
          updatePath: '/grade-schemes/{id}',
          deletePath: '/grade-schemes/{id}',
          exportPath: '/grade-schemes/export',
          exportFormat: 'xlsx',
          importPath: '/grade-schemes/import'),
      roles: examRoles),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/co-scholastic-areas',
          title: 'Co-Scholastic Areas',
          symbol: Icons.hotel_class_rounded,
          listPath: '/co-scholastic-areas',
          subtitleKeys: ['description'],
          fields: [
            RField(key: 'name', label: 'Name', required: true),
            RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(key: 'is_active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/co-scholastic-areas',
          updatePath: '/co-scholastic-areas/{id}',
          deletePath: '/co-scholastic-areas/{id}'),
      roles: examRoles),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/co-scholastic-grades',
          title: 'Co-Scholastic Grades',
          symbol: Icons.star_half_rounded,
          listPath: '/co-scholastic-grades',
          titleKey: 'grade',
          subtitleKeys: ['description', 'order'],
          fields: [
            RField(key: 'grade', label: 'Grade', required: true),
            RField(key: 'description', label: 'Description'),
            RField(key: 'order', label: 'Order', kind: RKind.number),
            RField(key: 'is_active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/co-scholastic-grades',
          updatePath: '/co-scholastic-grades/{id}',
          deletePath: '/co-scholastic-grades/{id}'),
      roles: examRoles)
];
