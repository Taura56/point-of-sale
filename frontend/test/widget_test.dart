import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:frontend/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/screens/dashboard_screen.dart';
import 'package:frontend/screens/mtush_management_screen.dart';
import 'package:frontend/screens/product_sales_screen.dart';
import 'package:frontend/screens/repair_jobs_screen.dart';
import 'package:frontend/screens/login_screen.dart';
import 'package:frontend/screens/account_creation_screen.dart';
import 'package:frontend/screens/expenses_screen.dart';
import 'package:frontend/screens/inventory_screen.dart';
import 'package:frontend/screens/reports_screen.dart';
import 'package:frontend/screens/settings_screen.dart';
import 'package:frontend/repair/navigation/phone_repair_navigation.dart';
import 'package:frontend/repair/screens/repair_dashboard_screen.dart';
import 'package:frontend/repair/screens/repair_details_screen.dart';
import 'package:frontend/widgets/date_period_filter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter/gestures.dart';

Future<void> _pumpAppWithoutNetwork(WidgetTester tester) {
  return http.runWithClient(
    () async {
      await tester.pumpWidget(const BusinessManagerApp());
      await tester.pumpAndSettle();
    },
    () => MockClient((_) async {
      throw StateError('The login screen should not make HTTP requests.');
    }),
  );
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'hasCompletedOnboarding': true});
  });

  testWidgets('Business Manager launches on the login screen', (tester) async {
    await _pumpAppWithoutNetwork(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Sign in to manage your business'), findsOneWidget);
  });

  testWidgets('login screen has email, password, and login controls', (
    tester,
  ) async {
    await _pumpAppWithoutNetwork(tester);

    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'LOGIN'), findsOneWidget);
  });

  testWidgets('form fields use the shared blue-and-white styling', (
    tester,
  ) async {
    await _pumpAppWithoutNetwork(tester);

    final field = tester.widget<InputDecorator>(
      find
          .descendant(
            of: find.byType(TextFormField).first,
            matching: find.byType(InputDecorator),
          )
          .first,
    );

    expect(field.decoration.filled, isTrue);
    expect(field.decoration.fillColor, Colors.white);
    expect(field.decoration.enabledBorder, isA<OutlineInputBorder>());

    expect(
      (field.decoration.enabledBorder as OutlineInputBorder).borderSide.color,
      const Color(0xFFD5E3F0),
    );

    expect(field.decoration.focusedBorder, isA<OutlineInputBorder>());

    expect(
      (field.decoration.focusedBorder as OutlineInputBorder).borderSide.color,
      const Color(0xFF1565C0),
    );
  });

  testWidgets('login screen opens account creation form', (tester) async {
    await _pumpAppWithoutNetwork(tester);

    await tester.ensureVisible(find.text("Don't have an account? Create one"));

    await tester.tap(find.text("Don't have an account? Create one"));
    await tester.pumpAndSettle();

    expect(find.byType(AccountCreationScreen), findsOneWidget);
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('Business name'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
  });

  testWidgets('quick sale opens a dialog instead of the sales page', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ProductSalesScreen(openSaleOnOpen: true)),
        );

        await tester.pump();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Product Sales'), findsNothing);
      },
      () => MockClient((_) async {
        throw StateError('The quick-sale dialog should not make this request.');
      }),
    );
  });

  testWidgets('new repair dialog captures customer and device details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: RepairJobsScreen()));

        await tester.pump();

        await tester.tap(find.text('Register Repair Job'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Customer name *'), findsOneWidget);
        expect(find.text('Customer phone *'), findsOneWidget);
        expect(
          find.text('Device type (e.g. phone or tablet) *'),
          findsOneWidget,
        );
        expect(find.text('Reported fault *'), findsOneWidget);
        expect(find.text('Repair name (optional)'), findsOneWidget);
        expect(find.text('Estimated cost (KSh) *'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          findsNWidgets(8),
        );
      },
      () => MockClient((_) async {
        throw StateError('The repair form should not make this request.');
      }),
    );
  });

  testWidgets('terminal repair statuses cannot be changed in repair details', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RepairDetailsScreen(
          job: {'_id': 'repair-1', 'status': 'collected'},
        ),
      ),
    );

    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(find.textContaining('Status is locked'), findsOneWidget);
    expect(find.textContaining('super admin'), findsOneWidget);
  });

  testWidgets(
    'Phone Repair jobs adapt between desktop table and mobile cards',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      FlutterSecureStorage.setMockInitialValues({
        'auth_token': 'test-token',
        'business_id': 'repair-business',
      });
      final job = {
        '_id': 'job-1',
        'customerName': 'Test Customer',
        'customerPhone': '0712345678',
        'deviceType': 'Phone',
        'brand': 'Samsung',
        'model': 'A-series',
        'reportedProblem': 'Cracked screen',
        'estimatedCost': 250,
        'repairCost': 0,
        'amountPaid': 0,
        'status': 'received',
        'createdAt': DateTime.now().toIso8601String(),
      };

      await http.runWithClient(
        () async {
          await tester.pumpWidget(const MaterialApp(home: RepairJobsScreen()));
          await tester.pumpAndSettle();
          expect(find.byType(DataTable), findsOneWidget);

          tester.view.physicalSize = const Size(390, 844);
          await tester.pumpWidget(
            const MaterialApp(
              home: RepairJobsScreen(key: ValueKey('mobile-repairs')),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(DataTable), findsNothing);
          expect(find.textContaining('Test Customer'), findsOneWidget);
          expect(find.text('Received'), findsOneWidget);
        },
        () => MockClient(
          (_) async => http.Response(
            jsonEncode({
              'data': [job],
            }),
            200,
          ),
        ),
      );
    },
  );

  test('Phone Repair drawer entries target the existing screens', () {
    final destinations = <Widget>[];
    final items = phoneRepairDrawerItems(onOpen: destinations.add);

    for (final item in items.whereType<ListTile>()) {
      item.onTap!();
    }

    expect(destinations, hasLength(3));
    expect(destinations[0], isA<RepairJobsScreen>());
    expect(destinations[1], isA<ExpensesScreen>());
    expect((destinations[1] as ExpensesScreen).isPhoneRepair, isTrue);
    expect(destinations[2], isA<ReportsScreen>());
    expect((destinations[2] as ReportsScreen).isPhoneRepair, isTrue);
  });

  testWidgets('Inventory shows its branded layout while loading', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: InventoryScreen()));

    expect(find.text('INVENTORY'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);

    expect(
      tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
      const Color(0xFF1565C0),
    );
  });

  testWidgets('Inventory can open the add-item form', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: InventoryScreen()));

    await tester.tap(find.text('Add Item'));
    await tester.pump();

    expect(find.text('Add Inventory Item'), findsOneWidget);
    expect(find.text('Product Name'), findsOneWidget);
    expect(find.text('Cost Price (KSh)'), findsOneWidget);
    expect(find.text('Selling Price (KSh)'), findsOneWidget);
    expect(find.text('Quantity in Stock'), findsOneWidget);
    expect(find.text('Low Stock Alert Level'), findsOneWidget);
  });

  testWidgets('Lipa Mdogo order dialog opens on a phone-sized screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: MtushManagementScreen(initialTab: 1, showAppBar: false),
          ),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.text('New Lipa Mdogo Order'));
        await tester.pumpAndSettle();

        expect(find.text('New Lipa Mdogo order'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        final path = request.url.path;

        final response = path.endsWith('/settings')
            ? {
                'data': {'role': 'owner'},
              }
            : path.endsWith('/mtush/installment-orders')
            ? {'orders': <dynamic>[]}
            : path.endsWith('/inventory')
            ? {'items': <dynamic>[]}
            : path.endsWith('/dashboard/displays')
            ? {
                'data': {
                  'displays': ['mtushDailySales'],
                },
              }
            : path.endsWith('/mtush/dashboard')
            ? {
                'metrics': {
                  'profitByDay': [0, 0, 0, 0, 0, 0, 0],
                },
              }
            : {'metrics': <String, dynamic>{}};

        return http.Response(jsonEncode(response), 200);
      }),
    );
  });

  testWidgets('Mtush dashboard has customizable metric display cards', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });

    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var selectedDisplays = [
      'mtushDailySales',
      'mtushInventoryValue',
      'mtushReservedStock',
      'mtushWeeklyOperatingProfit',
    ];

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: MtushManagementScreen()),
        );

        await tester.pumpAndSettle();

        expect(find.text('Mtush Boutique'), findsOneWidget);
        expect(find.text('Dashboard Displays'), findsOneWidget);
        expect(find.text("Today's Total Profit"), findsOneWidget);
        expect(find.text('Current Stock Value'), findsOneWidget);
        expect(find.text('LIPA MDOGO ASSETS'), findsOneWidget);
        expect(find.text('Operating Profit'), findsOneWidget);
        expect(find.text('Make a Sale'), findsOneWidget);
        expect(find.text('Add Stock'), findsOneWidget);
        expect(find.text('LIPA MDOGO'), findsOneWidget);

        final graphCard = find
            .ancestor(
              of: find.text('Operating Profit'),
              matching: find.byType(Card),
            )
            .first;

        final inventoryCard = find
            .ancestor(
              of: find.text('Current Stock Value'),
              matching: find.byType(Card),
            )
            .first;

        expect(
          tester.getTopLeft(graphCard).dy,
          greaterThan(tester.getTopLeft(inventoryCard).dy),
        );

        await tester.tap(find.text('Add Display'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Weekly Tithe (10%)'));
        await tester.pumpAndSettle();

        expect(selectedDisplays, contains('mtushWeeklyTithe'));
        expect(find.text('Weekly Tithe (10%)'), findsOneWidget);
        expect(find.text('Cost of Goods Sold'), findsNothing);
        expect(find.text('Available Stock'), findsNothing);
        expect(find.text('Pending Installment Orders'), findsNothing);
        expect(find.text('Awaiting Collection'), findsNothing);
        expect(find.text('Completed Collections'), findsNothing);
      },
      () => MockClient((request) async {
        final path = request.url.path;

        if (request.method == 'PATCH' && path.endsWith('/dashboard/displays')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;

          selectedDisplays = List<String>.from(body['displays'] as List);

          return http.Response(
            jsonEncode({
              'data': {'displays': selectedDisplays},
            }),
            200,
          );
        }

        final response = path.endsWith('/settings')
            ? {
                'data': {
                  'role': 'owner',
                  'business': {
                    'name': 'Mtush Boutique',
                    'businessType': 'mtush',
                    'location': 'Nairobi',
                  },
                },
              }
            : path.endsWith('/mtush/installment-orders')
            ? {'orders': <dynamic>[]}
            : path.endsWith('/inventory')
            ? {'items': <dynamic>[]}
            : path.endsWith('/dashboard/displays')
            ? {
                'data': {'displays': selectedDisplays},
              }
            : path.endsWith('/mtush/dashboard')
            ? {
                'metrics': {
                  'collected': {'cash': 1500},
                  'revenue': {'total': 4000},
                  'inventory': {'value': 25000, 'availableUnits': 8},
                  'cogs': {'total': 2000},
                  'profit': {'total': 2000},
                  'profitByDay': [0, 100, 200, 300, 400, 500, 500],
                  'reserved': {'units': 2, 'value': 5000},
                  'lowStock': {'count': 1},
                  'outstanding': {'amount': 700},
                  'pending': {'count': 2},
                  'awaitingCollection': {'count': 1},
                  'collectedOrders': {'count': 3},
                },
              }
            : {'metrics': <String, dynamic>{}};

        return http.Response(jsonEncode(response), 200);
      }),
    );
  });

  testWidgets('Mtush dashboard sale form loads after inventory requests', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: MtushManagementScreen()),
        );

        await tester.pumpAndSettle();

        final saleButton = find.text('Make a Sale');

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);

        final buttonPosition = tester.getCenter(saleButton);

        await mouse.addPointer(location: buttonPosition);
        await mouse.moveTo(buttonPosition);
        await tester.pump();

        await mouse.down(buttonPosition);
        await mouse.up();

        await tester.pumpAndSettle();

        expect(find.text('New product sale'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        final path = request.url.path;

        final response = path.endsWith('/settings')
            ? {
                'data': {
                  'role': 'owner',
                  'business': {
                    'name': 'Mtush Boutique',
                    'businessType': 'mtush',
                  },
                },
              }
            : path.endsWith('/mtush/installment-orders')
            ? {'orders': <dynamic>[]}
            : path.endsWith('/inventory')
            ? {
                'items': [
                  {
                    '_id': 'test-item',
                    'name': 'Test item',
                    'quantityInStock': 2,
                    'reservedQuantity': 0,
                    'costPrice': 200,
                    'sellingPrice': 500,
                  },
                ],
              }
            : path.endsWith('/product-sales')
            ? {'sales': <dynamic>[]}
            : path.endsWith('/dashboard/displays')
            ? {
                'data': {
                  'displays': ['mtushDailySales'],
                },
              }
            : path.endsWith('/mtush/dashboard')
            ? {
                'metrics': {
                  'profitByDay': [0, 0, 0, 0, 0, 0, 0],
                },
              }
            : {'metrics': <String, dynamic>{}};

        return http.Response(jsonEncode(response), 200);
      }),
    );
  });

  testWidgets('Dashboard graph stays below all selected metric cards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

        await tester.pumpAndSettle();

        final graphCard = find
            .ancestor(
              of: find.text('Operating Profit'),
              matching: find.byType(Card),
            )
            .first;

        final expensesCard = find
            .ancestor(
              of: find.text("Today's Expenses"),
              matching: find.byType(Card),
            )
            .first;

        expect(
          tester.getTopLeft(graphCard).dy,
          greaterThan(tester.getTopLeft(expensesCard).dy),
        );
      },
      () => MockClient((request) async {
        final path = request.url.path;

        final response = path.endsWith('/settings')
            ? {
                'data': {
                  'business': {
                    'name': 'General Store',
                    'businessType': 'retail_shop',
                  },
                },
              }
            : path.endsWith('/dashboard/displays')
            ? {
                'data': {
                  'displays': [
                    'weeklyOperatingProfit',
                    'dailyExpenses',
                    'dailyTotalMoney',
                  ],
                },
              }
            : {
                'dashboard': {
                  'dailyTotalMoney': 1000,
                  'weeklyTithe': 700,
                  'weeklyTotalMoney': 7000,
                  'lowStockItems': 2,
                  'dailyExpenses': 300,
                  'weeklyMoneyByDay': [500, 1000, 1500, 1000, 1000, 1000, 1000],
                },
              };

        return http.Response(jsonEncode(response), 200);
      }),
    );
  });

  testWidgets('Lipa Mdogo order can be created with an initial deposit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });

    http.Request? createOrderRequest;

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: MtushManagementScreen(initialTab: 1, showAppBar: false),
          ),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.text('New Lipa Mdogo Order'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextFormField).first,
          'Test Customer',
        );

        await tester.enterText(find.byType(TextField).last, '100');

        await tester.tap(find.text('Create order'));
        await tester.pumpAndSettle();

        expect(createOrderRequest, isNotNull);

        final body =
            jsonDecode(createOrderRequest!.body) as Map<String, dynamic>;

        final initialPayment = body['initialPayment'] as Map<String, dynamic>;

        expect(
          initialPayment['idempotencyKey'],
          matches(RegExp(r'^\d+-[0-9a-f]{32}$')),
        );

        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        if (request.method == 'POST') {
          createOrderRequest = request;
          return http.Response('{"success":true}', 201);
        }

        final path = request.url.path;

        final response = path.endsWith('/settings')
            ? {
                'data': {'role': 'owner'},
              }
            : path.endsWith('/mtush/installment-orders')
            ? {'orders': <dynamic>[]}
            : path.endsWith('/inventory')
            ? {
                'items': [
                  {
                    '_id': 'test-item',
                    'name': 'Test item',
                    'quantityInStock': 2,
                    'reservedQuantity': 0,
                    'sellingPrice': 500,
                  },
                ],
              }
            : path.endsWith('/dashboard/displays')
            ? {
                'data': {
                  'displays': ['mtushDailySales'],
                },
              }
            : path.endsWith('/mtush/dashboard')
            ? {
                'metrics': {
                  'profitByDay': [0, 0, 0, 0, 0, 0, 0],
                },
              }
            : {'metrics': <String, dynamic>{}};

        return http.Response(jsonEncode(response), 200);
      }),
    );
  });

  testWidgets('Reports opens with the branded page header', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ReportsScreen()));

    expect(find.text('REPORTS'), findsOneWidget);

    expect(
      tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
      const Color(0xFF1565C0),
    );
  });

  testWidgets('Phone Repair reports use the scoped API and selected period', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'repair-business',
    });
    final reportRequests = <Uri>[];
    final metrics = {
      'jobs': {
        'count': 1,
        'repairCharges': 100,
        'finalCharges': 100,
        'estimatedCharges': 0,
        'paidToDate': 50,
        'outstanding': 50,
        'currentOutstanding': 50,
        'statusCounts': <String, int>{},
      },
      'expenses': {'total': 0, 'byCategory': <dynamic>[]},
      'profit': {'net': 100},
      'daily': <dynamic>[],
    };

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ReportsScreen(isPhoneRepair: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Phone Repair Performance'), findsOneWidget);
        expect(find.text('Repair Jobs and Collections'), findsOneWidget);
        expect(find.text('Parts and Accessories Sales'), findsNothing);
        expect(find.text('Current Parts and Accessories Stock'), findsNothing);
        expect(find.text('Top Cyber Services'), findsNothing);
        expect(reportRequests, hasLength(1));

        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();

        expect(reportRequests, hasLength(2));
        expect(
          reportRequests.every((uri) => uri.path.endsWith('/repair/reports')),
          isTrue,
        );
        final dayRange =
            DateTime.parse(reportRequests[0].queryParameters['endDate']!)
                .difference(
                  DateTime.parse(
                    reportRequests[0].queryParameters['startDate']!,
                  ),
                )
                .inDays;
        final weekRange =
            DateTime.parse(reportRequests[1].queryParameters['endDate']!)
                .difference(
                  DateTime.parse(
                    reportRequests[1].queryParameters['startDate']!,
                  ),
                )
                .inDays;
        expect(dayRange, 1);
        expect(weekRange, 7);

        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();
        expect(reportRequests, hasLength(3));
        expect(
          reportRequests.every((uri) => uri.path.endsWith('/repair/reports')),
          isTrue,
        );
        final monthRange =
            DateTime.parse(reportRequests[2].queryParameters['endDate']!)
                .difference(
                  DateTime.parse(
                    reportRequests[2].queryParameters['startDate']!,
                  ),
                )
                .inDays;
        expect(monthRange, inInclusiveRange(28, 31));
      },
      () => MockClient((request) async {
        reportRequests.add(request.url);
        return http.Response(jsonEncode({'data': metrics}), 200);
      }),
    );
  });

  testWidgets('Phone Repair dashboard and drawer are module-specific', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'repair-business',
    });
    final requestPaths = <String>[];
    final dashboardData = {
      'jobs': {
        'count': 0,
        'repairCharges': 0,
        'finalCharges': 0,
        'estimatedCharges': 0,
        'paidToDate': 0,
        'outstanding': 0,
        'currentOutstanding': 0,
        'statusCounts': <String, int>{},
      },
      'expenses': {'total': 0, 'byCategory': <dynamic>[]},
      'profit': {'net': 0},
      'daily': <dynamic>[],
    };
    final selectedDisplays = [
      'repairDailyMoney',
      'repairWeeklyTithe',
      'repairDailyExpenses',
      'repairWeeklyGraph',
    ];

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Dashboard Displays'), findsOneWidget);
        expect(find.text("Today's Total Money"), findsOneWidget);
        expect(find.text('Weekly Tithe (10%)'), findsOneWidget);
        expect(find.text("Today's Expenses"), findsOneWidget);
        expect(find.text('Weekly Net Result'), findsOneWidget);
        expect(find.text('Pending Repairs'), findsNothing);
        expect(find.text('Repairs In Progress'), findsNothing);
        expect(find.text('Product Sales'), findsNothing);
        expect(find.text('Parts and Accessories'), findsNothing);
        expect(find.text('Inventory'), findsNothing);
        expect(
          requestPaths.any((path) => path.endsWith('/repair/dashboard')),
          isTrue,
        );
        expect(
          requestPaths.where(
            (path) =>
                path.endsWith('/transactions') ||
                path.endsWith('/service-entries') ||
                path.contains('/mtush/'),
          ),
          isEmpty,
        );

        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
        expect(find.text('Dashboard'), findsOneWidget);
        expect(find.text('Repair Jobs'), findsOneWidget);
        expect(find.text('Stock / Parts and Accessories'), findsNothing);
        expect(find.text('Product Sales'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(Drawer),
            matching: find.text('Expenses'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(Drawer),
            matching: find.text('Reports'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(Drawer),
            matching: find.text('Settings'),
          ),
          findsOneWidget,
        );
        expect(find.text('Cyber Services & Sales'), findsNothing);
        expect(find.text('Mtush Product Sales'), findsNothing);
      },
      () => MockClient((request) async {
        requestPaths.add(request.url.path);
        final response = request.url.path.endsWith('/settings')
            ? {
                'data': {
                  'business': {
                    'name': 'Repair Shop',
                    'businessType': 'phone_repair',
                    'enabledModules': ['phone_repair'],
                  },
                },
              }
            : request.url.path.endsWith('/dashboard/displays')
            ? {
                'data': {'displays': selectedDisplays},
              }
            : {'data': dashboardData};
        return http.Response(jsonEncode(response), 200);
      }),
    );
  });

  testWidgets('Phone Repair dashboard remains responsive across widths', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'repair-business',
    });
    var selectedDisplays = [
      'repairDailyMoney',
      'repairWeeklyTithe',
      'repairDailyExpenses',
      'repairWeeklyGraph',
    ];
    final dashboardData = {
      'jobs': {
        'count': 3,
        'repairCharges': 250,
        'finalCharges': 250,
        'estimatedCharges': 40,
        'paidToDate': 150,
        'outstanding': 100,
        'currentOutstanding': 400,
        'statusCounts': {
          'received': 1,
          'in_progress': 1,
          'completed': 1,
          'collected': 2,
          'cancelled': 0,
        },
      },
      'expenses': {'total': 20, 'byCategory': <dynamic>[]},
      'profit': {'net': 230},
      'daily': List.generate(
        7,
        (index) => {
          'date':
              '2025-03-${(index + 1).toString().padLeft(2, '0')}T00:00:00.000Z',
          'repairCharges': index == 1 ? 250 : 0,
          'expenses': index == 1 ? 20 : 0,
          'netRecorded': index == 1 ? 230 : 0,
        },
      ),
    };

    await http.runWithClient(
      () async {
        for (final size in [
          const Size(1280, 900),
          const Size(768, 1024),
          const Size(390, 844),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: RepairDashboardScreen(key: ValueKey(size.width)),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Dashboard Displays'), findsOneWidget);
          expect(find.text("Today's Total Money"), findsOneWidget);
          expect(find.text('Weekly Tithe (10%)'), findsOneWidget);
          expect(find.text("Today's Expenses"), findsOneWidget);
          expect(find.text('Weekly Net Result'), findsOneWidget);
          expect(find.text('KSh 250'), findsOneWidget);
          expect(find.text('KSh 25'), findsOneWidget);
          expect(find.text('KSh 230'), findsOneWidget);
          expect(find.text('Product Sales'), findsNothing);
          expect(tester.takeException(), isNull);

          if (size.width == 1280) {
            final graphCard = find
                .ancestor(
                  of: find.text('Weekly Net Result'),
                  matching: find.byType(Card),
                )
                .first;
            final expensesCard = find
                .ancestor(
                  of: find.text("Today's Expenses"),
                  matching: find.byType(Card),
                )
                .first;
            expect(
              tester.getTopLeft(graphCard).dy,
              greaterThan(tester.getTopLeft(expensesCard).dy),
            );

            await tester.tap(find.byTooltip('Remove display').first);
            await tester.pumpAndSettle();
            expect(selectedDisplays, hasLength(3));
            expect(find.text("Today's Total Money"), findsNothing);

            await tester.tap(find.text('Add Display'));
            await tester.pumpAndSettle();
            await tester.tap(find.text("Today's Total Money").last);
            await tester.pumpAndSettle();
            expect(selectedDisplays, contains('repairDailyMoney'));
            expect(find.text("Today's Total Money"), findsOneWidget);
            expect(
              tester.getTopLeft(graphCard).dy,
              greaterThan(tester.getTopLeft(expensesCard).dy),
            );
          }
        }
      },
      () => MockClient((request) async {
        if (request.method == 'PATCH' &&
            request.url.path.endsWith('/dashboard/displays')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          selectedDisplays = List<String>.from(body['displays'] as List);
          return http.Response(
            jsonEncode({
              'data': {'displays': selectedDisplays},
            }),
            200,
          );
        }

        final response = request.url.path.endsWith('/dashboard/displays')
            ? {
                'data': {'displays': selectedDisplays},
              }
            : {'data': dashboardData};
        return http.Response(jsonEncode(response), 200);
      }),
    );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Phone Repair expenses filter and record on mobile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'repair-business',
    });
    final today = DateTime.now();
    final expenses = <Map<String, dynamic>>[
      {
        '_id': 'current-expense',
        'title': 'Screen replacement supplies',
        'category': 'supplies',
        'amount': 25,
        'paymentMethod': 'mpesa',
        'expenseDate': today.toIso8601String(),
      },
      {
        '_id': 'older-expense',
        'title': 'Workshop rent',
        'category': 'rent',
        'amount': 200,
        'paymentMethod': 'cash',
        'expenseDate': DateTime(2020, 1, 1).toIso8601String(),
      },
    ];

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ExpensesScreen(isPhoneRepair: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('PHONE REPAIR EXPENSES'), findsOneWidget);
        expect(
          tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
          const Color(0xFF1565C0),
        );
        expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isTrue);
        expect(find.text('Screen replacement supplies'), findsOneWidget);
        expect(find.text('Workshop rent'), findsOneWidget);
        expect(find.text('KSh 225'), findsOneWidget);
        expect(find.byType(DataTable), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.enterText(
          find.byType(TextField).first,
          'screen replacement',
        );
        await tester.pumpAndSettle();
        expect(find.text('Screen replacement supplies'), findsOneWidget);
        expect(find.text('Workshop rent'), findsNothing);

        await tester.tap(find.byIcon(Icons.clear));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All dates'));
        await tester.pumpAndSettle();
        expect(find.text('Workshop rent'), findsNothing);
        expect(find.byType(DatePeriodFilterBar), findsOneWidget);

        await tester.ensureVisible(find.text('Add Expense'));
        await tester.tap(find.text('Add Expense'));
        await tester.pumpAndSettle();
        expect(find.text('Expense Title'), findsOneWidget);
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Repair bench supplies',
        );
        await tester.enterText(find.byType(TextFormField).at(1), '50');
        await tester.tap(find.text('Save Expense'));
        await tester.pumpAndSettle();
        expect(find.text('Repair bench supplies'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        expect(request.url.path, endsWith('/expenses'));
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final savedExpense = {...body, '_id': 'new-expense'};
          expenses.insert(0, savedExpense);
          return http.Response(
            jsonEncode({'success': true, 'expense': savedExpense}),
            201,
          );
        }
        return http.Response(jsonEncode({'expenses': expenses}), 200);
      }),
    );
  });

  testWidgets('Phone Repair expenses use a table on desktop', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'repair-business',
    });

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ExpensesScreen(isPhoneRepair: true)),
        );
        await tester.pumpAndSettle();
        expect(find.text('PHONE REPAIR EXPENSES'), findsOneWidget);
        expect(find.byType(DataTable), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        expect(request.url.path, endsWith('/expenses'));
        return http.Response(
          jsonEncode({
            'expenses': [
              {
                '_id': 'expense-1',
                'title': 'Repair bench rent',
                'category': 'rent',
                'amount': 125,
                'paymentMethod': 'cash',
                'expenseDate': DateTime.now().toIso8601String(),
              },
            ],
          }),
          200,
        );
      }),
    );
  });

  testWidgets('Mtush expenses filter and add on mobile', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });
    final today = DateTime.now();
    final expenses = <Map<String, dynamic>>[
      {
        '_id': 'current-expense',
        'title': 'Transport delivery',
        'category': 'transport',
        'amount': 25,
        'paymentMethod': 'mpesa',
        'expenseDate': today.toIso8601String(),
        'description': 'Stock collection',
        'recordedBy': {'fullName': 'Mtush Owner'},
      },
      {
        '_id': 'older-expense',
        'title': 'Older rent',
        'category': 'rent',
        'amount': 200,
        'paymentMethod': 'cash',
        'expenseDate': DateTime(2020, 1, 1).toIso8601String(),
      },
    ];

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ExpensesScreen(isMtush: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('MTUSH EXPENSES'), findsOneWidget);
        expect(
          tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
          const Color(0xFF1565C0),
        );
        expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isTrue);
        expect(find.text('Transport delivery'), findsOneWidget);
        expect(find.text('Older rent'), findsOneWidget);
        expect(find.text('KSh 225'), findsOneWidget);
        expect(find.byType(DataTable), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('All dates'));
        await tester.pumpAndSettle();
        expect(find.text('Older rent'), findsNothing);
        expect(find.text('KSh 25'), findsWidgets);

        await tester.ensureVisible(find.text('Add Expense'));
        await tester.tap(find.text('Add Expense'));
        await tester.pumpAndSettle();
        expect(find.text('Expense Title'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).at(0), 'Mtush rent');
        await tester.enterText(find.byType(TextFormField).at(1), '125');
        await tester.tap(find.text('Save Expense'));
        await tester.pumpAndSettle();
        expect(find.text('Mtush rent'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        expect(request.url.path, endsWith('/expenses'));
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final savedExpense = {
            ...body,
            '_id': 'new-expense',
            'recordedBy': {'fullName': 'Mtush Owner'},
          };
          expenses.insert(0, savedExpense);
          return http.Response(
            jsonEncode({'success': true, 'expense': savedExpense}),
            201,
          );
        }
        return http.Response(jsonEncode({'expenses': expenses}), 200);
      }),
    );
  });

  testWidgets('Mtush expenses use a table at desktop width', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ExpensesScreen(isMtush: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('MTUSH EXPENSES'), findsOneWidget);
        expect(find.byType(DataTable), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        expect(request.url.path, endsWith('/expenses'));
        return http.Response(
          jsonEncode({
            'expenses': [
              {
                '_id': 'expense-1',
                'title': 'Transport delivery',
                'category': 'transport',
                'amount': 25,
                'paymentMethod': 'mpesa',
                'expenseDate': DateTime.now().toIso8601String(),
              },
            ],
          }),
          200,
        );
      }),
    );
  });

  testWidgets('Mtush reports load only Mtush data and refresh by period', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'test-token',
      'business_id': 'test-business',
    });
    final reportRequests = <Uri>[];
    final metrics = {
      'revenue': {'productSales': 200, 'installmentOrders': 300, 'total': 500},
      'expenses': {
        'count': 1,
        'total': 25,
        'byCategory': [
          {'category': 'transport', 'count': 1, 'amount': 25},
        ],
      },
      'profit': {
        'productSales': 100,
        'installmentOrders': 100,
        'total': 300,
        'net': 275,
      },
      'purchases': {
        'count': 1,
        'totalCost': 100,
        'baleCost': 100,
        'individualCost': 0,
        'sellableUnits': 2,
      },
      'cogs': {'productSales': 100, 'installmentOrders': 100, 'total': 200},
      'installments': {'count': 1, 'revenue': 300, 'cogs': 100},
      'installmentPayments': {'count': 1, 'total': 30, 'byMethod': []},
      'collected': {'productSalesCount': 1},
      'outstanding': {'orderCount': 1, 'amount': 270},
      'pending': {'count': 1, 'amount': 270},
      'awaitingCollection': {'count': 0, 'amount': 0},
      'collectedOrders': {'count': 0, 'amount': 0},
      'inventory': {
        'productCount': 1,
        'physicalUnits': 2,
        'availableUnits': 1,
        'value': 50,
      },
      'reserved': {'units': 1, 'value': 25},
      'lowStock': {'count': 0, 'items': []},
      'stockMovements': {
        'count': 1,
        'stockInUnits': 2,
        'stockOutUnits': 1,
        'adjustmentUnits': 0,
      },
      'daily': [
        {
          'date': DateTime.now().toUtc().toIso8601String(),
          'revenue': 500,
          'cogs': 200,
          'expenses': 25,
          'netProfit': 275,
        },
      ],
    };

    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ReportsScreen(isMtush: true)),
        );
        await tester.pumpAndSettle();

        expect(find.text('REPORTS'), findsOneWidget);
        expect(find.text('Mtush Sales'), findsOneWidget);
        expect(find.text('Mtush Expenses by Category'), findsOneWidget);
        expect(find.text('Top Cyber Services'), findsNothing);
        expect(find.text('Repairs'), findsNothing);
        expect(find.text('KSh 500'), findsWidgets);
        expect(find.text('KSh 275'), findsWidgets);
        expect(reportRequests, hasLength(1));
        expect(reportRequests.single.path, endsWith('/mtush/reports'));
        final firstRange = reportRequests.single.queryParameters;
        expect(firstRange.keys, containsAll(['startDate', 'endDate']));
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();

        expect(reportRequests, hasLength(2));
        expect(reportRequests.last.path, endsWith('/mtush/reports'));
        final weekRange = reportRequests.last.queryParameters;
        final rangeLength =
            DateTime.parse(weekRange['endDate']!)
                .difference(DateTime.parse(weekRange['startDate']!)) +
            const Duration(milliseconds: 1);
        expect(rangeLength, const Duration(days: 7));
        final dayLength =
            DateTime.parse(firstRange['endDate']!)
                .difference(DateTime.parse(firstRange['startDate']!)) +
            const Duration(milliseconds: 1);
        expect(dayLength, const Duration(days: 1));

        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();
        expect(reportRequests, hasLength(3));
        final monthRange = reportRequests.last.queryParameters;
        final monthLength =
            DateTime.parse(monthRange['endDate']!)
                .difference(DateTime.parse(monthRange['startDate']!)) +
            const Duration(milliseconds: 1);
        expect(monthLength.inDays, inInclusiveRange(28, 31));
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        reportRequests.add(request.url);
        expect(request.url.path, endsWith('/mtush/reports'));
        return http.Response(jsonEncode({'metrics': metrics}), 200);
      }),
    );
  });

  testWidgets('Settings opens with the branded page header', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));

    expect(find.text('SETTINGS'), findsOneWidget);

    expect(
      tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
      const Color(0xFF1565C0),
    );
  });
}
