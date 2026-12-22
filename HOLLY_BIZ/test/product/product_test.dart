// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:holly_biz/core/app_error.dart';
import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/models/inventory_models.dart';
import 'package:holly_biz/models/product_models.dart';
import 'package:holly_biz/providers/app_store.dart';
import 'package:holly_biz/repositories/inventory_repository.dart';
import 'package:holly_biz/repositories/product_repository.dart';
import 'package:holly_biz/screens/product/product_costing_page.dart';
import 'package:holly_biz/screens/product/product_editor_page.dart';
import 'package:holly_biz/services/storage_service.dart';
import 'package:holly_biz/widgets/common_widgets.dart';
import 'package:holly_biz/widgets/formatters.dart';

class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockCollectionRef extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class _MockDocumentRef extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

class _ThrowingProductRepository extends ProductRepository {
  _ThrowingProductRepository(super.storage, this.errorToThrow);

  final AppError errorToThrow;

  @override
  Future<Product> saveProduct(Product value) async => throw errorToThrow;

  @override
  Future<void> deleteProduct(String id) async => throw errorToThrow;
}

class _TestEnv {
  _TestEnv({
    required this.firestore,
    required this.storage,
    required this.store,
  });

  final FakeFirebaseFirestore firestore;
  final StorageService storage;
  final AppStore store;
}

Product _testProduct({
  String? id = 'prod_test',
  String name = 'testProduct',
  int sellingPriceCents = 1000,
  List<RecipeItem>? recipe,
  bool isActive = true,
  int version = 1,
}) {
  return Product(
    id: id,
    name: name,
    sellingPriceCents: sellingPriceCents,
    recipe:
        recipe ??
        const <RecipeItem>[
          RecipeItem(
            ingredientId: 'ing_patty',
            quantityPerProduct: Quantity(
              milliUnits: 1000,
              unit: MeasurementUnit.pcs,
            ),
          ),
          RecipeItem(
            ingredientId: 'ing_bun',
            quantityPerProduct: Quantity(
              milliUnits: 1000,
              unit: MeasurementUnit.pcs,
            ),
          ),
        ],
    isActive: isActive,
    version: version,
  );
}

Future<_TestEnv> _createEnv({
  List<Product> products = const <Product>[],
  bool includeMissingIngredients = false,
}) async {
  final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
  final DateTime now = DateTime.now();

  final List<Ingredient> ingredients = <Ingredient>[
    const Ingredient(
      id: 'ing_patty',
      name: 'Patty',
      unit: MeasurementUnit.pcs,
      isActive: true,
    ),
    const Ingredient(
      id: 'ing_bun',
      name: 'Bun',
      unit: MeasurementUnit.pcs,
      isActive: true,
    ),
    if (includeMissingIngredients) ...const <Ingredient>[
      Ingredient(
        id: 'ing_no_batch',
        name: 'Mystery',
        unit: MeasurementUnit.pcs,
        isActive: true,
      ),
      Ingredient(
        id: 'ing_null_cost',
        name: 'Sauce',
        unit: MeasurementUnit.ml,
        isActive: true,
      ),
    ],
  ];

  for (final Ingredient ing in ingredients) {
    await firestore.collection('ingredients').doc(ing.id).set(ing.toJson());
  }

  // Patty = RM 2.00 / pc (10 pcs = 2000 cents)
  // Bun   = RM 1.00 / pc (10 pcs = 1000 cents)
  final List<StockBatch> batches = <StockBatch>[
    StockBatch(
      id: 'B-101',
      ingredientId: 'ing_patty',
      receivedQuantity: const Quantity(
        milliUnits: 10000,
        unit: MeasurementUnit.pcs,
      ),
      remainingQuantity: const Quantity(
        milliUnits: 10000,
        unit: MeasurementUnit.pcs,
      ),
      purchaseCostCents: 2000,
      remainingCostCents: 2000,
      receivedAt: now.subtract(const Duration(days: 1)),
      expiryDate: now.add(const Duration(days: 10)),
      version: 1,
    ),
    StockBatch(
      id: 'B-102',
      ingredientId: 'ing_bun',
      receivedQuantity: const Quantity(
        milliUnits: 10000,
        unit: MeasurementUnit.pcs,
      ),
      remainingQuantity: const Quantity(
        milliUnits: 10000,
        unit: MeasurementUnit.pcs,
      ),
      purchaseCostCents: 1000,
      remainingCostCents: 1000,
      receivedAt: now.subtract(const Duration(days: 1)),
      expiryDate: now.add(const Duration(days: 10)),
      version: 1,
    ),
    if (includeMissingIngredients)
      StockBatch(
        id: 'B-103',
        ingredientId: 'ing_null_cost',
        receivedQuantity: const Quantity(
          milliUnits: 10000,
          unit: MeasurementUnit.ml,
        ),
        remainingQuantity: const Quantity(
          milliUnits: 10000,
          unit: MeasurementUnit.ml,
        ),
        purchaseCostCents: null,
        remainingCostCents: null,
        receivedAt: now.subtract(const Duration(days: 1)),
        expiryDate: now.add(const Duration(days: 10)),
        version: 1,
      ),
  ];

  for (final StockBatch batch in batches) {
    await firestore
        .collection('stock_batches')
        .doc(batch.id)
        .set(batch.toJson());
  }

  for (final Product product in products) {
    await firestore
        .collection('products')
        .doc(product.id)
        .set(product.toJson());
  }

  final StorageService storage = StorageService(firestore: firestore);
  await storage.initialize();

  // StorageService.initialize() auto-seeds 4 default products when the
  // Firestore `products` collection is empty. Clear them when a test expects
  // an empty initial product list.
  if (products.isEmpty) {
    for (final Product seeded in List<Product>.from(storage.products)) {
      await storage.deleteProduct(seeded.id!);
    }
  }

  final AppStore store = AppStore(
    productRepository: ProductRepository(storage),
    inventoryRepository: InventoryRepository(storage),
  );

  return _TestEnv(firestore: firestore, storage: storage, store: store);
}

Widget _wrapApp(AppStore store, Widget home) {
  return ChangeNotifierProvider<AppStore>.value(
    value: store,
    child: MaterialApp(home: home),
  );
}

Finder _ingredientField(String label) {
  final Finder fieldColumn = find
      .ancestor(of: find.text(label), matching: find.byType(Column))
      .first;
  return find.descendant(
    of: fieldColumn,
    matching: find.byType(AppOutlinedTextField),
  );
}

Finder _metricRow(String label) {
  return find.ancestor(
    of: find.text(label),
    matching: find.byType(AppMetricRow),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  group('Product - Unit Tests (FR-03 & FR-04)', () {
    // TC-06 (FR-03)
    test('TC-06: Test the add product function (valid)', () async {
      final _TestEnv env = await _createEnv();

      final Product saved = await env.store.saveProduct(
        _testProduct(id: null, name: 'testProduct', sellingPriceCents: 1000),
      );

      expect(saved.id, isNotNull);
      expect(saved.id!.isNotEmpty, isTrue);
      expect(saved.name, equals('testProduct'));
      expect(saved.sellingPriceCents, equals(1000));
      expect(saved.recipe.length, equals(2));
      expect(saved.version, equals(2));
      expect(env.store.products.length, equals(1));

      final DocumentSnapshot<Map<String, dynamic>> doc = await env.firestore
          .collection('products')
          .doc(saved.id)
          .get();
      expect(doc.exists, isTrue);
    });

    // TC-07 (FR-03)
    test('TC-07: Check the product price calculation', () async {
      final _TestEnv env = await _createEnv(
        products: <Product>[_testProduct()],
      );

      final ProductCostResult result = env.store.costFor('prod_test');

      expect(result.costCents, equals(300));
      expect(formatMoney(result.costCents!), equals('RM 3.00'));
      expect(result.missingIngredientIds, isEmpty);
    });

    // TC-08 (FR-04)
    test('TC-08: Check the profit calculation (valid)', () async {
      final _TestEnv env = await _createEnv(
        products: <Product>[_testProduct(sellingPriceCents: 1000)],
      );

      final ProductCostResult result = env.store.costFor('prod_test');

      expect(result.costCents, equals(300));
      expect(result.unitProfitCents, equals(700));
      expect(formatMoney(result.unitProfitCents!), equals('RM 7.00'));
      expect(result.marginPercent, closeTo(70.0, 0.001));
    });

    // TC-28 (FR-04)
    test('TC-28: Check the profit calculation (boundary - loss)', () async {
      final _TestEnv env = await _createEnv(
        products: <Product>[_testProduct(sellingPriceCents: 200)],
      );

      final ProductCostResult result = env.store.costFor('prod_test');

      expect(result.costCents, equals(300));
      expect(result.unitProfitCents, equals(-100));
      expect(formatMoney(result.unitProfitCents!), equals('-RM 1.00'));
      expect(result.marginPercent, closeTo(-50.0, 0.001));
    });

    // TC-38 (FR-03)
    test(
      'TC-38: Ingredient missing stock batch / cost data (invalid)',
      () async {
        final Product noBatchProduct = _testProduct(
          id: 'prod_no_batch',
          name: 'NoBatchBurger',
          recipe: const <RecipeItem>[
            RecipeItem(
              ingredientId: 'ing_patty',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_no_batch',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
          ],
        );
        final Product nullCostProduct = _testProduct(
          id: 'prod_null_cost',
          name: 'NullCostBurger',
          recipe: const <RecipeItem>[
            RecipeItem(
              ingredientId: 'ing_null_cost',
              quantityPerProduct: Quantity(
                milliUnits: 10000,
                unit: MeasurementUnit.ml,
              ),
            ),
          ],
        );

        final _TestEnv env = await _createEnv(
          products: <Product>[noBatchProduct, nullCostProduct],
          includeMissingIngredients: true,
        );

        final ProductCostResult resNoBatch = env.store.costFor('prod_no_batch');
        expect(resNoBatch.costCents, isNull);
        expect(resNoBatch.unitProfitCents, isNull);
        expect(resNoBatch.marginPercent, isNull);
        expect(
          resNoBatch.missingIngredientIds,
          equals(<String>['ing_no_batch']),
        );

        final ProductCostResult resNullCost = env.store.costFor(
          'prod_null_cost',
        );
        expect(resNullCost.costCents, isNull);
        expect(resNullCost.unitProfitCents, isNull);
        expect(resNullCost.marginPercent, isNull);
        expect(
          resNullCost.missingIngredientIds,
          equals(<String>['ing_null_cost']),
        );
      },
    );

    // TC-42 (FR-03)
    test('TC-42: Delete product with empty ID (invalid)', () async {
      final StorageService storage = StorageService();
      final int initialCount = storage.products.length;

      await expectLater(
        () => storage.deleteProduct(''),
        throwsA(
          isA<AppError>()
              .having((AppError e) => e.code, 'code', 'missing-id')
              .having((AppError e) => e.retryable, 'retryable', false),
        ),
      );

      await expectLater(
        () => storage.deleteProduct('   '),
        throwsA(
          isA<AppError>().having((AppError e) => e.code, 'code', 'missing-id'),
        ),
      );

      expect(storage.products.length, equals(initialCount));
    });

    // TC-43 (FR-03, Unit part)
    test(
      'TC-43 (Unit): Save/delete product when Firestore fails (error)',
      () async {
        final _MockFirestore mockFirestore = _MockFirestore();
        final _MockCollectionRef mockCollection = _MockCollectionRef();
        final _MockDocumentRef mockDoc = _MockDocumentRef();

        when(() => mockFirestore.collection('products'))
            .thenReturn(mockCollection);
        when(() => mockCollection.doc(any())).thenReturn(mockDoc);
        when(() => mockDoc.set(any())).thenAnswer((_) async {});

        final StorageService storage = StorageService(firestore: mockFirestore);
        await storage.upsertProduct(_testProduct(id: 'prod_existing'));
        expect(storage.products.length, equals(1));

        final FirebaseException firebaseError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message: 'Firestore unavailable',
        );
        when(() => mockDoc.set(any()))
            .thenAnswer((_) async => throw firebaseError);
        when(() => mockDoc.delete())
            .thenAnswer((_) async => throw firebaseError);

        await expectLater(
          () => storage.upsertProduct(
            _testProduct(id: 'prod_fail', name: 'FailBurger'),
          ),
          throwsA(
            isA<AppError>()
                .having((AppError e) => e.code, 'code', 'unavailable')
                .having((AppError e) => e.retryable, 'retryable', true)
                .having(
                  (AppError e) => e.message,
                  'message',
                  'Firestore unavailable',
                ),
          ),
        );
        expect(storage.products.length, equals(1));

        await expectLater(
          () => storage.deleteProduct('prod_existing'),
          throwsA(
            isA<AppError>()
                .having((AppError e) => e.code, 'code', 'unavailable')
                .having((AppError e) => e.retryable, 'retryable', true),
          ),
        );
        expect(storage.products.length, equals(1));
      },
    );
  });

  group('Product - Widget Tests (FR-03 & FR-04)', () {
    // TC-09 (FR-04)
    testWidgets('TC-09: Check the profit calculation', (
      WidgetTester tester,
    ) async {
      final _TestEnv env = await _createEnv(
        products: <Product>[_testProduct(sellingPriceCents: 1000)],
      );

      await tester.pumpWidget(
        _wrapApp(env.store, const ProductCostingPage('prod_test')),
      );
      await tester.pumpAndSettle();

      expect(find.text('testProduct'), findsOneWidget);
      expect(find.text('RM 3.00'), findsOneWidget);
      expect(find.text('RM 10.00'), findsOneWidget);
      expect(
        find.descendant(
          of: _metricRow('Gross profit per product'),
          matching: find.text('RM 7.00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _metricRow('Gross margin'),
          matching: find.text('70.0%'),
        ),
        findsOneWidget,
      );
    });

    // TC-19 (FR-03)
    testWidgets('TC-19: Check the new product is being shown properly', (
      WidgetTester tester,
    ) async {
      final _TestEnv env = await _createEnv(
        products: <Product>[_testProduct()],
      );

      await tester.pumpWidget(
        _wrapApp(env.store, const ProductCostingPage('prod_test')),
      );
      await tester.pumpAndSettle();

      expect(find.text('testProduct'), findsOneWidget);
      expect(find.text('Patty · 1 pc'), findsOneWidget);
      expect(find.text('Bun · 1 pc'), findsOneWidget);
      expect(find.text('RM 10.00'), findsOneWidget);
    });

    // TC-26 (FR-03)
    testWidgets('TC-26: Test the add product function (invalid - null price)', (
      WidgetTester tester,
    ) async {
      final _TestEnv env = await _createEnv();

      await tester.pumpWidget(_wrapApp(env.store, const ProductEditorPage()));
      await tester.pumpAndSettle();

      final Finder fields = find.byType(AppOutlinedTextField);
      await tester.enterText(fields.at(0), 'testProduct');
      await tester.enterText(fields.at(1), '');
      await tester.enterText(_ingredientField('Patty (pcs)'), '1');
      await tester.enterText(_ingredientField('Bun (pcs)'), '1');

      await _tapVisible(tester, find.text('Save recipe'));

      expect(find.text('Please enter a valid selling price.'), findsOneWidget);
      expect(env.store.products, isEmpty);
    });

    // TC-27 (FR-03)
    testWidgets(
      'TC-27: Test the add product function (boundary - negative price)',
      (WidgetTester tester) async {
        final _TestEnv env = await _createEnv();

        await tester.pumpWidget(_wrapApp(env.store, const ProductEditorPage()));
        await tester.pumpAndSettle();

        final Finder fields = find.byType(AppOutlinedTextField);
        await tester.enterText(fields.at(0), 'testProduct');
        // Input formatter rejects '-', leaving the selling price field empty.
        await tester.enterText(fields.at(1), '-1');
        await tester.enterText(_ingredientField('Patty (pcs)'), '1');
        await tester.enterText(_ingredientField('Bun (pcs)'), '1');

        await _tapVisible(tester, find.text('Save recipe'));

        expect(
          find.text('Please enter a valid selling price.'),
          findsOneWidget,
        );
        expect(env.store.products, isEmpty);
      },
    );

    // TC-29 (FR-04 - Widget)
    testWidgets(
      'TC-29: Check the profit calculation (invalid - empty recipe)',
      (WidgetTester tester) async {
        final _TestEnv env = await _createEnv();

        await tester.pumpWidget(_wrapApp(env.store, const ProductEditorPage()));
        await tester.pumpAndSettle();

        final Finder fields = find.byType(AppOutlinedTextField);
        await tester.enterText(fields.at(0), 'testProduct');
        await tester.enterText(fields.at(1), '10');

        // Empty recipe preview should show '—' rather than RM 0.00.
        expect(find.text('—'), findsOneWidget);
        expect(find.text('RM 0.00'), findsNothing);

        await _tapVisible(tester, find.text('Save recipe'));

        expect(
          find.text('Please enter at least one ingredient quantity.'),
          findsOneWidget,
        );
        expect(env.store.products, isEmpty);
      },
    );

    // TC-37 (FR-03)
    testWidgets('TC-37: Add product with empty name (invalid)', (
      WidgetTester tester,
    ) async {
      final _TestEnv env = await _createEnv();

      await tester.pumpWidget(_wrapApp(env.store, const ProductEditorPage()));
      await tester.pumpAndSettle();

      final Finder fields = find.byType(AppOutlinedTextField);
      await tester.enterText(fields.at(0), '');
      await tester.enterText(fields.at(1), '10');
      await tester.enterText(_ingredientField('Patty (pcs)'), '1');
      await tester.enterText(_ingredientField('Bun (pcs)'), '1');

      await _tapVisible(tester, find.text('Save recipe'));

      expect(find.text('Please enter a product name.'), findsOneWidget);
      expect(env.store.products, isEmpty);
    });

    // TC-40 (FR-03)
    testWidgets('TC-40: Delete product via dialog (valid)', (
      WidgetTester tester,
    ) async {
      final _TestEnv env = await _createEnv(
        products: <Product>[
          _testProduct(id: 'prod_test', name: 'testProduct'),
          _testProduct(id: 'prod_keep', name: 'Keep Burger'),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(env.store, const ProductCostingPage('prod_test')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete product'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(CheckboxListTile, 'testProduct'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Delete (1)'), findsOneWidget);
      await tester.tap(find.text('Delete (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Deleted 1 product(s).'), findsOneWidget);
      expect(env.store.productById('prod_test'), isNull);
      expect(env.store.productById('prod_keep'), isNotNull);
      expect(find.text('testProduct'), findsNothing);
      expect(find.text('Keep Burger'), findsOneWidget);

      final DocumentSnapshot<Map<String, dynamic>> doc = await env.firestore
          .collection('products')
          .doc('prod_test')
          .get();
      expect(doc.exists, isFalse);
    });

    // TC-41 (FR-03)
    testWidgets('TC-41: Cancel delete / empty list delete (boundary)', (
      WidgetTester tester,
    ) async {
      // (a) Cancel delete keeps product intact.
      final _TestEnv env = await _createEnv(
        products: <Product>[_testProduct()],
      );

      await tester.pumpWidget(
        _wrapApp(env.store, const ProductCostingPage('prod_test')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete product'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(CheckboxListTile, 'testProduct'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(env.store.productById('prod_test'), isNotNull);
      final DocumentSnapshot<Map<String, dynamic>> doc = await env.firestore
          .collection('products')
          .doc('prod_test')
          .get();
      expect(doc.exists, isTrue);

      // (b) Trigger _deleteProduct() guard when list becomes empty before tap.
      env.store.products = <Product>[];
      await tester.tap(find.text('Delete product'));
      await tester.pumpAndSettle();

      expect(find.text('No products to delete.'), findsOneWidget);

      // Empty-state page hides 'Delete product' and shows '+ Add product'.
      await tester.pumpWidget(_wrapApp(env.store, const ProductCostingPage()));
      await tester.pumpAndSettle();

      expect(find.text('No products available.'), findsOneWidget);
      expect(find.text('Delete product'), findsNothing);
      expect(find.text('+ Add product'), findsOneWidget);
    });

    // TC-43 (FR-03, Widget part)
    testWidgets(
      'TC-43 (Widget): UI shows error SnackBar without crash on save/delete failure',
      (WidgetTester tester) async {
        final _TestEnv env = await _createEnv(
          products: <Product>[_testProduct()],
        );
        const AppError failure = AppError(
          code: 'unavailable',
          message: 'Network error. Please retry.',
          retryable: true,
        );
        final AppStore failingStore = AppStore(
          productRepository: _ThrowingProductRepository(env.storage, failure),
          inventoryRepository: InventoryRepository(env.storage),
        );

        // Save failure on ProductEditorPage.
        await tester.pumpWidget(
          _wrapApp(failingStore, const ProductEditorPage()),
        );
        await tester.pumpAndSettle();

        final Finder fields = find.byType(AppOutlinedTextField);
        await tester.enterText(fields.at(0), 'FailBurger');
        await tester.enterText(fields.at(1), '10');
        await tester.enterText(_ingredientField('Patty (pcs)'), '1');

        await _tapVisible(tester, find.text('Save recipe'));

        expect(find.text('Network error. Please retry.'), findsOneWidget);
        expect(find.byType(ProductEditorPage), findsOneWidget);

        // Delete failure on ProductCostingPage.
        await tester.pumpWidget(
          _wrapApp(failingStore, const ProductCostingPage('prod_test')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Delete product'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(CheckboxListTile, 'testProduct'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete (1)'));
        await tester.pumpAndSettle();

        expect(find.text('Network error. Please retry.'), findsOneWidget);
        expect(find.text('testProduct'), findsOneWidget);
      },
    );

    // TC-44 (FR-04)
    testWidgets('TC-44: Zero selling price rejected (boundary/invalid)', (
      WidgetTester tester,
    ) async {
      final _TestEnv env = await _createEnv();

      await tester.pumpWidget(_wrapApp(env.store, const ProductEditorPage()));
      await tester.pumpAndSettle();

      final Finder fields = find.byType(AppOutlinedTextField);
      await tester.enterText(fields.at(0), 'testProduct');
      await tester.enterText(fields.at(1), '0');
      await tester.enterText(_ingredientField('Patty (pcs)'), '1');
      await tester.enterText(_ingredientField('Bun (pcs)'), '1');

      await _tapVisible(tester, find.text('Save recipe'));

      expect(find.text('Please enter a valid selling price.'), findsOneWidget);
      expect(env.store.products, isEmpty);
    });

    // TC-45 (FR-04)
    testWidgets('TC-45: Profit estimation with missing COGS (invalid)', (
      WidgetTester tester,
    ) async {
      final Product missingCostProduct = _testProduct(
        id: 'prod_missing',
        name: 'MissingCostBurger',
        sellingPriceCents: 1000,
        recipe: const <RecipeItem>[
          RecipeItem(
            ingredientId: 'ing_patty',
            quantityPerProduct: Quantity(
              milliUnits: 1000,
              unit: MeasurementUnit.pcs,
            ),
          ),
          RecipeItem(
            ingredientId: 'ing_no_batch',
            quantityPerProduct: Quantity(
              milliUnits: 1000,
              unit: MeasurementUnit.pcs,
            ),
          ),
        ],
      );
      final _TestEnv env = await _createEnv(
        products: <Product>[missingCostProduct],
        includeMissingIngredients: true,
      );

      await tester.pumpWidget(
        _wrapApp(env.store, const ProductCostingPage('prod_missing')),
      );
      await tester.pumpAndSettle();

      expect(find.text('RM 2.00'), findsOneWidget);
      expect(find.text('RM 10.00'), findsOneWidget);
      expect(
        find.descendant(
          of: _metricRow('Gross profit per product'),
          matching: find.text('—'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _metricRow('Gross margin'),
          matching: find.text('—'),
        ),
        findsOneWidget,
      );
      // 1 missing recipe line + 1 total cost + 1 gross profit + 1 gross margin
      expect(find.text('—'), findsNWidgets(4));
      expect(find.textContaining('%'), findsNothing);
    });
  });

  group('Product - Integration Flows (FR-03)', () {
    // TC-34 (FR-03)
    testWidgets(
      'TC-34: Add product from /more -> /product-costing and retrieve it',
      (WidgetTester tester) async {
        final _TestEnv env = await _createEnv();

        await tester.pumpWidget(
          ChangeNotifierProvider<AppStore>.value(
            value: env.store,
            child: MaterialApp(
              initialRoute: '/more',
              routes: <String, WidgetBuilder>{
                '/more': (BuildContext context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () =>
                          Navigator.of(context).pushNamed('/product-costing'),
                      child: const Text('Product costing'),
                    ),
                  ),
                ),
                '/product-costing': (_) => const ProductCostingPage(),
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Product costing'));
        await tester.pumpAndSettle();

        await _tapVisible(tester, find.text('+ Add product'));

        final Finder fields = find.byType(AppOutlinedTextField);
        await tester.enterText(fields.at(0), 'testProduct');
        await tester.enterText(fields.at(1), '10');
        await tester.enterText(_ingredientField('Patty (pcs)'), '1');
        await tester.enterText(_ingredientField('Bun (pcs)'), '1');

        await _tapVisible(tester, find.text('Save recipe'));

        expect(find.text('testProduct'), findsOneWidget);
        expect(find.text('RM 3.00'), findsOneWidget);
        expect(find.text('RM 10.00'), findsOneWidget);
        expect(find.text('RM 7.00'), findsOneWidget);
        expect(find.text('70.0%'), findsOneWidget);

        final QuerySnapshot<Map<String, dynamic>> snap = await env.firestore
            .collection('products')
            .where('name', isEqualTo: 'testProduct')
            .get();
        expect(snap.docs.length, equals(1));
      },
    );

    // TC-39 (FR-03)
    testWidgets('TC-39: Edit and update existing product', (
      WidgetTester tester,
    ) async {
      final _TestEnv env = await _createEnv(
        products: <Product>[_testProduct(sellingPriceCents: 1000, version: 1)],
      );

      await tester.pumpWidget(
        _wrapApp(env.store, const ProductCostingPage('prod_test')),
      );
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.text('Edit recipe'));

      final Finder fields = find.byType(AppOutlinedTextField);
      await tester.enterText(fields.at(1), '12');

      await _tapVisible(tester, find.text('Save recipe'));

      expect(find.text('RM 12.00'), findsOneWidget);
      expect(
        find.descendant(
          of: _metricRow('Gross profit per product'),
          matching: find.text('RM 9.00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _metricRow('Gross margin'),
          matching: find.text('75.0%'),
        ),
        findsOneWidget,
      );

      final Product? updated = env.store.productById('prod_test');
      expect(updated, isNotNull);
      expect(updated!.sellingPriceCents, equals(1200));
      expect(updated.version, equals(2));

      final DocumentSnapshot<Map<String, dynamic>> doc = await env.firestore
          .collection('products')
          .doc('prod_test')
          .get();
      expect(doc.data()?['sellingPriceCents'], equals(1200));
      expect(doc.data()?['version'], equals(2));
    });
  });
}
