import 'package:flutter/material.dart';

import 'module_item.dart';

/// Groups for the Modules tab, derived from each route.
enum ModuleGroup {
  academics('Academics', Icons.menu_book_rounded),
  examinations('Examinations', Icons.fact_check_rounded),
  communication('Communication', Icons.forum_rounded),
  finance('Finance', Icons.currency_rupee_rounded),
  people('People & HR', Icons.groups_rounded),
  transport('Transport', Icons.directions_bus_rounded),
  resources('Library & Inventory', Icons.inventory_2_rounded),
  studentLife('Student Life', Icons.health_and_safety_rounded),
  administration('Administration', Icons.settings_suggest_rounded),
  personal('My Space', Icons.person_rounded);

  final String label;
  final IconData icon;
  const ModuleGroup(this.label, this.icon);

  static ModuleGroup of(ModuleItem item) {
    final r = item.route.toLowerCase();
    bool has(List<String> keys) => keys.any(r.contains);
    if (has([
      'change-password',
      'my-',
      'document-vault',
      'official-documents',
      'settings',
      '/support',
      'teacher/staff-leadership',
      'notifications',
      'teacher-performance',
      '/leave',
      'employee-leave-request'
    ])) {
      return personal;
    }
    if (has(['library', 'inventory'])) return resources;
    if (has(['transport', 'bus', 'driver', 'vehicle', 'route'])) {
      return transport;
    }
    if (has([
      'exam',
      'marks',
      'result',
      'report-card',
      'invigilation',
      'script',
      'evaluation',
      'assessment',
      'date-sheet',
      'co-scholastic',
      'remarks',
      'promotion-decision',
      'grade-scheme',
      'term'
    ])) {
      return examinations;
    }
    if (has([
      'fee',
      'accounts',
      'collection',
      'concession',
      'transaction',
      'bank',
      'payment',
      'opening-balances',
      'expense',
      'reports/day',
      'student-due',
      'total-due'
    ])) {
      return finance;
    }
    if (has([
      'message',
      'chat',
      'circular',
      'visitor',
      'gate-pass',
      'action-inbox',
      'ptm',
      'enquir',
      'whatsapp'
    ])) {
      return communication;
    }
    if (has([
      '/hr',
      'employee',
      'department',
      'payroll',
      'leave-types',
      'staff-leadership'
    ])) {
      return people;
    }
    if (has([
      'health',
      'hpe',
      'anecdotal',
      'readiness',
      'lost-found',
      'house',
      'leadership',
      'activities',
      'consent',
      'disciplin',
      'mentoring'
    ])) {
      return studentLife;
    }
    if (has([
      'superadmin',
      'permission',
      'access-control',
      'academic-year',
      'sessions',
      'ai-settings',
      'institution',
      'users',
      'website',
      'portal-theme',
      'user-accounts',
      'settings',
      'command-center'
    ])) {
      return administration;
    }
    return academics;
  }

  static Map<ModuleGroup, List<ModuleItem>> group(List<ModuleItem> items) {
    final out = <ModuleGroup, List<ModuleItem>>{};
    for (final g in values) {
      final list = [
        for (final i in items)
          if (of(i) == g) i
      ];
      if (list.isNotEmpty) out[g] = list;
    }
    return out;
  }
}
