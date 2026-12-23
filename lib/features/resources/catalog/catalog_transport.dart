// Converted from the Apple app's catalog, which mirrors the web pages' own
// endpoints and fields. Edit here; the converter is not part of the build.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';
import 'catalog_masters.dart';

final Set<String> transportAdmins = {
  AppRoles.transport,
  AppRoles.accounts,
  AppRoles.superadmin
};

const RSource busSource =
    RSource(path: '/buses', label: 'bus_no', detail: 'reg_no');

const RSource operationalRouteSource = RSource(
    path: '/bus-operational-routes',
    label: 'route_name',
    detail: 'route_code',
    keys: ['routes', 'data']);

const RSource transportStaffSource = RSource(
    path: '/transport-staff',
    value: 'user_id|id',
    label: 'name|user.name',
    detail: 'role|staff_type',
    keys: ['staff', 'data', 'rows']);

final List<ResourceEntry> transport = [
  ResourceEntry(
      spec: ResourceSpec(
          route: '/buses',
          title: 'Buses',
          symbol: Icons.directions_bus_rounded,
          listPath: '/buses',
          titleKey: 'bus_no',
          subtitleKeys: [
            'reg_no',
            'driver.name|Driver.name',
            'conductor.name|Conductor.name'
          ],
          trailingKey: 'capacity',
          statusKey: 'active',
          fields: [
            const RField(
                key: 'bus_no',
                label: 'Bus no.',
                required: true,
                placeholder: 'BUS-1 / VAN-A'),
            const RField(
                key: 'reg_no',
                label: 'Registration no.',
                placeholder: 'PB10AB1234'),
            const RField(
                key: 'capacity', label: 'Capacity', kind: RKind.number),
            RField(
                key: 'driver.name|Driver.name|driver_user_id',
                label: 'Driver',
                kind: RKind.lookup(transportStaffSource),
                formKey: 'driver_user_id'),
            RField(
                key: 'conductor.name|Conductor.name|conductor_user_id',
                label: 'Conductor',
                kind: RKind.lookup(transportStaffSource),
                formKey: 'conductor_user_id'),
            const RField(key: 'active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/buses',
          updatePath: '/buses/{id}',
          deletePath: '/buses/{id}'),
      roles: transportAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/transportations',
          title: 'Transport Routes & Fees',
          symbol: Icons.map_rounded,
          listPath: '/transportations',
          titleKey: 'RouteName',
          subtitleKeys: ['Villages'],
          trailingKey: 'Cost',
          trailingKind: RKind.money,
          filters: [
            RFilter(
                param: 'session',
                label: 'Session',
                kind: RKind.lookup(const RSource(
                    path: '/sessions',
                    value: 'id',
                    label: 'name|session_name',
                    keys: ['sessions', 'data'])))
          ],
          fields: [
            RField(
                key: 'session',
                label: 'Session',
                kind: RKind.lookup(const RSource(
                    path: '/sessions',
                    value: 'id',
                    label: 'name|session_name',
                    keys: ['sessions', 'data'])),
                inDetail: false),
            const RField(key: 'RouteName', label: 'Route name', required: true),
            const RField(
                key: 'Villages',
                label: 'Villages (comma-separated)',
                kind: RKind.multiline),
            const RField(
                key: 'Cost', label: 'Cost', kind: RKind.money, required: true),
            const RField(
                key: 'finePercentage', label: 'Fine %', kind: RKind.percent),
            const RField(
                key: 'fineStartDate',
                label: 'Fine start date',
                kind: RKind.date)
          ],
          createPath: '/transportations?session={session}',
          updatePath: '/transportations/{id}?session={session}',
          deletePath: '/transportations/{id}',
          exportPath: '/transportations/export',
          exportFormat: 'xlsx',
          importPath: '/transportations/import',
          importFormFields: ['session']),
      roles: transportAdmins),
  ResourceEntry(
      spec: const ResourceSpec(
          route: '/actual-routes',
          title: 'Actual (Operational) Routes',
          symbol: Icons.route_rounded,
          listPath: '/bus-operational-routes',
          listQuery: {'include_inactive': '1'},
          listKeys: ['routes', 'data'],
          titleKey: 'route_name',
          subtitleKeys: ['route_code', 'description'],
          statusKey: 'active',
          fields: [
            RField(key: 'route_name', label: 'Route name', required: true),
            RField(key: 'route_code', label: 'Route code'),
            RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(key: 'active', label: 'Active', kind: RKind.flag)
          ],
          createPath: '/bus-operational-routes',
          updatePath: '/bus-operational-routes/{id}',
          deletePath: '/bus-operational-routes/{id}'),
      roles: transportAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/employee-transport-assignments',
          title: 'Assign Bus to Employees',
          symbol: Icons.manage_accounts_rounded,
          listPath: '/employee-transport-assignments',
          listKeys: ['assignments', 'data'],
          titleKey: 'employee.name|Employee.name|employee_name',
          subtitleKeys: [
            'pickupBus.bus_no|pickup_bus.bus_no|pickup_bus_no',
            'pickup_stop',
            'drop_stop',
            'start_date'
          ],
          statusKey: 'status',
          fields: [
            RField(
                key: 'employee.name|employee_id',
                label: 'Employee',
                kind: RKind.lookup(employees),
                required: true,
                formKey: 'employee_id'),
            RField(
                key: 'pickupBus.bus_no|pickup_bus_id',
                label: 'Pickup bus',
                kind: RKind.lookup(busSource),
                formKey: 'pickup_bus_id'),
            RField(
                key: 'pickupRoute.route_name|pickup_route_id',
                label: 'Pickup route',
                kind: RKind.lookup(operationalRouteSource),
                formKey: 'pickup_route_id'),
            const RField(key: 'pickup_stop', label: 'Pickup stop'),
            const RField(key: 'pickup_address', label: 'Pickup address'),
            RField(
                key: 'dropBus.bus_no|drop_bus_id',
                label: 'Drop bus',
                kind: RKind.lookup(busSource),
                formKey: 'drop_bus_id'),
            RField(
                key: 'dropRoute.route_name|drop_route_id',
                label: 'Drop route',
                kind: RKind.lookup(operationalRouteSource),
                formKey: 'drop_route_id'),
            const RField(key: 'drop_stop', label: 'Drop stop'),
            const RField(key: 'drop_address', label: 'Drop address'),
            const RField(
                key: 'start_date',
                label: 'Start date',
                kind: RKind.date,
                required: true)
          ],
          createPath: '/employee-transport-assignments/assign',
          actions: [
            const RAction(
                title: 'Stop Facility',
                symbol: Icons.stop_circle_outlined,
                method: 'PATCH',
                path: '/employee-transport-assignments/{id}/stop',
                confirm: 'Stop transport facility for this employee?',
                destructive: true)
          ]),
      roles: {
        AppRoles.transport,
        AppRoles.accounts,
        AppRoles.superadmin,
        AppRoles.hr
      }),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/student-transport-assignments',
          title: 'Assign Bus to Students',
          symbol: Icons.how_to_reg_rounded,
          listPath: '/students',
          listKeys: ['students', 'data', 'rows'],
          titleKey: 'name',
          subtitleKeys: [
            'admission_number',
            'Class.class_name|class.class_name|class_name',
            'Transportation.RouteName|transportation.RouteName'
          ],
          filters: [
            RFilter(
                param: 'class_id', label: 'Class', kind: RKind.lookup(classes)),
            RFilter(
                param: 'section_id',
                label: 'Section',
                kind: RKind.lookup(sections))
          ],
          fields: readOnly([
            const RField(key: 'name', label: 'Student'),
            const RField(key: 'admission_number', label: 'Admission no.'),
            const RField(
                key: 'Transportation.RouteName|transportation.RouteName',
                label: 'Fee route'),
            const RField(
                key: 'Transportation.Villages|transportation.Villages',
                label: 'Villages')
          ]),
          actions: [
            RAction(
                title: 'Assign Bus',
                symbol: Icons.directions_bus_rounded,
                path: '/student-transport-assignments/assign',
                inputs: [
                  RField(
                      key: 'pickup_bus_id',
                      label: 'Pickup bus',
                      kind: RKind.lookup(busSource),
                      required: true),
                  RField(
                      key: 'pickup_route_id',
                      label: 'Pickup route (actual)',
                      kind: RKind.lookup(operationalRouteSource)),
                  const RField(key: 'pickup_stop', label: 'Pickup stop'),
                  const RField(key: 'pickup_address', label: 'Pickup address'),
                  const RField(
                      key: 'pickup_latitude',
                      label: 'Pickup pin latitude',
                      kind: RKind.number),
                  const RField(
                      key: 'pickup_longitude',
                      label: 'Pickup pin longitude',
                      kind: RKind.number),
                  RField(
                      key: 'drop_bus_id',
                      label: 'Drop bus',
                      kind: RKind.lookup(busSource)),
                  RField(
                      key: 'drop_route_id',
                      label: 'Drop route (actual)',
                      kind: RKind.lookup(operationalRouteSource)),
                  const RField(key: 'drop_stop', label: 'Drop stop'),
                  const RField(key: 'drop_address', label: 'Drop address'),
                  const RField(
                      key: 'drop_latitude',
                      label: 'Drop pin latitude',
                      kind: RKind.number),
                  const RField(
                      key: 'drop_longitude',
                      label: 'Drop pin longitude',
                      kind: RKind.number),
                  const RField(
                      key: 'start_date',
                      label: 'Start date',
                      kind: RKind.date,
                      required: true)
                ],
                idAs: 'student_id')
          ],
          toolActions: [
            RAction(
                title: 'Set actual routes for shown students',
                symbol: Icons.route_rounded,
                method: 'PATCH',
                path: '/student-transport-assignments/bulk/actual-routes',
                confirm:
                    'Updates every displayed student who has an active bus assignment.',
                inputs: [
                  RField(
                      key: 'pickup_route_id',
                      label: 'Actual pickup route',
                      kind: RKind.lookup(operationalRouteSource)),
                  RField(
                      key: 'drop_route_id',
                      label: 'Actual drop route',
                      kind: RKind.lookup(operationalRouteSource))
                ],
                bodyBuilder: 'displayedStudentIds')
          ]),
      roles: transportAdmins),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/live-bus-tracking',
          title: 'Live Bus Tracking',
          symbol: Icons.my_location_rounded,
          listPath: '/bus-trips/live',
          listKeys: ['buses', 'data'],
          idKey: 'bus.id',
          titleKey: 'bus.bus_no',
          subtitleKeys: [
            'driver.name',
            'location.recorded_at|location.updated_at',
            'trip.trip_type'
          ],
          statusKey: 'tracking_status',
          fields: readOnly([
            const RField(key: 'bus.bus_no', label: 'Bus'),
            const RField(key: 'bus.reg_no', label: 'Registration'),
            const RField(key: 'driver.name', label: 'Driver'),
            const RField(
                key: 'tracking_status', label: 'Tracking', kind: RKind.status),
            const RField(key: 'location.latitude', label: 'Latitude'),
            const RField(key: 'location.longitude', label: 'Longitude'),
            const RField(key: 'location.speed', label: 'Speed'),
            const RField(
                key: 'location.recorded_at|location.updated_at',
                label: 'Last update',
                kind: RKind.dateTime),
            const RField(
                key: 'assigned_students.pickup',
                label: 'Pickup students',
                kind: RKind.number),
            const RField(
                key: 'assigned_students.drop',
                label: 'Drop students',
                kind: RKind.number)
          ]),
          summaries: [const RSummary(label: 'Buses', key: null)]),
      roles: {AppRoles.transport, AppRoles.principal, AppRoles.superadmin}),
  ResourceEntry(
      spec: ResourceSpec(
          route: '/transport-dashboard',
          title: 'Transport Dashboard',
          symbol: Icons.airport_shuttle_rounded,
          listPath: '/buses',
          titleKey: 'bus_no',
          subtitleKeys: ['reg_no', 'driver.name|Driver.name'],
          trailingKey: 'capacity',
          statusKey: 'active',
          fields: readOnly([
            const RField(key: 'bus_no', label: 'Bus'),
            const RField(key: 'reg_no', label: 'Registration'),
            const RField(
                key: 'capacity', label: 'Capacity', kind: RKind.number),
            const RField(key: 'driver.name|Driver.name', label: 'Driver'),
            const RField(
                key: 'conductor.name|Conductor.name', label: 'Conductor'),
            const RField(key: 'active', label: 'Active', kind: RKind.flag)
          ]),
          summaries: [
            const RSummary(label: 'Buses', key: null),
            const RSummary(label: 'Seats', key: 'capacity')
          ],
          note: 'Live positions: Live Bus Tracking.'),
      roles: {AppRoles.principal, AppRoles.superadmin, AppRoles.accounts})
];
