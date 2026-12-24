// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';

const RSource componentSource = RSource(
    path: '/assessment-components', label: 'name', detail: 'abbreviation');

const RSource areaSource = RSource(path: '/co-scholastic-areas', label: 'name');

const RSource reportFormatSource =
    RSource(path: '/report-card-formats', label: 'title|name');

final Set<String> examStaff = {
  AppRoles.examination,
  AppRoles.coordinator,
  AppRoles.principal,
  AppRoles.superadmin
};

final List<ResourceEntry> exams = [
  ResourceEntry(
      spec: ResourceSpec(
          route: '/exams',
          title: 'Exams',
          symbol: Icons.find_in_page_rounded,
          listPath: '/exams',
          subtitleKeys: ['exam_type', 'start_date', 'end_date'],
          statusKey: 'is_locked',
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            RField(
                key: 'term.name|Term.name|term_id',
                label: 'Term',
                kind: RKind.lookup(terms),
                required: true,
                formKey: 'term_id'),
            const RField(
                key: 'start_date',
                label: 'Start date',
                kind: RKind.date,
                required: true),
            const RField(
                key: 'end_date',
                label: 'End date',
                kind: RKind.date,
                required: true),
            const RField(
                key: 'exam_type',
                label: 'Exam type',
                required: true,
                placeholder: 'e.g. Written, Practical'),
            const RField(
                key: 'is_locked',
                label: 'Locked',
                kind: RKind.flag,
                inForm: false)
          ],
          createPath: '/exams',
          updatePath: '/exams/{id}',
          deletePath: '/exams/{id}',
          actions: [
            const RAction(
                title: 'Lock Exam',
                symbol: Icons.lock_rounded,
                path: '/exams/lock',
                confirm: 'Lock this exam? Marks entry will be closed.',
                fixedBody: {'lock': 'true'},
                visibleKey: 'is_locked',
                visibleValues: ['false', '0', ''],
                idAs: 'exam_id'),
            const RAction(
                title: 'Unlock Exam',
                symbol: Icons.lock_open_rounded,
                path: '/exams/lock',
                confirm: 'Unlock this exam?',
                fixedBody: {'lock': 'false'},
                visibleKey: 'is_locked',
                visibleValues: ['true', '1'],
                idAs: 'exam_id')
          ],
          writeRoles: {AppRoles.examination, AppRoles.superadmin}),
      roles: examStaff),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/assessment-components',
          title: 'Assessment Components',
          symbol: Icons.layers_rounded,
          listPath: '/assessment-components',
          subtitleKeys: ['abbreviation', 'component_type', 'scholastic_type'],
          trailingKey: 'max_marks',
          statusKey: 'is_active',
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(
                key: 'abbreviation', label: 'Abbreviation', required: true),
            const RField(
                key: 'max_marks', label: 'Max marks', kind: RKind.number),
            RField(
                key: 'component_type',
                label: 'Type',
                kind: RKind.select(
                    [RChoice('MARKS', 'Marks'), RChoice('GRADE', 'Grade')]),
                required: true),
            RField(
                key: 'scholastic_type',
                label: 'Area',
                kind: RKind.select(
                    [RChoice('Scholastic'), RChoice('Co-Scholastic')]),
                required: true),
            const RField(
                key: 'is_internal', label: 'Internal', kind: RKind.flag),
            const RField(
                key: 'is_practical', label: 'Practical', kind: RKind.flag),
            const RField(key: 'is_active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/assessment-components',
          updatePath: '/assessment-components/{id}',
          deletePath: '/assessment-components/{id}'),
      roles: {AppRoles.examination, AppRoles.coordinator, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/combined-exam-schemes',
          title: 'Combined Exam Schemes',
          symbol: Icons.merge_rounded,
          listPath: '/combined-exam-schemes',
          titleKey: 'subject.name',
          subtitleKeys: ['class.class_name', 'exam.name'],
          trailingKey: 'weightage_percent',
          trailingKind: RKind.percent,
          filters: [
            RFilter(
                param: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RFilter(
                param: 'subject_id',
                label: 'Subject',
                kind: RKind.lookup(subjects)),
          ],
          fields: [
            RField(
                    key: 'class_id',
                    label: 'Class',
                    kind: RKind.lookup(classes),
                    inDetail: false,
                    required: true)
                .createOnly(),
            RField(
                    key: 'subject_id',
                    label: 'Subject',
                    kind: RKind.lookup(subjects),
                    inDetail: false,
                    required: true)
                .createOnly(),
            RField(
                    key: 'exam_id',
                    label: 'Exam',
                    kind: RKind.lookup(examSource),
                    inDetail: false,
                    required: true)
                .createOnly(),
            const RField(
                key: 'weightage_percent',
                label: 'Weightage (%)',
                kind: RKind.percent,
                required: true),
          ],
          createPath: '/combined-exam-schemes',
          updatePath: '/combined-exam-schemes/{id}',
          deletePath: '/combined-exam-schemes/{id}'),
      roles: {AppRoles.examination, AppRoles.coordinator, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/syllabus-teacher-assignment',
          title: 'Syllabus Teachers',
          subtitle: 'Who prepares the syllabus of each subject',
          symbol: Icons.assignment_ind_rounded,
          listPath: '/class-subject-syllabus-teachers',
          titleKey: 'Subject.name',
          subtitleKeys: ['Class.class_name', 'Teacher.name'],
          searchKeys: ['Subject.name', 'Class.class_name', 'Teacher.name'],
          note: 'Assigning a class and subject again replaces its teacher.',
          fields: [
            RField(
                key: 'class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                inDetail: false,
                required: true),
            RField(
                key: 'subject_id',
                label: 'Subject',
                kind: RKind.lookup(subjects),
                inDetail: false,
                required: true),
            RField(
                key: 'teacher_id',
                label: 'Teacher',
                kind: RKind.lookup(const RSource(
                    path: '/teachers',
// Without this, `id` is the employee's id, not the user's.
                    query: {'minimal': '1'},
                    value: 'user_id',
                    label: 'name',
                    keys: ['teachers', 'data'])),
                inDetail: false,
                required: true),
          ],
          createPath: '/class-subject-syllabus-teachers/upsert',
          deletePath: '/class-subject-syllabus-teachers/{id}'),
      roles: {AppRoles.coordinator, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/exam-schedules',
          title: 'Exam Schedules',
          symbol: Icons.view_timeline_rounded,
          listPath: '/exam-schedules',
          titleKey: 'subject.name|Subject.name|subject_name',
          subtitleKeys: [
            'exam.name|Exam.name|exam_name',
            'class.class_name|Class.class_name|class_name',
            'section.section_name|Section.section_name|section_name',
            'exam_date',
            'start_time'
          ],
          statusKey: 'is_published',
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions)),
            RFilter(param: 'term_id', label: 'Term', kind: RKind.lookup(terms)),
            RFilter(
                param: 'exam_id',
                label: 'Exam',
                kind: RKind.lookup(examSource)),
            RFilter(
                param: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RFilter(
                param: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections))
          ],
          fields: [
            RField(
                key: 'session.name|session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true,
                formKey: 'session_id'),
            RField(
                key: 'term.name|term_id',
                label: 'Term',
                kind: RKind.lookup(terms),
                required: true,
                formKey: 'term_id'),
            RField(
                key: 'exam.name|Exam.name|exam_id',
                label: 'Exam',
                kind: RKind.lookup(examSource),
                required: true,
                formKey: 'exam_id'),
            RField(
                key: 'class.class_name|Class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key: 'section.section_name|Section.section_name|section_id',
                label: 'Section',
                kind: RKind.lookup(sections),
                formKey: 'section_id'),
            RField(
                key: 'subject.name|Subject.name|subject_id',
                label: 'Subject',
                kind: RKind.lookup(subjects),
                required: true,
                formKey: 'subject_id'),
            const RField(
                key: 'exam_date',
                label: 'Date',
                kind: RKind.date,
                required: true),
            const RField(
                key: 'start_time', label: 'Start (HH:MM)', required: true),
            const RField(key: 'end_time', label: 'End (HH:MM)', required: true)
          ],
          createPath: '/exam-schedules',
          updatePath: '/exam-schedules/{id}',
          deletePath: '/exam-schedules/{id}',
          writeRoles: {
            AppRoles.examination,
            AppRoles.coordinator,
            AppRoles.superadmin
          },
          exportPath: '/exam-schedules/export',
          exportFormat: 'xlsx',
          importPath: '/exam-schedules/import',
          toolActions: [
            RAction(
                title: 'Bulk create schedules',
                symbol: Icons.apps_rounded,
                path: '/exam-schedules/bulk',
                inputs: [
                  RField(
                      key: 'session_id',
                      label: 'Session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'term_id',
                      label: 'Term',
                      kind: RKind.lookup(terms),
                      required: true),
                  RField(
                      key: 'exam_id',
                      label: 'Exam',
                      kind: RKind.lookup(examSource),
                      required: true),
                  RField(
                      key: 'class_id',
                      label: 'Class',
                      kind: RKind.lookup(classes),
                      required: true,
                      inBody: false),
                  RField(
                      key: 'section_ids',
                      label: 'Sections (none = whole class)',
                      kind: RKind.multiLookup(sections),
                      inBody: false),
                  RField(
                      key: 'subject_ids',
                      label: 'Subjects',
                      kind: RKind.multiLookup(subjects),
                      required: true,
                      inBody: false),
                  const RField(
                      key: 'exam_date',
                      label: 'Date',
                      kind: RKind.date,
                      required: true),
                  const RField(
                      key: 'start_time',
                      label: 'Start (HH:MM)',
                      required: true),
                  const RField(
                      key: 'end_time', label: 'End (HH:MM)', required: true)
                ],
                bodyBuilder: 'examScheduleBulk'),
            RAction(
                title: 'Generate from exam scheme',
                symbol: Icons.auto_fix_high_rounded,
                path: '/exam-schedules/generate-from-scheme',
                inputs: [
                  RField(
                      key: 'session_id',
                      label: 'Session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'term_id',
                      label: 'Term',
                      kind: RKind.lookup(terms),
                      required: true),
                  RField(
                      key: 'exam_id',
                      label: 'Exam',
                      kind: RKind.lookup(examSource),
                      required: true),
                  RField(
                      key: 'class_id',
                      label: 'Class',
                      kind: RKind.lookup(classes),
                      required: true),
                  RField(
                      key: 'section_id',
                      label: 'Section',
                      kind: RKind.lookup(sections),
                      required: true)
                ]),
            RAction(
                title: 'Copy class schedule',
                symbol: Icons.file_copy_rounded,
                path: '/exam-schedules/copy-class',
                inputs: [
                  RField(
                      key: 'from_session_id',
                      label: 'From session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'from_class_id',
                      label: 'From class',
                      kind: RKind.lookup(classes),
                      required: true),
                  RField(
                      key: 'to_session_id',
                      label: 'To session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'to_class_id',
                      label: 'To class',
                      kind: RKind.lookup(classes),
                      required: true),
                  const RField(
                      key: 'overwrite',
                      label: 'Overwrite existing',
                      kind: RKind.flag)
                ]),
            const RAction(
                title: 'Publish date sheet (filtered)',
                symbol: Icons.send_rounded,
                method: 'PUT',
                path: '/exam-schedules/publication',
                confirm:
                    'Publish the schedules matching the current filters? Students and parents are notified.',
                fixedBody: {'publish': 'true'},
                bodyBuilder: 'filtersBody'),
            const RAction(
                title: 'Unpublish date sheet (filtered)',
                symbol: Icons.visibility_off_rounded,
                method: 'PUT',
                path: '/exam-schedules/publication',
                confirm:
                    'Unpublish the schedules matching the current filters?',
                fixedBody: {'publish': 'false'},
                bodyBuilder: 'filtersBody'),
            const RAction(
                title: 'Delete displayed schedules',
                symbol: Icons.delete_outline_rounded,
                method: 'DELETE',
                path: '/exam-schedules/displayed',
                confirm: 'Delete every schedule currently listed?',
                destructive: true,
                bodyBuilder: 'displayedIds')
          ]),
      roles: {
        AppRoles.examination,
        AppRoles.coordinator,
        AppRoles.principal,
        AppRoles.superadmin
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/exam-schemes',
          title: 'Exam Schemes',
          symbol: Icons.list_alt_rounded,
          listPath: '/exam-schemes',
          titleKey: 'subject.name|Subject.name|subject_name',
          subtitleKeys: [
            'class.class_name|Class.class_name|class_name',
            'term.name|Term.name|term_name',
            'component.name|AssessmentComponent.name|component_name'
          ],
          trailingKey: 'weightage_percent',
          trailingKind: RKind.percent,
          statusKey: 'is_locked',
          filters: [
            RFilter(
                param: 'session_id',
                label: 'Session',
                kind: RKind.lookup(sessions)),
            RFilter(
                param: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RFilter(param: 'term_id', label: 'Term', kind: RKind.lookup(terms))
          ],
          fields: [
            RField(
                key: 'session.name|session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true,
                formKey: 'session_id'),
            RField(
                key: 'class.class_name|Class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key: 'subject.name|Subject.name|subject_id',
                label: 'Subject',
                kind: RKind.lookup(subjects),
                required: true,
                formKey: 'subject_id'),
            RField(
                key: 'term.name|Term.name|term_id',
                label: 'Term',
                kind: RKind.lookup(terms),
                required: true,
                formKey: 'term_id'),
            RField(
                key: 'component.name|AssessmentComponent.name|component_id',
                label: 'Component',
                kind: RKind.lookup(componentSource),
                required: true,
                formKey: 'component_id'),
            const RField(
                key: 'weightage_percent',
                label: 'Weightage %',
                kind: RKind.percent),
            const RField(
                key: 'max_marks_override',
                label: 'Max marks override',
                kind: RKind.number),
            const RField(
                key: 'is_locked',
                label: 'Locked',
                kind: RKind.flag,
                inForm: false)
          ],
          createPath: '/exam-schemes',
          updatePath: '/exam-schemes/{id}',
          deletePath: '/exam-schemes/{id}',
          actions: [
            const RAction(
                title: 'Move to position',
                symbol: Icons.swap_vert_rounded,
                path: '/exam-schemes/reorder',
                inputs: [
                  RField(
                      key: 'position',
                      label: 'New position (1 = first in this list)',
                      kind: RKind.number,
                      required: true,
                      inBody: false)
                ],
                bodyBuilder: 'reorderSchemes'),
            const RAction(
                title: 'Lock Scheme',
                symbol: Icons.lock_rounded,
                method: 'PATCH',
                path: '/exam-schemes/{id}/lock',
                fixedBody: {'is_locked': 'true'},
                visibleKey: 'is_locked',
                visibleValues: ['false', '0', '']),
            const RAction(
                title: 'Unlock Scheme',
                symbol: Icons.lock_open_rounded,
                method: 'PATCH',
                path: '/exam-schemes/{id}/lock',
                fixedBody: {'is_locked': 'false'},
                visibleKey: 'is_locked',
                visibleValues: ['true', '1'])
          ],
          writeRoles: {AppRoles.examination, AppRoles.superadmin},
          exportPath: '/exam-schemes/export',
          exportFormat: 'xlsx',
          importPath: '/exam-schemes/import',
          toolActions: [
            RAction(
                title: 'Set evaluation mode',
                symbol: Icons.tune_rounded,
                path: '/exam-schemes/eval-mode',
                inputs: [
                  RField(
                      key: 'session_id',
                      label: 'Session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'class_id',
                      label: 'Class',
                      kind: RKind.lookup(classes),
                      required: true),
                  RField(
                      key: 'subject_id',
                      label: 'Subject',
                      kind: RKind.lookup(subjects),
                      required: true),
                  RField(
                      key: 'term_id',
                      label: 'Term',
                      kind: RKind.lookup(terms),
                      required: true),
                  RField(
                      key: 'evaluation_mode',
                      label: 'Evaluation',
                      kind: RKind.select([
                        RChoice('MARKS', 'Marks entry'),
                        RChoice('GRADE', 'Grade entry')
                      ]),
                      required: true),
                  RField(
                      key: 'subject_type',
                      label: 'Subject type',
                      kind: RKind.select(
                          [RChoice('Scholastic'), RChoice('Co-Scholastic')]),
                      required: true)
                ]),
            RAction(
                title: 'Duplicate to other subjects',
                symbol: Icons.file_copy_rounded,
                path: '/exam-schemes/bulk-duplicate',
                inputs: [
                  RField(
                      key: 'session_id',
                      label: 'Session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'from_subject_id',
                      label: 'From subject',
                      kind: RKind.lookup(subjects),
                      required: true),
                  RField(
                      key: 'to_subject_ids',
                      label: 'To subjects',
                      kind: RKind.multiLookup(subjects),
                      required: true),
                  RField(
                      key: 'class_id',
                      label: 'Class (empty = all)',
                      kind: RKind.lookup(classes)),
                  const RField(
                      key: 'overwrite',
                      label: 'Overwrite existing',
                      kind: RKind.flag)
                ]),
            RAction(
                title: 'Copy class schemes',
                symbol: Icons.copy_rounded,
                path: '/exam-schemes/copy-class',
                inputs: [
                  RField(
                      key: 'from_session_id',
                      label: 'From session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'from_class_id',
                      label: 'From class',
                      kind: RKind.lookup(classes),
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
                title: 'Copy term schemes',
                symbol: Icons.edit_calendar_rounded,
                path: '/exam-schemes/copy-term',
                inputs: [
                  RField(
                      key: 'session_id',
                      label: 'Session',
                      kind: RKind.lookup(sessions),
                      required: true),
                  RField(
                      key: 'from_term_id',
                      label: 'From term',
                      kind: RKind.lookup(terms),
                      required: true),
                  RField(
                      key: 'to_term_id',
                      label: 'To term',
                      kind: RKind.lookup(terms),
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
      roles: {AppRoles.examination, AppRoles.coordinator, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/marks-access-management',
          title: 'Marks Entry Access',
          symbol: Icons.security_rounded,
          listPath: '/marks-access',
          listKeys: ['access'],
          titleKey: 'teacher.name|user.name|teacher_name',
          subtitleKeys: [
            'class.class_name|class_name',
            'section.section_name|section_name',
            'subject.name|subject_name',
            'exam_name'
          ],
          statusKey: 'status',
          fields: [
            RField(
                key: 'teacher.name|teacher_id',
                label: 'Teacher',
                kind: RKind.lookup(const RSource(
                    path: '/teachers',
                    query: {'minimal': '1'},
                    label: 'name|user.name',
                    keys: ['teachers', 'data'])),
                required: true,
                formKey: 'teacher_id'),
            RField(
                key: 'session.name|session_id',
                label: 'Session',
                kind: RKind.lookup(sessions),
                required: true,
                formKey: 'session_id'),
            RField(
                key: 'class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key: 'section.section_name|section_id',
                label: 'Section',
                kind: RKind.lookup(sections),
                required: true,
                formKey: 'section_id'),
            RField(
                key: 'subject.name|subject_id',
                label: 'Subject',
                kind: RKind.lookup(subjects),
                required: true,
                formKey: 'subject_id')
          ],
          createPath: '/marks-access',
          deletePath: '/marks-access/{id}',
          actions: [
            const RAction(
                title: 'Deactivate',
                symbol: Icons.pause_circle_outline_rounded,
                method: 'PUT',
                path: '/marks-access/{id}',
                confirm: 'Deactivate this access?',
                fixedBody: {'status': 'INACTIVE'},
                visibleKey: 'status',
                visibleValues: ['ACTIVE']),
            const RAction(
                title: 'Activate',
                symbol: Icons.play_circle_outline_rounded,
                method: 'PUT',
                path: '/marks-access/{id}',
                fixedBody: {'status': 'ACTIVE'},
                visibleKey: 'status',
                visibleValues: ['INACTIVE'])
          ]),
      roles: {AppRoles.examination, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/class-co-scholastic-mapping',
          title: 'Class Co-Scholastic Mapping',
          symbol: Icons.account_tree_rounded,
          listPath: '/class-co-scholastic-areas',
          titleKey: 'area.name|CoScholasticArea.name|area_name',
          subtitleKeys: [
            'class.class_name|Class.class_name|class_name',
            'term.name|Term.name|term_name'
          ],
          filters: [
            RFilter(
                param: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RFilter(param: 'term_id', label: 'Term', kind: RKind.lookup(terms))
          ],
          fields: [
            RField(
                key: 'class.class_name|Class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key: 'area.name|CoScholasticArea.name|area_id',
                label: 'Area',
                kind: RKind.lookup(areaSource),
                required: true,
                formKey: 'area_id'),
            RField(
                key: 'term.name|Term.name|term_id',
                label: 'Term',
                kind: RKind.lookup(terms),
                required: true,
                formKey: 'term_id')
          ],
          createPath: '/class-co-scholastic-areas',
          updatePath: '/class-co-scholastic-areas/{id}',
          deletePath: '/class-co-scholastic-areas/{id}'),
      roles: {AppRoles.examination, AppRoles.coordinator, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/assign-report-card-format',
          title: 'Assign Report Card Format',
          symbol: Icons.assignment_rounded,
          listPath: '/report-card-formats',
          titleKey: 'title|format_key',
          subtitleKeys: ['format_key', 'orientation'],
          statusKey: 'is_active',
          fields: [
            RField(
                key: 'class.class_name|class_id',
                label: 'Class',
                kind: RKind.lookup(classes),
                required: true,
                formKey: 'class_id'),
            RField(
                key: 'section.section_name|section_id',
                label: 'Section',
                kind: RKind.lookup(sections),
                required: true,
                formKey: 'section_id'),
            RField(
                key: 'format.title|format_id',
                label: 'Format',
                kind: RKind.lookup(reportFormatSource),
                required: true,
                formKey: 'format_id')
          ],
          createPath: '/report-card-formats/assign'),
      roles: {AppRoles.examination, AppRoles.coordinator, AppRoles.superadmin}),
  expenseSpec(
      route: '/examination-expenses',
      base: '/examination-expenses',
      title: 'Examination Expenses',
      roles: {AppRoles.examination, AppRoles.superadmin}),
  expenseCategorySpec(
      route: '/examination-expenses/categories',
      base: '/examination-expenses',
      roles: {AppRoles.examination, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/exam-dashboard',
          title: 'Examination Dashboard',
          symbol: Icons.speed_rounded,
          listPath: '/exams',
          titleKey: 'name',
          subtitleKeys: ['term.name', 'exam_type', 'start_date'],
          trailingKey: 'end_date',
          trailingKind: RKind.date,
          statusKey: 'is_locked',
          fields: readOnly([
            const RField(key: 'name', label: 'Exam'),
            const RField(key: 'term.name', label: 'Term'),
            const RField(key: 'exam_type', label: 'Type'),
            const RField(key: 'start_date', label: 'Starts', kind: RKind.date),
            const RField(key: 'end_date', label: 'Ends', kind: RKind.date),
            const RField(key: 'is_locked', label: 'Locked', kind: RKind.flag)
          ]),
          summaries: [const RSummary(label: 'Exams', key: null)],
          note:
              'Exams this session. Schemes, schedules and formats have their own pages; the pending-marks summary is not served by the backend.'),
      roles: {
        AppRoles.examination,
        AppRoles.coordinator,
        AppRoles.principal,
        AppRoles.superadmin
      })
];

ResourceEntry expenseSpec(
        {required String route,
        required String base,
        required String title,
        required Set<String> roles}) =>
    ResourceEntry(
        spec: ResourceSpec(
            route: route,
            title: title,
            symbol: Icons.credit_card_rounded,
            listPath: base,
            listKeys: ['expenses'],
            titleKey: 'payee|description',
            subtitleKeys: [
              'category.name|category_name',
              'expense_date',
              'payment_mode'
            ],
            trailingKey: 'amount',
            trailingKind: RKind.money,
            statusKey: 'status',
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
                  param: 'category_id',
                  label: 'Category',
                  kind: RKind.lookup(RSource(
                      path: base + '/categories',
                      label: 'name',
                      keys: ['categories', 'data']))),
              const RFilter(
                  param: 'date_from', label: 'From', kind: RKind.date),
              const RFilter(param: 'date_to', label: 'To', kind: RKind.date)
            ],
            fields: [
              const RField(
                  key: 'expense_date',
                  label: 'Date',
                  kind: RKind.date,
                  required: true),
              RField(
                  key: 'category.name|category_id',
                  label: 'Category',
                  kind: RKind.lookup(RSource(
                      path: base + '/categories',
                      label: 'name',
                      keys: ['categories', 'data'])),
                  required: true,
                  formKey: 'category_id'),
              const RField(
                  key: 'amount',
                  label: 'Amount',
                  kind: RKind.money,
                  required: true),
              RField(
                  key: 'session.name|session_id',
                  label: 'Session',
                  kind: RKind.lookup(sessions),
                  formKey: 'session_id'),
              const RField(key: 'payee', label: 'Payee'),
              const RField(key: 'payment_mode', label: 'Payment mode'),
              const RField(key: 'reference_no', label: 'Reference no.'),
              const RField(
                  key: 'description',
                  label: 'Description',
                  kind: RKind.multiline),
              RField(
                  key: 'bill',
                  label: 'Bill image / PDF',
                  kind: RKind.file(RAccept.document),
                  inDetail: false),
              const RField(key: 'bill_url', label: 'Bill', inForm: false)
            ],
            createPath: base,
            updatePath: base + '/{id}',
            updateMethod: 'PUT',
            actions: [
              RAction(
                  title: 'Cancel Expense',
                  symbol: Icons.cancel_outlined,
                  path: base + '/{id}/cancel',
                  confirm: 'Cancel this expense?',
                  destructive: true,
                  inputs: [
                    const RField(key: 'reason', label: 'Reason', required: true)
                  ],
                  visibleKey: 'status',
                  visibleValues: ['active'])
            ],
            summaries: [
              const RSummary(label: 'Expenses', key: null),
              const RSummary(label: 'Total', key: 'amount', kind: RKind.money)
            ],
            multipart: true),
        roles: roles);

ResourceEntry expenseCategorySpec(
        {required String route,
        required String base,
        required Set<String> roles}) =>
    ResourceEntry(
        spec: ResourceSpec(
            route: route,
            title: 'Expense Categories',
            symbol: Icons.sell_rounded,
            listPath: base + '/categories',
            listKeys: ['categories', 'data'],
            titleKey: 'name',
            subtitleKeys: ['description'],
            statusKey: 'is_active',
            fields: [
              const RField(key: 'name', label: 'Name', required: true),
              const RField(
                  key: 'description',
                  label: 'Description',
                  kind: RKind.multiline),
              const RField(key: 'is_active', label: 'Active', kind: RKind.flag)
            ],
            createPath: base + '/categories',
            updatePath: base + '/categories/{id}',
            updateMethod: 'PUT'),
        roles: roles);
