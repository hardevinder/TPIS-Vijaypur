// Pages the Apple app builds as separate workspaces and Android runs on the
// record engine. Contracts: ses-backend libraryController, inventory*Controller,
// gatePassController and enquiryController.
import 'package:flutter/material.dart';

import '../../../auth/role_manager.dart';
import '../resource_spec.dart';

const _s = AppRoles.superadmin;
const _inventoryManage = {AppRoles.inventoryAdmin, AppRoles.storeIncharge, _s};
const _inventoryView = {
  ..._inventoryManage,
  AppRoles.labIncharge,
  AppRoles.principal,
  AppRoles.accounts
};
const _library = {AppRoles.librarian, _s};

final _activeInactive = plainChoices(['active', 'inactive']);
const _items =
    RSource(path: '/api/inventory/items', label: 'name', detail: 'code');
const _locations =
    RSource(path: '/api/inventory/locations', label: 'name', detail: 'type');
const _categories = RSource(path: '/api/inventory/categories', label: 'name');
const _issueUsers = RSource(
    path: '/api/inventory/eligible-issue-users',
    label: 'name',
    detail: 'username',
    keys: ['users', 'data']);
const _departments =
    RSource(path: '/departments', label: 'name', keys: ['departments', 'data']);
const _studentSearch = RSource(
    path: '/students/search',
    query: {'limit': '20'},
    label: 'name',
    detail: 'admission_number');
const _employees = RSource(
    path: '/employees',
    query: {'limit': '5000'},
    label: 'name',
    detail: 'designation');

const _bookFields = [
  RField(key: 'title', label: 'Title', required: true),
  RField(key: 'accession_no', label: 'Accession no.'),
  RField(key: 'author', label: 'Author'),
  RField(key: 'category', label: 'Category'),
  RField(key: 'isbn', label: 'ISBN'),
  RField(key: 'publisher', label: 'Publisher'),
  RField(key: 'shelf_no', label: 'Shelf'),
  RField(key: 'rack_no', label: 'Rack'),
  RField(key: 'location', label: 'Location', inDetail: false),
  RField(key: 'price', label: 'Price', kind: RKind.money),
  RField(
      key: 'copy_count',
      label: 'Copies',
      kind: RKind.number,
      inDetail: false,
      editable: false),
  RField(
      key: 'total_copies',
      label: 'Total copies',
      kind: RKind.number,
      inForm: false),
  RField(
      key: 'available_copies',
      label: 'Available',
      kind: RKind.number,
      inForm: false),
];

RAction _issueTo(String type, String label, RKind who) => RAction(
      title: 'Issue to $label',
      symbol: Icons.outbox_rounded,
      path: '/api/library/issues',
      fixedBody: {'borrower_type': type},
      inputs: [
        const RField(key: 'barcode', label: 'Copy barcode', required: true),
        RField(
            key: 'borrower_identifier',
            label: label == 'student' ? 'Student' : 'Employee',
            kind: who,
            required: true),
        const RField(
            key: 'issue_days', label: 'Days to keep', kind: RKind.number),
        const RField(
            key: 'fine_per_day', label: 'Fine per day', kind: RKind.money),
        const RField(key: 'remarks', label: 'Remarks', kind: RKind.multiline),
      ],
    );

final _issueActions = [
  _issueTo(
      'student',
      'student',
      RKind.search(
          const RSource(
              path: '/api/library/search/borrowers',
              query: {'type': 'student'},
              value: 'identifier',
              label: 'name',
              detail: 'detail'),
          param: 'q')),
  _issueTo(
      'employee',
      'employee',
      RKind.search(
          const RSource(
              path: '/api/library/search/borrowers',
              query: {'type': 'employee'},
              value: 'identifier',
              label: 'name',
              detail: 'detail'),
          param: 'q')),
];

const _returnActions = [
  RAction(
      title: 'Return Book',
      symbol: Icons.assignment_returned_rounded,
      method: 'PATCH',
      path: '/api/library/issues/{id}/return',
      visibleKey: 'status',
      visibleValues: [
        'issued'
      ],
      inputs: [
        RField(key: 'return_date', label: 'Return date', kind: RKind.date),
        RField(key: 'fine_paid', label: 'Fine paid', kind: RKind.money),
        RField(key: 'remarks', label: 'Remarks', kind: RKind.multiline),
      ]),
  RAction(
      title: 'Mark Lost',
      symbol: Icons.report_gmailerrorred_rounded,
      method: 'PATCH',
      path: '/api/library/issues/{id}/lost',
      confirm: 'The copy will be recorded as lost against this borrower.',
      destructive: true,
      visibleKey: 'status',
      visibleValues: ['issued']),
];

const _issueFields = [
  RField(key: 'book.title', label: 'Book', inForm: false),
  RField(key: 'copy.barcode', label: 'Barcode', inForm: false),
  RField(key: 'borrower_name', label: 'Borrower', inForm: false),
  RField(key: 'borrower_identifier', label: 'Identifier', inForm: false),
  RField(key: 'borrower_type', label: 'Borrower type', inForm: false),
  RField(key: 'issue_date', label: 'Issued', kind: RKind.date, inForm: false),
  RField(key: 'due_date', label: 'Due', kind: RKind.date, inForm: false),
  RField(
      key: 'return_date', label: 'Returned', kind: RKind.date, inForm: false),
  RField(
      key: 'calculated_fine|fine_amount',
      label: 'Fine',
      kind: RKind.money,
      inForm: false),
  RField(
      key: 'fine_paid', label: 'Fine paid', kind: RKind.money, inForm: false),
];

ResourceEntry _issues(String route, String title,
        {Map<String, String> query = const {}, List<RAction>? tools}) =>
    ResourceEntry(
        roles: _library,
        spec: ResourceSpec(
            route: route,
            title: title,
            symbol: Icons.swap_horiz_rounded,
            listPath: '/api/library/issues',
            listQuery: query,
            titleKey: 'book.title',
            subtitleKeys: const [
              'borrower_name',
              'borrower_identifier',
              'due_date'
            ],
            statusKey: 'status',
            trailingKey: 'calculated_fine|fine_amount',
            trailingKind: RKind.money,
            searchKeys: const [
              'book.title',
              'borrower_name',
              'borrower_identifier',
              'copy.barcode'
            ],
            filters: [
              if (query.isEmpty)
                RFilter(
                    param: 'status',
                    label: 'Status',
                    kind: RKind.select(
                        plainChoices(['issued', 'returned', 'lost']))),
              RFilter(
                  param: 'borrower_type',
                  label: 'Borrower',
                  kind: RKind.select(plainChoices(['student', 'employee']))),
            ],
            fields: _issueFields,
            actions: _returnActions,
            toolActions: tools ?? const [],
            summaries: const [
              RSummary(
                  label: 'Fines',
                  key: 'calculated_fine|fine_amount',
                  kind: RKind.money)
            ]));

ResourceEntry _stockMove(
        {required String route,
        required String title,
        required IconData symbol,
        required String type,
        required RAction move}) =>
    ResourceEntry(
        roles: _inventoryManage,
        spec: ResourceSpec(
            route: route,
            title: title,
            symbol: symbol,
            listPath: '/api/inventory/transactions',
            listQuery: {'transaction_type': type},
            titleKey: 'item.name|Item.name|item_name',
            subtitleKeys: const ['transaction_date', 'reference_no', 'remarks'],
            trailingKey: 'quantity',
            trailingKind: RKind.number,
            statusKey: 'status',
            fields: _transactionFields,
            actions: const [_cancelTransaction],
            toolActions: [move],
            note: 'Use the menu to record a new entry.'));

const _cancelTransaction = RAction(
    title: 'Cancel Entry',
    symbol: Icons.cancel_outlined,
    method: 'PATCH',
    path: '/api/inventory/transactions/{id}/cancel',
    confirm: 'The stock movement is reversed and kept for audit.',
    destructive: true,
    roles: _inventoryManage,
    visibleKey: 'status',
    visibleValues: ['posted']);

const _transactionFields = [
  RField(key: 'item.name|Item.name|item_name', label: 'Item'),
  RField(key: 'transaction_type', label: 'Type'),
  RField(key: 'quantity', label: 'Quantity', kind: RKind.number),
  RField(key: 'unit_price', label: 'Unit price', kind: RKind.money),
  RField(key: 'total_price', label: 'Total', kind: RKind.money),
  RField(key: 'fromLocation.name|from_location.name', label: 'From'),
  RField(key: 'toLocation.name|to_location.name', label: 'To'),
  RField(key: 'issuedToUser.name|issued_to_user.name', label: 'Issued to'),
  RField(key: 'vendor_name', label: 'Vendor'),
  RField(key: 'bill_no', label: 'Bill no.'),
  RField(key: 'reference_no', label: 'Reference'),
  RField(key: 'transaction_date', label: 'Date', kind: RKind.date),
  RField(key: 'issue_due_date', label: 'Return due', kind: RKind.date),
  RField(key: 'purpose', label: 'Purpose'),
  RField(key: 'remarks', label: 'Remarks'),
];

final _item = RField(
    key: 'item_id', label: 'Item', kind: RKind.lookup(_items), required: true);
RField _place(String key, String label) => RField(
    key: key, label: label, kind: RKind.lookup(_locations), required: true);
const _qty = RField(
    key: 'quantity', label: 'Quantity', kind: RKind.number, required: true);
const _tail = [
  RField(key: 'unit_price', label: 'Unit price', kind: RKind.money),
  RField(key: 'reference_no', label: 'Reference no.'),
  RField(key: 'transaction_date', label: 'Date', kind: RKind.date),
  RField(key: 'remarks', label: 'Remarks', kind: RKind.multiline),
];

final List<ResourceEntry> androidPages = [
  // Library
  ResourceEntry(
      roles: _library,
      spec: ResourceSpec(
          route: '/library/books',
          title: 'Books Catalog',
          symbol: Icons.local_library_rounded,
          listPath: '/api/library/books',
          titleKey: 'title',
          subtitleKeys: const ['author', 'accession_no', 'category'],
          trailingKey: 'available_copies',
          trailingKind: RKind.number,
          searchKeys: const ['title', 'author', 'accession_no', 'isbn'],
          filters: const [RFilter(param: 'q', label: 'Search all books')],
          fields: _bookFields,
          createPath: '/api/library/books',
          updatePath: '/api/library/books/{id}',
          deletePath: '/api/library/books/{id}',
          actions: [
            RAction(
                title: 'Add Copy',
                symbol: Icons.library_add_rounded,
                path: '/api/library/copies',
                idAs: 'book_id',
                inputs: [
                  const RField(key: 'barcode', label: 'Barcode'),
                  const RField(key: 'location', label: 'Location'),
                  RField(
                      key: 'condition',
                      label: 'Condition',
                      kind: RKind.select(plainChoices(
                          ['new', 'good', 'fair', 'damaged', 'lost']))),
                  const RField(key: 'price', label: 'Price', kind: RKind.money),
                ]),
          ],
          toolActions: _issueActions,
          summaries: const [
            RSummary(label: 'Copies', key: 'total_copies'),
            RSummary(label: 'Available', key: 'available_copies')
          ])),
  _issues('/library/issue-return', 'Issue / Return', tools: _issueActions),
  _issues('/library/fines', 'Overdue & Fines', query: {'overdue': 'true'}),
  ResourceEntry(
      roles: _library,
      spec: ResourceSpec(
          route: '/library/reports',
          title: 'Library Copies',
          symbol: Icons.assessment_rounded,
          listPath: '/api/library/copies',
          titleKey: 'book.title|barcode',
          subtitleKeys: const ['barcode', 'copy_no', 'location'],
          statusKey: 'availability_status',
          searchKeys: const ['book.title', 'barcode'],
          filters: [
            RFilter(
                param: 'status',
                label: 'Availability',
                kind: RKind.select(plainChoices([
                  'available',
                  'issued',
                  'reserved',
                  'lost',
                  'damaged',
                  'inactive'
                ])))
          ],
          fields: const [
            RField(key: 'book.title', label: 'Book', inForm: false),
            RField(key: 'barcode', label: 'Barcode'),
            RField(key: 'copy_no', label: 'Copy no.'),
            RField(key: 'location', label: 'Location'),
            RField(key: 'condition', label: 'Condition', inForm: false),
            RField(key: 'price', label: 'Price', kind: RKind.money),
            RField(key: 'remarks', label: 'Remarks', kind: RKind.multiline),
          ],
          updatePath: '/api/library/copies/{id}')),

  // Inventory
  ResourceEntry(
      roles: _inventoryView,
      spec: ResourceSpec(
          route: '/inventory/categories',
          title: 'Inventory Categories',
          symbol: Icons.sell_rounded,
          listPath: '/api/inventory/categories',
          titleKey: 'name',
          subtitleKeys: const ['code', 'description'],
          statusKey: 'status',
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(key: 'code', label: 'Code'),
            const RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(
                key: 'status',
                label: 'Status',
                kind: RKind.select(_activeInactive)),
          ],
          createPath: '/api/inventory/categories',
          updatePath: '/api/inventory/categories/{id}',
          deletePath: '/api/inventory/categories/{id}',
          writeRoles: _inventoryManage)),
  ResourceEntry(
      roles: _inventoryView,
      spec: ResourceSpec(
          route: '/inventory/items',
          title: 'Inventory Items',
          symbol: Icons.inventory_2_rounded,
          listPath: '/api/inventory/items',
          titleKey: 'name',
          subtitleKeys: const ['code', 'category.name|Category.name', 'unit'],
          statusKey: 'status',
          filters: [
            RFilter(
                param: 'category_id',
                label: 'Category',
                kind: RKind.lookup(_categories)),
            RFilter(
                param: 'status',
                label: 'Status',
                kind: RKind.select(_activeInactive)),
          ],
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(key: 'code', label: 'Code'),
            RField(
                key: 'category.name|Category.name|category_id',
                label: 'Category',
                kind: RKind.lookup(_categories),
                formKey: 'category_id',
                required: true),
            RField(
                key: 'department.name|Department.name|department_id',
                label: 'Department',
                kind: RKind.lookup(_departments),
                formKey: 'department_id'),
            const RField(key: 'unit', label: 'Unit'),
            const RField(
                key: 'min_stock', label: 'Minimum stock', kind: RKind.number),
            const RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(
                key: 'status',
                label: 'Status',
                kind: RKind.select(_activeInactive)),
          ],
          createPath: '/api/inventory/items',
          updatePath: '/api/inventory/items/{id}',
          deletePath: '/api/inventory/items/{id}',
          writeRoles: _inventoryManage)),
  ResourceEntry(
      roles: _inventoryView,
      spec: ResourceSpec(
          route: '/inventory/locations',
          title: 'Inventory Locations',
          symbol: Icons.place_rounded,
          listPath: '/api/inventory/locations',
          titleKey: 'name',
          subtitleKeys: const ['code', 'type'],
          statusKey: 'status',
          fields: [
            const RField(key: 'name', label: 'Name', required: true),
            const RField(key: 'code', label: 'Code'),
            RField(
                key: 'type',
                label: 'Type',
                required: true,
                kind: RKind.select(plainChoices([
                  'store',
                  'lab',
                  'library',
                  'department',
                  'office',
                  'classroom',
                  'other'
                ]))),
            const RField(
                key: 'description',
                label: 'Description',
                kind: RKind.multiline),
            RField(
                key: 'status',
                label: 'Status',
                kind: RKind.select(_activeInactive)),
          ],
          createPath: '/api/inventory/locations',
          updatePath: '/api/inventory/locations/{id}',
          deletePath: '/api/inventory/locations/{id}',
          writeRoles: _inventoryManage)),
  ResourceEntry(
      roles: _inventoryView,
      spec: ResourceSpec(
          route: '/inventory/transactions',
          title: 'Inventory Transactions',
          symbol: Icons.list_alt_rounded,
          listPath: '/api/inventory/transactions',
          titleKey: 'item.name|Item.name|item_name',
          subtitleKeys: const [
            'transaction_type',
            'transaction_date',
            'reference_no'
          ],
          trailingKey: 'quantity',
          trailingKind: RKind.number,
          statusKey: 'status',
          filters: [
            RFilter(
                param: 'transaction_type',
                label: 'Type',
                kind: RKind.select(plainChoices([
                  'opening',
                  'receive',
                  'issue',
                  'transfer',
                  'adjustment'
                ]))),
            RFilter(
                param: 'location_id',
                label: 'Location',
                kind: RKind.lookup(_locations)),
            const RFilter(param: 'from_date', label: 'From', kind: RKind.date),
            const RFilter(param: 'to_date', label: 'To', kind: RKind.date),
          ],
          fields: _transactionFields,
          actions: const [_cancelTransaction],
          writeRoles: _inventoryManage)),
  for (final (route, title) in const [
    ('/inventory/stock-report', 'Stock Report'),
    ('/inventory', 'Inventory Overview')
  ])
    ResourceEntry(
        roles: _inventoryView,
        spec: ResourceSpec(
            route: route,
            title: title,
            symbol: Icons.assessment_rounded,
            listPath: '/api/inventory/stock-report',
            titleKey: 'name',
            subtitleKeys: const ['category_name', 'code', 'unit'],
            trailingKey: 'current_stock',
            trailingKind: RKind.number,
            filters: [
              RFilter(
                  param: 'location_id',
                  label: 'Location',
                  kind: RKind.lookup(_locations)),
              RFilter(
                  param: 'category_id',
                  label: 'Category',
                  kind: RKind.lookup(_categories)),
              const RFilter(
                  param: 'low_stock_only',
                  label: 'Low stock only',
                  kind: RKind.flag),
            ],
            fields: const [
              RField(key: 'category_name', label: 'Category'),
              RField(key: 'code', label: 'Code'),
              RField(key: 'unit', label: 'Unit'),
              RField(
                  key: 'min_stock', label: 'Minimum stock', kind: RKind.number),
              RField(
                  key: 'purchased_quantity',
                  label: 'Received',
                  kind: RKind.number),
              RField(
                  key: 'issued_quantity', label: 'Issued', kind: RKind.number),
              RField(
                  key: 'current_stock', label: 'In stock', kind: RKind.number),
              RField(key: 'is_low_stock', label: 'Low stock', kind: RKind.flag),
            ])),
  _stockMove(
      route: '/inventory/opening-stock',
      title: 'Opening Stock',
      symbol: Icons.archive_rounded,
      type: 'opening',
      move: RAction(
          title: 'Add Opening Stock',
          path: '/api/inventory/transactions/opening',
          inputs: [
            _item,
            _place('to_location_id', 'Location'),
            _qty,
            ..._tail
          ])),
  _stockMove(
      route: '/inventory/receive-stock',
      title: 'Receive Stock',
      symbol: Icons.move_to_inbox_rounded,
      type: 'receive',
      move: RAction(
          title: 'Receive Stock',
          path: '/api/inventory/transactions/receive',
          inputs: [
            _item,
            _place('to_location_id', 'Receive into'),
            _qty,
            const RField(key: 'vendor_name', label: 'Vendor'),
            const RField(key: 'bill_no', label: 'Bill no.'),
            ..._tail
          ])),
  _stockMove(
      route: '/inventory/issue-stock',
      title: 'Issue Stock',
      symbol: Icons.outbox_rounded,
      type: 'issue',
      move: RAction(
          title: 'Issue Stock',
          path: '/api/inventory/transactions/issue',
          inputs: [
            _item,
            _place('from_location_id', 'Issue from'),
            RField(
                key: 'issued_to_user_id',
                label: 'Issue to',
                kind: RKind.lookup(_issueUsers)),
            RField(
                key: 'issued_to_department_id',
                label: 'Department',
                kind: RKind.lookup(_departments)),
            _qty,
            const RField(
                key: 'issue_due_date', label: 'Return due', kind: RKind.date),
            const RField(key: 'purpose', label: 'Purpose'),
            ..._tail
          ])),
  _stockMove(
      route: '/inventory/transfer-stock',
      title: 'Transfer Stock',
      symbol: Icons.swap_horiz_rounded,
      type: 'transfer',
      move: RAction(
          title: 'Transfer Stock',
          path: '/api/inventory/transactions/transfer',
          inputs: [
            _item,
            _place('from_location_id', 'From'),
            _place('to_location_id', 'To'),
            _qty,
            ..._tail
          ])),
  _stockMove(
      route: '/inventory/adjust-stock',
      title: 'Adjust Stock',
      symbol: Icons.exposure_rounded,
      type: 'adjustment',
      move: RAction(
          title: 'Adjust Stock',
          path: '/api/inventory/transactions/adjust',
          inputs: [
            _item,
            _place('location_id', 'Location'),
            RField(
                key: 'adjustment_mode',
                label: 'Adjustment',
                required: true,
                kind: RKind.select(plainChoices(['add', 'subtract']))),
            _qty,
            ..._tail
          ])),

  // Front office and admissions
  ResourceEntry(
      roles: const {AppRoles.frontoffice, _s},
      spec: ResourceSpec(
          route: '/gate-pass',
          title: 'Gate Pass',
          symbol: Icons.meeting_room_rounded,
          listPath: '/gate-pass',
          listQuery: const {'limit': '200'},
          titleKey:
              'visitor_name|student.name|Student.name|employee.name|Employee.name|pass_no',
          subtitleKeys: const ['pass_no', 'type', 'reason'],
          statusKey: 'status',
          searchKeys: const [
            'pass_no',
            'visitor_name',
            'student.name',
            'Student.name',
            'employee.name',
            'Employee.name'
          ],
          filters: [
            RFilter(
                param: 'status',
                label: 'Status',
                kind: RKind.select([
                  RChoice('ISSUED', 'Issued'),
                  RChoice('OUT', 'Out'),
                  RChoice('IN', 'Returned'),
                  RChoice('CANCELLED', 'Cancelled')
                ])),
            const RFilter(param: 'from', label: 'From', kind: RKind.date),
            const RFilter(param: 'to', label: 'To', kind: RKind.date),
          ],
          fields: const [
            RField(key: 'pass_no', label: 'Pass no.', inForm: false),
            RField(key: 'type', label: 'For', inForm: false),
            RField(key: 'visitor_name', label: 'Visitor name'),
            RField(
                key: 'visitor_phone',
                label: 'Visitor phone',
                kind: RKind.phone),
            RField(key: 'reason', label: 'Reason', kind: RKind.multiline),
            RField(key: 'destination', label: 'Destination'),
            RField(
                key: 'issued_at',
                label: 'Issued',
                kind: RKind.dateTime,
                inForm: false),
            RField(
                key: 'out_at',
                label: 'Went out',
                kind: RKind.dateTime,
                inForm: false),
            RField(
                key: 'in_at',
                label: 'Came in',
                kind: RKind.dateTime,
                inForm: false),
            RField(key: 'cancel_reason', label: 'Cancel reason', inForm: false),
          ],
          updatePath: '/gate-pass/{id}',
          actions: const [
            RAction(
                title: 'Mark Out',
                symbol: Icons.logout_rounded,
                path: '/gate-pass/{id}/out',
                visibleKey: 'status',
                visibleValues: ['ISSUED']),
            RAction(
                title: 'Mark In',
                symbol: Icons.login_rounded,
                path: '/gate-pass/{id}/in',
                visibleKey: 'status',
                visibleValues: ['OUT']),
            RAction(
                title: 'Pass PDF',
                symbol: Icons.picture_as_pdf_rounded,
                method: 'GET',
                path: '/gate-pass/{id}/pdf',
                opensFile: true),
            RAction(
                title: 'Cancel Pass',
                symbol: Icons.cancel_outlined,
                path: '/gate-pass/{id}/cancel',
                destructive: true,
                visibleKey: 'status',
                visibleValues: [
                  'ISSUED'
                ],
                inputs: [
                  RField(key: 'cancel_reason', label: 'Reason', required: true)
                ]),
          ],
          toolActions: [
            RAction(
                title: 'New student pass',
                path: '/gate-pass',
                fixedBody: const {
                  'type': 'STUDENT'
                },
                inputs: [
                  RField(
                      key: 'student_id',
                      label: 'Student',
                      kind: RKind.search(_studentSearch, param: 'q'),
                      required: true),
                  ..._passTail
                ]),
            RAction(
                title: 'New employee pass',
                path: '/gate-pass',
                fixedBody: const {
                  'type': 'EMPLOYEE'
                },
                inputs: [
                  RField(
                      key: 'employee_id',
                      label: 'Employee',
                      kind: RKind.lookup(_employees),
                      required: true),
                  ..._passTail
                ]),
            const RAction(
                title: 'New visitor pass',
                path: '/gate-pass',
                fixedBody: {
                  'type': 'VISITOR'
                },
                inputs: [
                  RField(
                      key: 'visitor_name',
                      label: 'Visitor name',
                      required: true),
                  RField(
                      key: 'visitor_phone',
                      label: 'Visitor phone',
                      kind: RKind.phone),
                  ..._passTail
                ]),
          ],
          note: 'Use the menu to issue a pass.')),
  ResourceEntry(
      roles: const {AppRoles.admission, _s},
      spec: ResourceSpec(
          route: '/enquiries',
          title: 'Enquiries',
          symbol: Icons.contact_phone_rounded,
          listPath: '/enquiries',
          titleKey: 'student_name',
          subtitleKeys: const [
            'class_interested',
            'father_name',
            'phone',
            'next_follow_up_at'
          ],
          statusKey: 'status',
          searchKeys: const ['student_name', 'father_name', 'phone', 'email'],
          fields: [
            const RField(
                key: 'student_name', label: 'Student name', required: true),
            const RField(key: 'father_name', label: "Father's name"),
            const RField(key: 'mother_name', label: "Mother's name"),
            const RField(
                key: 'phone',
                label: 'Phone',
                kind: RKind.phone,
                required: true),
            const RField(key: 'email', label: 'Email', kind: RKind.email),
            const RField(
                key: 'class_interested', label: 'Class', required: true),
            const RField(key: 'dob', label: 'Date of birth', kind: RKind.date),
            RField(
                key: 'gender',
                label: 'Gender',
                kind: RKind.select(sameChoices(['Male', 'Female', 'Other']))),
            const RField(key: 'previous_school', label: 'Previous school'),
            const RField(
                key: 'address', label: 'Address', kind: RKind.multiline),
            const RField(
                key: 'remarks', label: 'Remarks', kind: RKind.multiline),
            RField(
                key: 'lead_source',
                label: 'Source',
                editable: false,
                kind: RKind.select(sameChoices([
                  'Phone Call',
                  'Walk-in',
                  'Website',
                  'Reference',
                  'Social Media',
                  'Other'
                ]))),
            const RField(
                key: 'next_follow_up_at',
                label: 'Next follow-up',
                kind: RKind.date),
            const RField(
                key: 'follow_up_count',
                label: 'Follow-ups',
                kind: RKind.number,
                inForm: false),
            const RField(
                key: 'cancel_reason', label: 'Cancel reason', inForm: false),
          ],
          createPath: '/enquiries/manual',
          updatePath: '/enquiries/{id}',
          deletePath: '/enquiries/{id}',
          exportPath: '/enquiries/export',
          exportFormat: 'xlsx',
          importPath: '/enquiries/import',
          actions: [
            RAction(
                title: 'Add Follow-up',
                symbol: Icons.add_call,
                path: '/enquiries/{id}/followups',
                inputs: [
                  const RField(
                      key: 'notes',
                      label: 'Notes',
                      kind: RKind.multiline,
                      required: true),
                  const RField(
                      key: 'next_follow_up_at',
                      label: 'Next follow-up',
                      kind: RKind.date),
                  RField(
                      key: 'status_after',
                      label: 'Status',
                      kind: RKind.select([
                        RChoice('OPEN', 'Open'),
                        RChoice('ADMITTED', 'Admitted'),
                        RChoice('CLOSED', 'Closed')
                      ])),
                ]),
            const RAction(
                title: 'Cancel Enquiry',
                symbol: Icons.cancel_outlined,
                path: '/enquiries/{id}/cancel',
                destructive: true,
                visibleKey: 'status',
                visibleValues: [
                  '!cancelled'
                ],
                inputs: [
                  RField(key: 'reason', label: 'Reason', required: true)
                ]),
            const RAction(
                title: 'Restore',
                symbol: Icons.undo_rounded,
                path: '/enquiries/{id}/restore',
                confirm: 'Reopen this cancelled enquiry?',
                visibleKey: 'status',
                visibleValues: ['cancelled']),
          ])),
];

const _passTail = [
  RField(key: 'reason', label: 'Reason', kind: RKind.multiline, required: true),
  RField(key: 'destination', label: 'Destination'),
];
