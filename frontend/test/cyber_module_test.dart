import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/cyber/screens/cyber_dashboard_screen.dart';
import 'package:frontend/screens/cyber_services_screen.dart';
import 'package:frontend/screens/dashboard_screen.dart';
import 'package:frontend/screens/expenses_screen.dart';
import 'package:frontend/screens/reports_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Cyber dashboard uses scoped metrics and shows Cyber displays', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'cyber-business',
    });
    final paths = <String>[];
    final displays = [
      'cyberDailyIncome',
      'cyberWeeklyTithe',
      'cyberDailyExpenses',
      'cyberDailyProfit',
      'cyberDailyTransactions',
      'cyberWeeklyGraph',
    ];

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(CyberDashboardScreen), findsOneWidget);
        expect(find.text("Today's Total Income"), findsOneWidget);
        expect(find.text('Weekly Tithe (10%)'), findsOneWidget);
        expect(find.text("Today's Expenses"), findsOneWidget);
        expect(find.text("Today's Net Profit"), findsOneWidget);
        expect(find.text("Today's Transactions"), findsOneWidget);
        expect(find.text('Weekly Net Profit'), findsOneWidget);
        expect(find.text('KSh 125'), findsOneWidget);
        expect(find.text('KSh 20'), findsOneWidget);
        expect(find.text('KSh 16'), findsOneWidget);
        expect(find.text('KSh -16'), findsNothing);
        expect(
          paths.where((path) => path.endsWith('/cyber/dashboard')),
          hasLength(2),
        );
        expect(
          paths.every(
            (path) =>
                path.endsWith('/settings') ||
                path.endsWith('/cyber/dashboard/displays') ||
                path.endsWith('/cyber/dashboard'),
          ),
          isTrue,
        );
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
        final drawer = find.byType(Drawer);
        expect(
          find.descendant(of: drawer, matching: find.text('Cyber Services')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: drawer,
            matching: find.text('Cyber Services & Sales'),
          ),
          findsNothing,
        );
      },
      () => MockClient((request) async {
        paths.add(request.url.path);
        final response = request.url.path.endsWith('/settings')
            ? {
                'data': {
                  'business': {
                    'name': 'Cyber Centre',
                    'businessType': 'cybercafe',
                  },
                },
              }
            : request.url.path.endsWith('/cyber/dashboard/displays')
            ? {
                'data': {'displays': displays},
              }
            : {
                'data': {
                  'summary': {
                    'income':
                        DateTime.parse(request.url.queryParameters['endDate']!)
                                .difference(
                                  DateTime.parse(
                                    request.url.queryParameters['startDate']!,
                                  ),
                                )
                                .inDays >
                            1
                        ? 200
                        : 125,
                    'expenses': 25,
                    'netProfit': 80,
                    'transactionCount': 5,
                  },
                  'daily': List.generate(
                    request.url.queryParameters['startDate'] ==
                            request.url.queryParameters['endDate']
                        ? 1
                        : 7,
                    (index) => {'profit': index == 0 ? -10 : index + 10},
                  ),
                },
              };
        return http.Response(jsonEncode(response), 200);
      }),
    );
  });

  testWidgets('Cyber reports use only Cyber report data for each period', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'cyber-business',
    });
    final requests = <Uri>[];
    final metrics = {
      'summary': {
        'income': 30,
        'expenses': 20,
        'netProfit': 8,
        'transactionCount': 2,
      },
      'collections': {
        'transactions': {
          'count': 1,
          'collected': 10,
          'serviceRevenue': 8,
          'externalFees': 2,
        },
        'serviceEntries': {'count': 1, 'revenue': 20},
      },
      'expenseBreakdown': {
        'total': 20,
        'byCategory': [
          {'name': 'internet', 'count': 1, 'amount': 20},
        ],
      },
      'paymentMethods': [
        {'name': 'cash', 'count': 1, 'amount': 10},
      ],
      'paymentStatuses': [
        {'name': 'paid', 'count': 2, 'amount': 30},
      ],
      'topServices': [
        {'name': 'Printing', 'count': 1, 'amount': 20},
      ],
      'daily': [
        {
          'date': '2025-03-01T00:00:00.000Z',
          'income': 30,
          'expenses': 20,
          'profit': 8,
          'transactionCount': 2,
        },
      ],
    };

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ReportsScreen(isCyber: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cyber Performance'), findsOneWidget);
        expect(find.text('Top Cyber Services'), findsOneWidget);
        expect(find.text('Product sales'), findsNothing);
        expect(find.text('Top Product Sales by Profit'), findsNothing);
        expect(find.text('Sales by Payment Method'), findsNothing);
        expect(find.text('Repair Jobs and Collections'), findsNothing);
        expect(find.text('Current Inventory Snapshot'), findsNothing);
        expect(requests, hasLength(1));

        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();

        expect(requests, hasLength(3));
        expect(
          requests.every((uri) => uri.path.endsWith('/cyber/reports')),
          isTrue,
        );
        for (var index = 0; index < requests.length; index++) {
          final range =
              DateTime.parse(requests[index].queryParameters['endDate']!)
                  .difference(
                    DateTime.parse(
                      requests[index].queryParameters['startDate']!,
                    ),
                  )
                  .inDays;
          if (index == 0) expect(range, 1);
          if (index == 1) expect(range, 7);
          if (index == 2) expect(range, inInclusiveRange(28, 31));
        }
      },
      () => MockClient((request) async {
        requests.add(request.url);
        return http.Response(jsonEncode({'data': metrics}), 200);
      }),
    );
  });

  testWidgets('Cyber expenses list and create expenses in the shared system', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'cyber-business',
    });
    final expenses = <Map<String, dynamic>>[
      {
        '_id': 'expense-1',
        'title': 'Internet',
        'category': 'internet',
        'amount': 30,
        'expenseDate': '2025-03-01T10:00:00.000Z',
      },
    ];
    Map<String, dynamic>? submittedExpense;

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ExpensesScreen(isCyber: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('CYBER EXPENSES'), findsOneWidget);
        expect(find.text('Internet'), findsWidgets);
        expect(find.text('Search expenses'), findsOneWidget);

        await tester.ensureVisible(find.text('Add Expense').first);
        await tester.tap(find.text('Add Expense').first);
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        await tester.enterText(
          find
              .descendant(of: dialog, matching: find.byType(TextFormField))
              .at(0),
          'Paper',
        );
        await tester.enterText(
          find
              .descendant(of: dialog, matching: find.byType(TextFormField))
              .at(1),
          '18.5',
        );
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save Expense'));
        await tester.pumpAndSettle();

        expect(submittedExpense?['title'], 'Paper');
        expect(submittedExpense?['amount'], 18.5);
        expect(submittedExpense?['category'], 'other');
        expect(find.text('Paper'), findsOneWidget);
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/expenses') &&
            request.method == 'POST') {
          submittedExpense = Map<String, dynamic>.from(
            jsonDecode(request.body) as Map,
          );
          expenses.add({'_id': 'expense-2', ...submittedExpense!});
          return http.Response(
            jsonEncode({'success': true, 'expense': expenses.last}),
            201,
          );
        }
        if (request.url.path.endsWith('/expenses')) {
          return http.Response(jsonEncode({'expenses': expenses}), 200);
        }
        throw StateError('Unexpected Cyber expense request: ${request.url}');
      }),
    );
  });

  testWidgets('Adding an existing service records a transaction', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'cyber-business',
    });
    final transactions = <Map<String, dynamic>>[];
    final requestPaths = <String>[];
    Map<String, dynamic>? submittedTransaction;
    final service = {
      '_id': '507f1f77bcf86cd799439011',
      'name': 'Photocopy',
      'category': 'photocopy',
      'serviceFee': 4,
    };

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: CyberServicesScreen()));
        await tester.pumpAndSettle();
        expect(find.text('CYBER SERVICES'), findsOneWidget);
        expect(find.text('Service History'), findsOneWidget);
        expect(find.text('Available Services'), findsNothing);
        expect(find.text('Make a Sale'), findsNothing);
        expect(find.text('Product Sales'), findsNothing);
        expect(find.text('Record Service'), findsNothing);
        expect(find.text('Record Transaction'), findsNothing);
        await tester.tap(find.text('Add a Service'));
        await tester.pumpAndSettle();

        final dialog = find.byType(AlertDialog);
        await tester.enterText(
          find.descendant(of: dialog, matching: find.byType(TextField)).at(0),
          'Photocopy',
        );
        await tester.pump();
        await tester.enterText(
          find.descendant(of: dialog, matching: find.byType(TextField)).at(2),
          '2',
        );
        await tester.pump();
        expect(find.text('KSh 8.00'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save Service'));
        await tester.pumpAndSettle();

        expect(submittedTransaction?['serviceId'], service['_id']);
        expect(submittedTransaction?['quantity'], 2);
        expect(submittedTransaction?['externalFee'], 0);
        expect(submittedTransaction?.containsKey('totalAmount'), isFalse);
        expect(find.text('Photocopy'), findsOneWidget);
        expect(find.text('KSh 8'), findsOneWidget);
        expect(find.textContaining('×'), findsNothing);
        final today = DateTime.now();
        expect(
          find.text('${today.day}/${today.month}/${today.year}'),
          findsNothing,
        );
      },
      () => MockClient((request) async {
        final path = request.url.path;
        requestPaths.add(path);
        if (path.endsWith('/services') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'data': [service],
            }),
            200,
          );
        }
        if (path.endsWith('/transactions') && request.method == 'POST') {
          submittedTransaction = Map<String, dynamic>.from(
            jsonDecode(request.body) as Map,
          );
          transactions.add({
            'service': service,
            'serviceFee': 4,
            'quantity': 2,
            'externalFee': 0,
            'totalAmount': 8,
            'paymentStatus': 'paid',
            'createdAt': DateTime.now().toIso8601String(),
          });
          return http.Response(jsonEncode({'success': true}), 201);
        }
        if (path.endsWith('/transactions')) {
          return http.Response(jsonEncode({'data': transactions}), 200);
        }
        if (path.endsWith('/service-entries')) {
          return http.Response(jsonEncode({'entries': []}), 200);
        }
        throw StateError('Unexpected Cyber service request: ${request.url}');
      }),
    );
    expect(
      requestPaths.any((path) => path.endsWith('/product-sales')),
      isFalse,
    );
  });

  testWidgets('Adding a new service creates its transaction', (tester) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'cyber-business',
    });
    Map<String, dynamic>? submittedService;
    Map<String, dynamic>? submittedTransaction;
    var serviceCreated = false;
    var serviceEntryPosts = 0;
    final transactions = <Map<String, dynamic>>[];
    final service = {
      '_id': '507f1f77bcf86cd799439012',
      'name': 'Printing',
      'serviceFee': 5,
    };

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: CyberServicesScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Add Service Entry'), findsNothing);
        expect(find.text('Available Services'), findsNothing);
        expect(find.text('Record Transaction'), findsNothing);
        await tester.tap(find.text('Add a Service'));
        await tester.pumpAndSettle();

        final dialog = find.byType(AlertDialog);
        expect(find.text('Category'), findsNothing);
        expect(find.text('Description (Optional)'), findsNothing);
        await tester.enterText(
          find.descendant(of: dialog, matching: find.byType(TextField)).at(0),
          'Printing',
        );
        await tester.enterText(
          find.descendant(of: dialog, matching: find.byType(TextField)).at(1),
          '5',
        );
        await tester.enterText(
          find.descendant(of: dialog, matching: find.byType(TextField)).at(2),
          '2',
        );
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save Service'));
        await tester.pumpAndSettle();

        expect(submittedService?['name'], 'Printing');
        expect(submittedService?['serviceFee'], 5);
        expect(submittedService?.containsKey('category'), isFalse);
        expect(submittedTransaction?['serviceId'], service['_id']);
        expect(submittedTransaction?['quantity'], 2);
        expect(submittedTransaction?['externalFee'], 0);
        expect(submittedTransaction?.containsKey('totalAmount'), isFalse);
      },
      () => MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/services') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'data': serviceCreated ? [service] : [],
            }),
            200,
          );
        }
        if (path.endsWith('/services') && request.method == 'POST') {
          submittedService = Map<String, dynamic>.from(
            jsonDecode(request.body) as Map,
          );
          serviceCreated = true;
          return http.Response(
            jsonEncode({'success': true, 'data': service}),
            201,
          );
        }
        if (path.endsWith('/transactions') && request.method == 'POST') {
          submittedTransaction = Map<String, dynamic>.from(
            jsonDecode(request.body) as Map,
          );
          transactions.add({
            'service': service,
            'serviceFee': 5,
            'quantity': 2,
            'externalFee': 0,
            'totalAmount': 10,
            'paymentStatus': 'paid',
            'createdAt': DateTime.now().toIso8601String(),
          });
          return http.Response(jsonEncode({'success': true}), 201);
        }
        if (path.endsWith('/transactions')) {
          return http.Response(jsonEncode({'data': transactions}), 200);
        }
        if (path.endsWith('/service-entries')) {
          if (request.method == 'POST') serviceEntryPosts++;
          return http.Response(jsonEncode({'entries': []}), 200);
        }
        throw StateError('Unexpected Cyber service request: ${request.url}');
      }),
    );
    expect(serviceEntryPosts, 0);
  });
}
