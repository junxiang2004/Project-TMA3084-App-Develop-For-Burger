import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:holly_biz/main.dart' as app;
import 'package:holly_biz/screens/main/account_pages.dart';
import 'package:holly_biz/screens/main/home_page.dart';
import 'package:holly_biz/screens/finance/finance_pages.dart' as finance;
import 'package:holly_biz/screens/finance/financial_dashboard_pages.dart'
    as dashboard;
import 'package:holly_biz/screens/inventory/inventory_page.dart';
import 'package:holly_biz/screens/product/product_costing_page.dart';
import 'package:holly_biz/screens/SALES/sales_pages.dart';
import 'package:holly_biz/screens/EVENT/event_pages.dart';
import 'package:holly_biz/providers/app_store.dart' as inventory;
import 'package:holly_biz/services/app_store.dart' as sales;
import 'package:holly_biz/services/business_event_service.dart';
import 'package:holly_biz/services/sales_service.dart';
import 'package:holly_biz/services/financial_entry_service.dart';
import 'package:holly_biz/services/financial_summary_service.dart';
import 'package:holly_biz/models/business_event.dart';
import 'package:holly_biz/models/product.dart';
import 'package:holly_biz/models/receipt.dart';
import 'package:holly_biz/services/home_service.dart';
import 'package:holly_biz/models/home_overview.dart';
import 'package:holly_biz/services/ai_service.dart';
import 'package:holly_biz/providers/auth_store.dart';

class _User extends Fake implements User {
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async =>
      'unit-test-token';
}

class _Credential extends Fake implements UserCredential {}

// Supply empty domain streams while exercising the real teammate pages.
class _Events extends Fake implements BusinessEventService {
  @override
  Stream<List<BusinessEvent>> getEvents() => Stream.value([]);
}

class _Sales extends Fake implements SalesService {
  @override
  Stream<List<Product>> getProducts() => Stream.value([]);
  @override
  Stream<List<Receipt>> getReceipts() => Stream.value([]);
}

class _Entries extends Fake implements FinancialEntryService {}

class _Summaries extends Fake implements FinancialSummaryService {}

class _HomeService extends HomeService {
  @override
  Stream<HomeEvent?> watchLatestEvent() => Stream.value(null);
  @override
  Stream<List<HomeEvent>> watchEvents() => Stream.value([]);
  @override
  Stream<List<Map<String, dynamic>>> watchIngredients() => Stream.value([]);
  @override
  Stream<List<Map<String, dynamic>>> watchStockBatches() => Stream.value([]);
}

class _Auth extends Fake implements FirebaseAuth {
  _Auth({this.user, this.correctPassword = 'correct-password'});

  User? user;
  final String correctPassword;
  final changes = StreamController<User?>.broadcast();
  Completer<void>? initialState;
  Completer<void>? pendingSignIn;
  FirebaseAuthException? signInError;
  Object? signOutError;
  int signInCalls = 0;
  String? receivedEmail;
  String? receivedPassword;

  @override
  User? get currentUser => user;

  @override
  Stream<User?> authStateChanges() async* {
    if (initialState != null) await initialState!.future;
    yield user;
    yield* changes.stream;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    receivedEmail = email;
    receivedPassword = password;
    if (pendingSignIn != null) await pendingSignIn!.future;
    if (signInError != null) throw signInError!;
    if (email != 'test@example.com' || password != correctPassword) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    user = _User();
    changes.add(user);
    return _Credential();
  }

  @override
  Future<void> signOut() async {
    if (signOutError != null) throw signOutError!;
    user = null;
    changes.add(null);
  }
}

Widget _testApp(_Auth auth, {AiService? aiService}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<inventory.AppStore>(
      create: (_) => inventory.AppStore(),
    ),
    ChangeNotifierProvider<sales.AppStore>(
      create: (_) => sales.AppStore(
        eventService: _Events(),
        salesService: _Sales(),
        entryService: _Entries(),
        summaryService: _Summaries(),
      ),
    ),
    ChangeNotifierProvider(create: (_) => AuthStore(auth: auth)..initialize()),
    Provider<AiService>(create: (_) => aiService ?? const AiService()),
    Provider<HomeService>(create: (_) => _HomeService()),
  ],
  child: const app.MyApp(),
);

Future<void> _openApp(
  WidgetTester tester,
  _Auth auth, {
  AiService? aiService,
}) async {
  addTearDown(auth.changes.close);
  await tester.pumpWidget(_testApp(auth, aiService: aiService));
  await tester.pumpAndSettle();
}

Future<void> _fillCredentials(
  WidgetTester tester, {
  String email = 'test@example.com',
  String password = 'correct-password',
}) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
}

Future<void> _submit(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Invalid input stays signed out and never reaches Firebase', (
    tester,
  ) async {
    final auth = _Auth();
    await _openApp(tester, auth);
    await _submit(tester);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(auth.signInCalls, 0);
    expect(find.byType(HomePage), findsNothing);

    await _fillCredentials(tester, email: 'invalid-email');
    await _submit(tester);
    expect(auth.signInCalls, 0);
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
      isFalse,
    );
  });

  testWidgets(
    'Wrong password is rejected; valid sign-in preserves navigation',
    (tester) async {
      final auth = _Auth();
      await _openApp(tester, auth);
      await _fillCredentials(tester, password: 'wrong-password');
      await _submit(tester);
      expect(find.text('Email or password is incorrect.'), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);

      await _fillCredentials(tester);
      await _submit(tester);
      expect(find.byType(HomePage), findsOneWidget);
      for (final label in ['Sales', 'Stock']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(
          label == 'Sales'
              ? find.byType(SalesPage)
              : find.byType(InventoryPage),
          findsOneWidget,
        );
      }
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      for (final label in [
        'Events',
        'Product costing',
        'Event finances',
        'Financial records',
        'Performance',
        'Compare events',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        if (label == 'Event finances') {
          expect(find.byType(finance.EventFinancesPage), findsOneWidget);
        } else if (label == 'Events') {
          expect(find.byType(EventPage), findsOneWidget);
        } else if (label == 'Product costing') {
          expect(find.byType(ProductCostingPage), findsOneWidget);
        } else if (label == 'Performance') {
          expect(
            find.byType(dashboard.FinancialDashboardPages),
            findsOneWidget,
          );
        } else {
          expect(
            find.text('No events available. Create an event first.'),
            findsOneWidget,
          );
        }
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
      }
      await tester.scrollUntilVisible(find.text('Settings'), 150);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('MYR'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('AI insights'), 150);
      await tester.tap(find.text('AI insights'));
      await tester.pumpAndSettle();
      expect(find.text('Ask about your business'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Sign out'), 150);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
      expect(
        Navigator.of(tester.element(find.byType(SignInPage))).canPop(),
        isFalse,
      );
    },
  );

  testWidgets(
    'Restored session waits for Firebase and sign-out clears private routes',
    (tester) async {
      final auth = _Auth(user: _User())..initialState = Completer<void>();
      addTearDown(auth.changes.close);
      await tester.pumpWidget(_testApp(auth));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(SignInPage), findsNothing);
      auth.initialState!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Settings'), 150);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      await auth.signOut();
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
      expect(find.byType(SettingsPage), findsNothing);
      Navigator.of(tester.element(find.byType(SignInPage)))
          .pushNamed('/settings');
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsNothing);
    },
  );

  testWidgets(
    'Pending login disables repeat submits; email trims but password does not',
    (tester) async {
      final auth = _Auth(correctPassword: 'correct-password ')
        ..pendingSignIn = Completer<void>();
      await _openApp(tester, auth);
      await _fillCredentials(
        tester,
        email: ' test@example.com ',
        password: 'correct-password ',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(find.text('Signing in...'), findsOneWidget);
      expect(auth.signInCalls, 1);
      expect(auth.receivedEmail, 'test@example.com');
      expect(auth.receivedPassword, 'correct-password ');
      auth.pendingSignIn!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    },
  );

  testWidgets('Network failure shows an error and allows retry', (
    tester,
  ) async {
    final auth = _Auth()
      ..signInError = FirebaseAuthException(code: 'network-request-failed');
    await _openApp(tester, auth);
    await _fillCredentials(tester);
    await _submit(tester);
    expect(
      find.text('Unable to connect. Check your internet connection.'),
      findsOneWidget,
    );
    expect(find.byType(HomePage), findsNothing);
    auth.signInError = null;
    await _submit(tester);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('Failed sign-out keeps the session and allows retry', (
    tester,
  ) async {
    final auth = _Auth(user: _User())
      ..signOutError = Exception('Sign-out failed');
    await _openApp(tester, auth);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sign out'), 150);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.byType(MorePage), findsOneWidget);
    expect(find.text('Could not sign out. Please try again.'), findsOneWidget);
    auth.signOutError = null;
    ScaffoldMessenger.of(tester.element(find.byType(MorePage)))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sign out'), 150);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.byType(SignInPage), findsOneWidget);
  });

  testWidgets('Navigation stays available on subpages without stacking tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _openApp(tester, _Auth(user: _User()));

    Future<void> selectTab(String label) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
    }

    expect(find.byTooltip('Back'), findsNothing);
    await selectTab('More');
    await tester.scrollUntilVisible(find.text('Settings'), 150);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(MorePage), findsOneWidget);

    await tester.scrollUntilVisible(find.text('AI insights'), 150);
    await tester.tap(find.text('AI insights'));
    await tester.pumpAndSettle();
    expect(find.text('Ask about your business'), findsOneWidget);
    await selectTab('More');
    expect(find.byType(MorePage), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(MorePage))).canPop(),
      isFalse,
    );

    await selectTab('Sales');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.byType(SalesPage), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(SalesPage))).canPop(),
      isFalse,
    );
    await selectTab('Stock');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    await selectTab('Home');
    await selectTab('Home');
    expect(find.byType(HomePage), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(HomePage))).canPop(),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  test('AI requires an event selection', () async {
    await expectLater(const AiService().analyze([]), throwsA(isA<Exception>()));
  });

  const aiJson = {
    'summary': 'The saved records show a profit.',
    'findings': <String>[],
    'recommendations': <String>[],
    'generatedAt': '2026-12-11T10:00:00Z',
    'sources': ['financialSummaries/event001'],
  };

  test(
    'Chat sends the question, history and login token, then parses sources',
    () async {
      final auth = _Auth(user: _User());
      final service = AiService(
        endpoint: 'http://localhost/ai',
        auth: auth,
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer unit-test-token');
          final body = jsonDecode(request.body);
          expect(body['message'], 'What about profit?');
          expect(body['history'], [
            {'role': 'user', 'text': 'Hello'},
            {'role': 'assistant', 'text': 'Hi'},
          ]);
          expect(body['eventIds'], ['event001']);
          expect(request.body, isNot(contains('apiKey')));
          return http.Response(jsonEncode(aiJson), 200);
        }),
      );
      final result = await service.chat(
        'What about profit?',
        history: [
          {'role': 'user', 'text': 'Hello'},
          {'role': 'assistant', 'text': 'Hi'},
        ],
        eventIds: ['event001'],
      );
      expect(result.summary, 'The saved records show a profit.');
      expect(result.sources, ['financialSummaries/event001']);
      expect(result.generatedAt, DateTime.utc(2026, 12, 11, 10));
      await auth.changes.close();
    },
  );

  test('Chat requires login and reports backend, connection and invalid output errors', () async {
    final auth = _Auth();
    var calls = 0;
    final service = AiService(
      auth: auth,
      client: MockClient((_) async {
        calls++;
        return http.Response(
          '{"error":"Your account cannot read this data."}',
          403,
        );
      }),
    );
    await expectLater(
      service.chat('Profit?'),
      throwsA(
        predicate(
          (error) => error.toString().contains('Please sign in again.'),
        ),
      ),
    );
    expect(calls, 0);
    auth.user = _User();
    await expectLater(
      service.chat('Profit?'),
      throwsA(
        predicate(
          (error) => error.toString().contains('cannot read this data'),
        ),
      ),
    );
    final invalid = AiService(
      auth: auth,
      client: MockClient(
        (_) async => http.Response('{"summary":"incomplete"}', 200),
      ),
    );
    await expectLater(
      invalid.chat('Profit?'),
      throwsA(
        predicate((error) => error.toString().contains('invalid response')),
      ),
    );
    final offline = AiService(
      auth: auth,
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    await expectLater(
      offline.chat('Profit?'),
      throwsA(
        predicate(
          (error) => error.toString().contains('Cannot reach the AI backend'),
        ),
      ),
    );
    await auth.changes.close();
  });

  Future<void> openChat(
    WidgetTester tester,
    _Auth auth,
    AiService service,
  ) async {
    await _openApp(tester, auth, aiService: service);
    Navigator.of(tester.element(find.byType(HomePage)))
        .pushNamed('/ai-insights');
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Chat sends once, displays sources, keeps follow-up context and clears on new chat',
    (tester) async {
      final auth = _Auth(user: _User());
      final pending = Completer<http.Response>();
      var calls = 0;
      final service = AiService(
        auth: auth,
        client: MockClient((request) {
          calls++;
          final body = jsonDecode(request.body);
          if (calls == 1) {
            expect(body['history'], isEmpty);
            return pending.future;
          }
          expect(body['history'], [
            {'role': 'user', 'text': 'How much profit?'},
            {'role': 'assistant', 'text': 'The saved records show a profit.'},
          ]);
          return Future.value(
            http.Response(
              jsonEncode({...aiJson, 'summary': 'Here is the explanation.'}),
              200,
            ),
          );
        }),
      );
      await openChat(tester, auth, service);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton && widget.tooltip == 'Send message',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), 'How much profit?');
      await tester.pump();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Send message',
        ),
      );
      await tester.pump();
      expect(find.text('Thinking…'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton && widget.tooltip == 'Send message',
              ),
            )
            .onPressed,
        isNull,
      );
      expect(calls, 1);
      pending.complete(http.Response(jsonEncode(aiJson), 200));
      await tester.pumpAndSettle();
      expect(find.text('The saved records show a profit.'), findsOneWidget);
      expect(find.text('Sources: financialSummaries/event001'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Why?');
      await tester.pump();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Send message',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Here is the explanation.'), findsOneWidget);
      await tester.tap(find.byTooltip('New chat'));
      await tester.pumpAndSettle();
      expect(find.text('The saved records show a profit.'), findsNothing);
      expect(find.text('What events do we have?'), findsOneWidget);
    },
  );

  testWidgets(
    'Failed chat retries the pending question without duplicating history',
    (tester) async {
      final auth = _Auth(user: _User());
      var calls = 0;
      final service = AiService(
        auth: auth,
        client: MockClient((request) async {
          calls++;
          expect(jsonDecode(request.body)['history'], isEmpty);
          return calls == 1
              ? http.Response('{"error":"Gemini quota is busy."}', 429)
              : http.Response(jsonEncode(aiJson), 200);
        }),
      );
      await openChat(tester, auth, service);
      await tester.enterText(find.byType(TextField), 'Profit?');
      await tester.pump();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Send message',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gemini quota is busy.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Gemini quota is busy.'), findsNothing);
      expect(find.text('The saved records show a profit.'), findsOneWidget);
      expect(calls, 2);
    },
  );

  testWidgets(
    'Chat stays usable on a narrow screen while the keyboard is open',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = _Auth(user: _User());
      await openChat(
        tester,
        auth,
        AiService(
          auth: auth,
          client: MockClient(
            (_) async => http.Response(jsonEncode(aiJson), 200),
          ),
        ),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Profit?');
      await tester.pump();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Send message',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('The saved records show a profit.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
