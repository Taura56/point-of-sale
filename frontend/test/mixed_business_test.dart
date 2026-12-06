import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/screens/account_creation_screen.dart';
import 'package:frontend/screens/business_type_screen.dart';
import 'package:frontend/screens/dashboard_screen.dart';
import 'package:frontend/screens/expenses_screen.dart';
import 'package:frontend/screens/reports_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Accessories can be selected as an implemented module', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AccountCreationScreen(businessType: 'mixed')),
    );

    final createButton = find.widgetWithText(ElevatedButton, 'CREATE ACCOUNT');
    expect(tester.widget<ElevatedButton>(createButton).onPressed, isNull);
    final accessories = find.widgetWithText(FilterChip, 'Accessories Shop');
    expect(tester.widget<FilterChip>(accessories).onSelected, isNotNull);

    await tester.ensureVisible(find.text('Cyber Café'));
    await tester.tap(find.widgetWithText(FilterChip, 'Cyber Café'));
    await tester.pump();
    expect(tester.widget<ElevatedButton>(createButton).onPressed, isNull);

    await tester.ensureVisible(find.text('Accessories Shop'));
    await tester.tap(accessories);
    await tester.pump();
    expect(tester.widget<ElevatedButton>(createButton).onPressed, isNotNull);
    expect(find.text('Selected: Cyber Café, Accessories Shop'), findsOneWidget);
  });

  testWidgets('Accessories Shop is available during onboarding', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: BusinessTypeScreen()));

    await tester.ensureVisible(find.text('Accessories Shop'));
    await tester.tap(find.text('Accessories Shop'));
    await tester.pump();
    await tester.ensureVisible(find.text('CONTINUE'));
    await tester.tap(find.text('CONTINUE'));
    await tester.pumpAndSettle();

    expect(find.byType(AccountCreationScreen), findsOneWidget);
    expect(find.text('Accessories shop'), findsOneWidget);
  });

  testWidgets('Mixed dashboard shows enabled modules and combined metrics', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'mixed-business',
    });
    final paths = <String>[];
    final dashboardRequests = <Uri>[];
    var displays = <String>[
      'mixedDailyIncome',
      'mixedDailyExpenses',
      'mixedDailyProfit',
      'mixedDailyTransactions',
      'mixedBusinessPerformance',
      'mixedWeeklyGraph',
    ];

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
        await tester.pumpAndSettle();

        expect(find.text("Today's Total Income"), findsOneWidget);
        expect(find.text("Today's Expenses"), findsOneWidget);
        expect(find.text("Today's Net Profit"), findsOneWidget);
        expect(find.text("Today's Transactions"), findsOneWidget);
        expect(find.text('KSh 1000'), findsOneWidget);
        expect(find.text('KSh 100'), findsOneWidget);
        expect(find.text('KSh 400'), findsOneWidget);
        expect(find.text('Individual Business Performance'), findsOneWidget);
        expect(find.text('Weekly Net Profit'), findsOneWidget);
        final businessCard = find
            .ancestor(
              of: find.text('Individual Business Performance'),
              matching: find.byType(Card),
            )
            .first;
        final graphCard = find
            .ancestor(
              of: find.text('Weekly Net Profit'),
              matching: find.byType(Card),
            )
            .first;
        expect(
          tester.getTopLeft(graphCard).dy,
          greaterThan(tester.getTopLeft(businessCard).dy),
        );

        await tester.tap(find.byTooltip('Remove display').first);
        await tester.pumpAndSettle();
        expect(displays, hasLength(5));
        expect(displays, isNot(contains('mixedDailyIncome')));
        await tester.tap(find.text('Add Display'));
        await tester.pumpAndSettle();
        await tester.tap(find.text("Today's Total Income").last);
        await tester.pumpAndSettle();
        expect(displays, hasLength(6));
        expect(displays, contains('mixedDailyIncome'));
        expect(
          dashboardRequests.any(
            (request) => request.queryParameters['includeDaily'] == 'true',
          ),
          isTrue,
        );

        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
        final drawer = find.byType(Drawer);
        expect(
          find.descendant(of: drawer, matching: find.text('Cyber Services')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: drawer, matching: find.text('Mtush')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: drawer, matching: find.text('Repair Jobs')),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(of: drawer, matching: find.text('Cyber Services')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Service History'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: drawer, matching: find.text('Repair Jobs')),
          findsOneWidget,
        );
        expect(
          paths.any((path) => path.endsWith('/dashboard/summary')),
          isTrue,
        );
      },
      () => MockClient((request) async {
        paths.add(request.url.path);
        dashboardRequests.add(request.url);
        if (request.url.path.endsWith('/settings')) {
          return http.Response(
            jsonEncode({
              'data': {
                'role': 'owner',
                'business': {
                  'name': 'Mixed Shop',
                  'businessType': 'mixed',
                  'enabledModules': ['cybercafe', 'phone_repair', 'mtush'],
                },
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/dashboard/summary')) {
          final daily = List.generate(
            7,
            (index) => {
              'date': DateTime(2026, 12, 6 + index).toIso8601String(),
              'income': (index + 1) * 100,
              'expenses': (index + 1) * 10,
              'profit': (index + 1) * 20,
              'transactionCount': index + 1,
            },
          );
          return http.Response(
            jsonEncode({
              'data': {
                'combined': {
                  'income': 1000,
                  'sales': 1000,
                  'expenses': 100,
                  'profit': 400,
                  'transactionCount': 4,
                },
                'businesses': [
                  {
                    'key': 'cybercafe',
                    'name': 'Cyber Café',
                    'income': 600,
                    'expenses': 80,
                    'profit': 220,
                    'transactionCount': 2,
                  },
                  {
                    'key': 'phone_repair',
                    'name': 'Phone Repair',
                    'income': 0,
                    'expenses': 0,
                    'profit': 0,
                    'transactionCount': 0,
                  },
                  {
                    'key': 'mtush',
                    'name': 'Mtush',
                    'income': 400,
                    'expenses': 20,
                    'profit': 180,
                    'transactionCount': 2,
                  },
                ],
                'daily': daily,
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/dashboard/displays') &&
            request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'displays': displays},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/dashboard/displays') &&
            request.method == 'PATCH') {
          displays = List<String>.from(
            (jsonDecode(request.body) as Map)['displays'] as List,
          );
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'displays': displays},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/services')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        if (request.url.path.endsWith('/transactions')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        if (request.url.path.endsWith('/service-entries')) {
          return http.Response(jsonEncode({'entries': []}), 200);
        }
        throw StateError('Unexpected Mixed dashboard request: ${request.url}');
      }),
    );
  });

  testWidgets('Mixed reports use combined data for the selected period', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'mixed-business',
    });
    final requests = <Uri>[];

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ReportsScreen(isMixed: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Module Performance'), findsOneWidget);
        expect(find.text('Cyber Café'), findsOneWidget);
        expect(find.text('Accessories Shop'), findsOneWidget);
        expect(find.text('Accessories Shop Performance'), findsOneWidget);
        expect(find.text('Mtush'), findsOneWidget);
        expect(find.text('Repair Jobs and Collections'), findsOneWidget);
        expect(find.text('KSh 1750'), findsOneWidget);
        expect(find.text('Mtush Sales & Collections'), findsOneWidget);
        expect(
          find.text('Mtush Purchases & Stock Buying Costs'),
          findsOneWidget,
        );
        expect(find.text('Lipa Mdogo Mdogo'), findsOneWidget);
        expect(find.text('Cyber Income Sources'), findsOneWidget);
        final summaryRequests = requests
            .where((uri) => uri.path.endsWith('/dashboard/summary'))
            .toList();
        expect(summaryRequests, hasLength(1));
        expect(summaryRequests.single.queryParameters['startDate'], isNotNull);
        expect(summaryRequests.single.queryParameters['endDate'], isNotNull);

        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();

        expect(
          requests.where((uri) => uri.path.endsWith('/dashboard/summary')),
          hasLength(3),
        );
        expect(
          requests.where((uri) => uri.path.endsWith('/cyber/reports')),
          hasLength(3),
        );
        expect(
          requests.where((uri) => uri.path.endsWith('/mtush/reports')),
          hasLength(3),
        );
        expect(
          requests.where((uri) => uri.path.endsWith('/repair/reports')),
          hasLength(3),
        );
        for (final request in requests.where(
          (uri) => uri.path.endsWith('/dashboard/summary'),
        )) {
          final range = DateTime.parse(request.queryParameters['endDate']!)
              .difference(DateTime.parse(request.queryParameters['startDate']!))
              .inDays;
          expect(range, anyOf(1, 7, inInclusiveRange(28, 31)));
        }
      },
      () => MockClient((request) async {
        requests.add(request.url);
        if (request.url.path.endsWith('/cyber/reports')) {
          return http.Response(
            jsonEncode({
              'data': {
                'summary': {
                  'income': 900,
                  'expenses': 100,
                  'grossProfit': 800,
                  'netProfit': 700,
                  'transactionCount': 4,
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
                'expenseBreakdown': {'total': 100, 'byCategory': []},
                'paymentMethods': [],
                'paymentStatuses': [],
                'topServices': [],
                'daily': [],
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/mtush/reports')) {
          return http.Response(
            jsonEncode({
              'metrics': {
                'revenue': {},
                'profit': {},
                'daily': [],
                'expenses': {},
                'purchases': {},
                'installments': {},
                'inventory': {},
                'reserved': {},
                'lowStock': {},
                'stockMovements': {},
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/repair/reports')) {
          return http.Response(
            jsonEncode({
              'data': {
                'jobs': {'statusCounts': {}},
                'expenses': {'byCategory': []},
                'profit': {'net': 0},
                'daily': [],
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'data': {
              'enabledModules': [
                'cybercafe',
                'phone_repair',
                'accessories_shop',
                'mtush',
              ],
              'combined': {
                'income': 1750,
                'expenses': 270,
                'profit': 1000,
                'transactionCount': 9,
              },
              'businesses': [
                {
                  'key': 'cybercafe',
                  'name': 'Cyber Café',
                  'income': 900,
                  'expenses': 100,
                  'profit': 700,
                  'transactionCount': 4,
                },
                {
                  'key': 'accessories_shop',
                  'name': 'Accessories Shop',
                  'income': 250,
                  'expenses': 20,
                  'profit': 100,
                  'transactionCount': 2,
                },
                {
                  'key': 'mtush',
                  'name': 'Mtush',
                  'income': 600,
                  'expenses': 150,
                  'profit': 200,
                  'transactionCount': 3,
                },
              ],
            },
          }),
          200,
        );
      }),
    );
  });

  testWidgets('Mixed expenses save the chosen module attribution', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'mixed-business',
    });
    Map<String, dynamic>? submitted;

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: ExpensesScreen(
              isMixed: true,
              enabledModules: ['cybercafe', 'mtush'],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Expense').first);
        await tester.pumpAndSettle();

        final dialog = find.byType(AlertDialog);
        await tester.enterText(
          find
              .descendant(of: dialog, matching: find.byType(TextFormField))
              .at(0),
          'Stock delivery',
        );
        await tester.enterText(
          find
              .descendant(of: dialog, matching: find.byType(TextFormField))
              .at(1),
          '25',
        );
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mtush').last);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Save Expense'));
        await tester.pumpAndSettle();

        expect(submitted?['title'], 'Stock delivery');
        expect(submitted?['module'], 'mtush');
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/expenses') &&
            request.method == 'POST') {
          submitted = Map<String, dynamic>.from(
            jsonDecode(request.body) as Map,
          );
          return http.Response(
            jsonEncode({'success': true, 'expense': submitted}),
            201,
          );
        }
        if (request.url.path.endsWith('/expenses')) {
          return http.Response(jsonEncode({'expenses': []}), 200);
        }
        throw StateError('Unexpected Mixed expense request: ${request.url}');
      }),
    );
  });
}
