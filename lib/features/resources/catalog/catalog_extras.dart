// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';

final Set<String> reportCardAdmins = {
  AppRoles.examination,
  AppRoles.coordinator,
  AppRoles.superadmin
};

final List<ResourceEntry> extras = [
  templateSpec(
      route: '/report-card-template-studio',
      title: 'Report Card Template Studio'),
  templateSpec(route: '/report-card-designer', title: 'Report Card Designer'),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/report-card-formats',
          title: 'Report Card Formats',
          symbol: Icons.article_rounded,
          listPath: '/report-card-formats',
          titleKey: 'title',
          subtitleKeys: ['class_ids'],
          fields: [
            const RField(key: 'title', label: 'Title', required: true),
            RField(
                key: 'class_ids',
                label: 'Classes',
                kind: RKind.multiLookup(classes),
                required: true),
            const RField(
                key: 'header_html',
                label: 'Header HTML',
                kind: RKind.multiline,
                required: true),
            const RField(
                key: 'footer_html',
                label: 'Footer HTML',
                kind: RKind.multiline,
                required: true),
            RField(
                key: 'school_logo_url',
                label: 'School logo',
                kind: RKind.uploadedURL('/report-card-formats/upload-logo')),
            RField(
                key: 'board_logo_url',
                label: 'Board logo',
                kind: RKind.uploadedURL('/report-card-formats/upload-logo'))
          ],
          createPath: '/report-card-formats',
          updatePath: '/report-card-formats/{id}',
          deletePath: '/report-card-formats/{id}'),
      roles: reportCardAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/support',
          title: 'Help & Support',
          symbol: Icons.contact_support_rounded,
          listPath: '/api/support/tickets',
          listKeys: ['tickets'],
          idKey: 'ticket_no',
          titleKey: 'subject',
          subtitleKeys: [
            'ticket_no',
            'category',
            'priority',
            'updated_at|last_activity_at'
          ],
          statusKey: 'status',
          fields: [
            const RField(key: 'subject', label: 'Subject', required: true),
            RField(
                key: 'category',
                label: 'Category',
                kind: RKind.select([
                  RChoice('app_technical', 'ERP / App Technical Problem'),
                  RChoice('login', 'Login / Account'),
                  RChoice('fee_payment', 'Fee / Payment Technical Problem'),
                  RChoice('examination', 'Examination / Marks'),
                  RChoice('attendance', 'Attendance'),
                  RChoice('academic', 'Homework / Academic'),
                  RChoice('transport', 'Transport'),
                  RChoice('reports', 'Reports'),
                  RChoice('other', 'Other')
                ]),
                required: true),
            const RField(key: 'module', label: 'Module / screen'),
            RField(
                key: 'priority',
                label: 'Priority',
                kind: RKind.select(
                    plainChoices(['low', 'medium', 'high', 'urgent']))),
            const RField(
                key: 'description',
                label: 'Describe the problem',
                kind: RKind.multiline,
                required: true),
            RField(
                key: 'attachments',
                label: 'Screenshot / file',
                kind: RKind.file(RAccept.document),
                inDetail: false)
          ],
          createPath: '/api/support/tickets',
          actions: [
            RAction(
                title: 'Reply',
                symbol: Icons.reply_rounded,
                path: '/api/support/tickets/{ticket_no}/messages',
                inputs: [
                  const RField(
                      key: 'message',
                      label: 'Message',
                      kind: RKind.multiline,
                      required: true),
                  RField(
                      key: 'attachments',
                      label: 'Attachment',
                      kind: RKind.file(RAccept.document))
                ],
                multipart: true),
            const RAction(
                title: 'Reopen',
                symbol: Icons.refresh_rounded,
                path: '/api/support/tickets/{ticket_no}/reopen',
                confirm: 'Reopen this ticket?',
                fixedBody: {'reason': 'Issue still requires attention.'},
                visibleKey: 'status',
                visibleValues: ['resolved', 'closed'])
          ],
          multipart: true,
          readOnlyRoles: {},
          createFixed: {'appType': 'android'}),
      roles: everyMobileRole)
];

ResourceEntry templateSpec({required String route, required String title}) =>
    ResourceEntry(
        spec: ResourceSpec(
            route: route,
            title: title,
            symbol: Icons.filter_none_rounded,
            listPath: '/report-card/templates',
            listQuery: {'active': 'false'},
            listKeys: ['templates', 'data'],
            titleKey: 'name',
            subtitleKeys: ['category', 'orientation', 'notes'],
            statusKey: 'is_active',
            fields: [
              const RField(key: 'name', label: 'Name', required: true),
              RField(
                  key: 'category',
                  label: 'Category',
                  kind: RKind.select([
                    RChoice('primary', 'Primary'),
                    RChoice('middle', 'Middle'),
                    RChoice('senior', 'Senior'),
                    RChoice('custom', 'Custom')
                  ]),
                  required: true),
              RField(
                  key: 'orientation',
                  label: 'Orientation',
                  kind: RKind.select([
                    RChoice('portrait', 'Portrait'),
                    RChoice('landscape', 'Landscape')
                  ]),
                  required: true),
              RField(
                  key: 'session_id',
                  label: 'Session',
                  kind: RKind.lookup(sessions),
                  inDetail: false),
              RField(
                  key: 'class_ids',
                  label: 'Classes',
                  kind: RKind.multiLookup(classes)),
              const RField(
                  key: 'is_default', label: 'Default', kind: RKind.flag),
              const RField(key: 'notes', label: 'Notes', kind: RKind.multiline)
            ],
            createPath: '/report-card/templates',
            updatePath: '/report-card/templates/{id}',
            deletePath: '/report-card/templates/{id}',
            actions: [
              const RAction(
                  title: 'Make Default',
                  symbol: Icons.star_rounded,
                  method: 'PATCH',
                  path: '/report-card/templates/{id}/default',
                  visibleKey: 'is_default',
                  visibleValues: ['false', '0', '']),
              const RAction(
                  title: 'Activate',
                  symbol: Icons.check_circle_outline_rounded,
                  method: 'PATCH',
                  path: '/report-card/templates/{id}/status',
                  fixedBody: {'is_active': 'true'},
                  visibleKey: 'is_active',
                  visibleValues: ['false', '0', '']),
              const RAction(
                  title: 'Deactivate',
                  symbol: Icons.pause_circle_outline_rounded,
                  method: 'PATCH',
                  path: '/report-card/templates/{id}/status',
                  confirm: 'Deactivate this template?',
                  fixedBody: {'is_active': 'false'},
                  visibleKey: 'is_active',
                  visibleValues: ['true', '1']),
              const RAction(
                  title: 'Clone',
                  symbol: Icons.copy_all_rounded,
                  path: '/report-card/templates/{id}/clone',
                  inputs: [
                    RField(key: 'name', label: 'New name', required: true)
                  ]),
              RAction(
                  title: 'Upload Design',
                  symbol: Icons.add_photo_alternate_rounded,
                  path: '/report-card/templates/{id}/background',
                  inputs: [
                    RField(
                        key: 'file',
                        label: 'Design (PDF, PNG or JPG)',
                        kind: RKind.file(RAccept.any),
                        required: true)
                  ],
                  multipart: true),
              const RAction(
                  title: 'AI Detect Fields',
                  symbol: Icons.auto_awesome_rounded,
                  path: '/report-card/templates/{id}/ai-analyze',
                  confirm:
                      'AI will replace the current overlay field positions. Upload the design first.')
            ],
            note:
                'Fine-tuning field positions on the design (drag and drop) is done on a large screen.'),
        roles: reportCardAdmins);
