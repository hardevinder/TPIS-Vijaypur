import 'dart:convert';

import 'package:flutter/material.dart';

class AppRoles {
  static const String student = 'student';
  static const String teacher = 'teacher';
  static const String departmentHod = 'department_hod';
  static const String coordinator = 'academic_coordinator';
  static const String superadmin = 'superadmin';
  static const String admin = 'admin';
  static const String principal = 'principal';
  static const String admission = 'admission';
  static const String healthStaff = 'health_staff';
  static const String librarian = 'librarian';
  static const String inventoryAdmin = 'inventoryadmin';
  static const String storeIncharge = 'storeincharge';
  static const String labIncharge = 'labincharge';
  static const String accounts = 'accounts';
  static const String hr = 'hr';
  static const String transport = 'transport';
  static const String driver = 'driver';
  static const String examination = 'examination';
  static const String frontoffice = 'frontoffice';

  /// The 19 workspaces, in the order used to pick a default. Identical to the
  /// Apple app's RoleManager.
  static const List<String> mobileRolePriority = [
    superadmin,
    admin,
    principal,
    frontoffice,
    admission,
    healthStaff,
    librarian,
    inventoryAdmin,
    storeIncharge,
    labIncharge,
    accounts,
    hr,
    transport,
    driver,
    examination,
    coordinator,
    departmentHod,
    teacher,
    student,
  ];

  static String normalize(String? role) {
    final value = (role ?? '').trim().toLowerCase().replaceAll('-', '_');

    switch (value) {
      case 'super admin':
      case 'super_admin':
      case 'superadmin':
        return superadmin;
      case 'admin':
      case 'administrator':
        return admin;
      case 'principal':
      case 'school principal':
      case 'headmaster':
      case 'head master':
        return principal;
      case 'admission':
      case 'admissions':
      case 'admission officer':
        return admission;
      case 'health_staff':
      case 'health staff':
      case 'healthstaff':
      case 'doctor':
      case 'nurse':
      case 'medical_officer':
      case 'medical officer':
        return healthStaff;
      case 'librarian':
      case 'library':
      case 'libraryadmin':
      case 'library_admin':
      case 'library admin':
        return librarian;
      case 'inventoryadmin':
      case 'inventory_admin':
      case 'inventory admin':
        return inventoryAdmin;
      case 'storeincharge':
      case 'store_incharge':
      case 'store incharge':
      case 'store in_charge':
        return storeIncharge;
      case 'labincharge':
      case 'lab_incharge':
      case 'lab incharge':
      case 'lab in_charge':
        return labIncharge;
      case 'account':
      case 'accounts':
      case 'accountant':
      case 'finance':
      case 'fees':
        return accounts;
      case 'hr':
      case 'human resources':
      case 'human_resources':
        return hr;
      case 'transport':
      case 'transportation':
      case 'transport_admin':
      case 'transporter':
        return transport;
      case 'driver':
      case 'transport_driver':
        return driver;
      case 'examination':
      case 'exam':
      case 'exams':
        return examination;
      case 'front office':
      case 'front_office':
      case 'frontoffice':
        return frontoffice;
      case 'coordinator':
      case 'academic coordinator':
      case 'academic_coordinator':
        return coordinator;
      case 'department hod':
      case 'department_hod':
      case 'hod':
        return departmentHod;
      case 'teacher':
      case 'faculty':
        return teacher;
      case 'student':
      case 'parent':
        return student;
      default:
        return value;
    }
  }

  static bool isMobileSupported(String role) {
    return mobileRolePriority.contains(normalize(role));
  }

  static bool isStaff(String role) {
    final normalized = normalize(role);
    return normalized != student && mobileRolePriority.contains(normalized);
  }

  /// Web routes whose guard admits superadmin but not admin.
  static const Set<String> superadminOnlyRoutes = {
    '/portal-theme',
    '/users',
    '/class-co-scholastic-mapping',
    '/website-manager',
    '/access-control',
    '/role-permissions',
  };

  /// Role used to decide page access. Catalog role sets name `superadmin`
  /// where the web says "admin or superadmin", so a plain admin is treated as
  /// superadmin there, except on superadmin-only routes.
  static String accessRole(String raw, [String? route]) {
    final role = normalize(raw);
    if (role != admin) return role;
    if (route != null &&
        superadminOnlyRoutes.contains(route.split('?').first.toLowerCase())) {
      return admin;
    }
    return superadmin;
  }

  /// In-page actions. A set that is exactly {superadmin} mirrors a
  /// superadmin-only rule on the server, so plain admin is refused there.
  static bool actionAllows(Set<String> allowed, String role) {
    final r = normalize(role);
    if (allowed.contains(r)) return true;
    return r == admin && allowed.contains(superadmin) && allowed.length > 1;
  }

  static String label(String role) {
    switch (normalize(role)) {
      case superadmin:
        return 'Super Admin';
      case admin:
        return 'Admin';
      case principal:
        return 'Principal';
      case admission:
        return 'Admissions';
      case healthStaff:
        return 'Health Staff';
      case librarian:
        return 'Librarian';
      case inventoryAdmin:
        return 'Inventory Admin';
      case storeIncharge:
        return 'Store In-charge';
      case labIncharge:
        return 'Lab In-charge';
      case accounts:
        return 'Accounts';
      case hr:
        return 'HR';
      case transport:
        return 'Transport';
      case driver:
        return 'Transport Driver';
      case examination:
        return 'Examination';
      case frontoffice:
        return 'Front Office';
      case coordinator:
        return 'Coordinator';
      case departmentHod:
        return 'Department HOD';
      case teacher:
        return 'Teacher';
      case student:
        return 'Student';
      default:
        final normalized = normalize(role);
        if (normalized.isEmpty) return 'User';
        return normalized
            .split('_')
            .where((part) => part.isNotEmpty)
            .map((part) => part[0].toUpperCase() + part.substring(1))
            .join(' ');
    }
  }

  /// Every workspace lives in the same shell; the active role decides content.
  static String dashboardRoute(String role) => '/home';

  static IconData icon(String role) {
    switch (normalize(role)) {
      case superadmin:
        return Icons.shield_rounded;
      case admin:
        return Icons.admin_panel_settings_rounded;
      case principal:
        return Icons.account_balance_rounded;
      case frontoffice:
        return Icons.meeting_room_rounded;
      case admission:
        return Icons.person_add_alt_1_rounded;
      case healthStaff:
        return Icons.medical_services_rounded;
      case librarian:
        return Icons.local_library_rounded;
      case inventoryAdmin:
      case storeIncharge:
        return Icons.inventory_2_rounded;
      case labIncharge:
        return Icons.science_rounded;
      case accounts:
        return Icons.currency_rupee_rounded;
      case hr:
        return Icons.groups_rounded;
      case transport:
        return Icons.directions_bus_rounded;
      case driver:
        return Icons.drive_eta_rounded;
      case examination:
        return Icons.fact_check_rounded;
      case coordinator:
        return Icons.hub_rounded;
      case departmentHod:
        return Icons.supervisor_account_rounded;
      case teacher:
        return Icons.school_rounded;
      default:
        return Icons.person_rounded;
    }
  }

  static List<String> supportedFrom(List<String> roles) {
    final normalized = roles.map(normalize).where((role) => role.isNotEmpty);
    final unique = <String>{...normalized};
    return mobileRolePriority.where(unique.contains).toList();
  }

  static String defaultMobileRole(List<String> roles, {String fallback = ''}) {
    final supported = supportedFrom(roles);
    if (supported.isNotEmpty) return supported.first;

    final normalizedFallback = normalize(fallback);
    if (normalizedFallback.isNotEmpty) return normalizedFallback;

    return roles.isNotEmpty ? normalize(roles.first) : '';
  }

  static List<String> extractRoles(Map<String, dynamic> data, dynamic user) {
    final values = <String>[];

    void addRole(dynamic raw) {
      if (raw == null) return;

      if (raw is String) {
        final role = normalize(raw);
        if (role.isNotEmpty) values.add(role);
        return;
      }

      if (raw is Map) {
        addRole(raw['slug'] ?? raw['name'] ?? raw['role'] ?? raw['code']);
        return;
      }

      final role = normalize(raw.toString());
      if (role.isNotEmpty && role != 'null') values.add(role);
    }

    void addRoles(dynamic raw) {
      if (raw is List) {
        for (final item in raw) {
          addRole(item);
        }
      } else {
        addRole(raw);
      }
    }

    addRoles(data['roles'] ?? data['Roles']);
    addRole(data['role'] ?? data['activeRole']);

    if (user is Map) {
      addRoles(user['roles'] ?? user['Roles']);
      addRole(user['role'] ?? user['activeRole']);
    }

    return values.toSet().toList();
  }

  static List<String> decodeStoredRoles(String? stored) {
    if (stored == null || stored.trim().isEmpty) return [];

    try {
      final decoded = jsonDecode(stored);
      if (decoded is List) {
        return decoded.map((role) => normalize(role.toString())).toList();
      }
    } catch (_) {
      // Fall back to comma-separated legacy storage.
    }

    return stored
        .split(',')
        .map(normalize)
        .where((role) => role.isNotEmpty)
        .toList();
  }
}
