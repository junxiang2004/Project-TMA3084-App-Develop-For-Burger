# Tang repair: Sales, Inventory and Financial Summary

Open this HOLLY_BIZ directory as the Flutter project. Only tang_repair is changed.
Teammates' original directories are not modified or merged here.
This copy combines the inventory-aware repair with Tang's sales summary changes.
Its local Firebase options are copied from Tang and point to the personal test
project tetet-3e47e. The current options support Web only; use Chrome to run it.
The merge does not upload any products, stock, receipts or fixture data.

## Structure and UML names

```text
lib/
  main.dart
  firebase_option.dart
  models/
    app_error.dart        # AppError
    enums.dart            # MeasurementUnit, ReceiptStatus, EventStatus
    inventory_models.dart # Quantity, Ingredient, StockBatch
    product.dart          # Product, RecipeItem
    sale_item.dart        # SaleItem, including expectedProductVersion
    receipt.dart          # Receipt, ReceiptLine, StockAllocation
    business_event.dart   # BusinessEvent
    financial_entry.dart  # Existing FinancialEntry model from Tang
    financial_summary.dart
  services/
    app_store.dart
    sales_service.dart
    business_event_service.dart
    financial_entry_service.dart
    financial_summary_service.dart
  screens/
    SALES/sales_pages.dart
    EVENT/event_pages.dart
  shared/
    common_ui.dart
```

The domain class/field names follow Compact UML sheets 2-3. Pages keep the UML
entry points AppStore.recordSale(eventId, items, requestId), undoSale(receiptId),
and closeEvent(eventId). AppStore owns UI state and delegates persistence to the
existing services. Enum names have one source. SalesService.undoReceipt is an
internal persistence method called by AppStore.undoSale.

Screen folders retain SALES/EVENT feature names because team FR numbering still
needs confirmation. The main navigation is retained; no sign-in, Inventory,
Product or Finance screens are copied here.

## Functions and behavior

| Function / data | Purpose |
| --- | --- |
| SalesService.recordSale | Validate the open event and its Malaysia calendar dates, active products, expected product versions, quoted prices, recipes, ingredient units and usable stock. |
| Receipt.requestId / requestHash | Identify one request and its canonical SHA-256 content hash. Retry returns the saved receipt without another deduction; changed content is rejected. Legacy timestamp IDs remain readable and discoverable. |
| ReceiptLine.allocations / StockAllocation | Preserve original batch IDs, ingredients, quantities and allocated costs for each product line. Names, selling prices and line costs remain historical snapshots. |
| SalesService.undoReceipt | Verify the event remains Open, restore original quantities/costs, subtract the receipt from its financial summary and mark it voided in one transaction. Already voided receipts return without another update. |
| BusinessEventService.addEvent | Create the event and its five-field zero financial summary together. A create retry preserves existing totals. |
| FinancialSummaryService.ensureSummary | Initialize missing summaries for older events from active receipt snapshots, excluding voided receipts. |
| FinancialSummaryService.updateSales | Add or subtract receipt revenue, actual allocated batch cost and one receipt. Preserve additional income and operating expenses. Called before any stock writes so all reads precede writes. |
| BusinessEventService.closeEvent | Set Closed and closedAt atomically. Closing again preserves the first closedAt. Closed events reject new sales and receipt undo. Details remain editable under the agreed client rule. |
| Sales form | Filter inactive products; remove deleted/inactive selections with a notice; require confirmation after selected products' versions or prices change. |
| AppStore | Listen to events, products and receipts, delegate save operations, update shared state and notify pages. The old fixed product-cost stream is removed. |

### Stock allocation and costing

- Use the earliest-expiring usable batch first, with receivedAt and document ID as
  deterministic tie breakers. Expired batches, empty batches and future receipts
  of stock cannot satisfy an order. The expiry calendar day remains usable until
  its end in Asia/Kuala_Lumpur; align the inventory UI to this rule during integration.
- Quantity uses the team's milliUnits: 1000 means one g, ml or piece. Recipe,
  ingredient and batch units must agree; no implicit unit conversions are made.
- All product lines share one working balance per batch. An ingredient used by
  several products cannot be allocated multiple times from the same remaining stock.
- Cost comes from remainingCostCents / remainingQuantity, not product.costPriceCents.
  Allocate integer cents proportionally with half-up rounding. Exhausting a batch
  consumes all remaining cents, so no cents disappear or become negative.
- Only consumed batches need known costs. Unknown cost on a required batch blocks
  the entire order. No zero-cost fallback is invented.
- Candidate queries discover batch IDs. Every candidate, product, ingredient,
  receipt, summary and event used for saving is read inside the transaction before
  any writes. Stock quantities/costs/versions, the receipt, financial summary and
  event sales marker are committed together. Query membership is not a transactional range lock; adding
  stock concurrently may require a retry. Full multi-device behavior is outside
  the client's current single-user scope.
- Product and batch version checks use the same field names as the team models.
  Each touched batch increments version once per sale or undo.
- Undo uses saved allocations even after product recipes/prices change. Missing or
  mismatched original batches prevent the whole undo; expired restored stock stays
  in its original expired batch and cannot be sold. Legacy receipts without valid
  allocations can be viewed but automatic stock undo is blocked.
- New sales and stock undo use online Firestore transactions. This is not a daily
  upload queue or an offline sales implementation.

## Existing Firebase data contract

No example catalogue or stock is uploaded at startup. Collections used:

| Path | Important data |
| --- | --- |
| products/{id} | name, sellingPriceCents, isActive, version, recipe[] |
| ingredients/{id} | name, unit, isActive, optional lowStockThreshold |
| stock_batches/{id} | ingredientId, receivedQuantity, remainingQuantity, purchaseCostCents, remainingCostCents, receivedAt, expiryDate, version |
| events/{id} | name, location, startDate, endDate, status, closedAt, hasReceipts |
| receipts/{id} | eventId, requestId, requestHash, soldAt, status, voidedAt, items[] with allocations[] |
| financialSummaries/{eventId} | salesRevenueCents, cogsCents, receiptCount, additionalIncomeCents, operatingExpenseCents |

Stock quantity maps are {milliUnits, unit}. Inventory dates accept the team's ISO
strings as well as Firestore Timestamp values. ISO times without offsets are
interpreted as Malaysia time. New receipt timestamps remain Firestore Timestamp.
Only remainingQuantity, remainingCostCents and version are updated on stock batches;
received quantity, original purchase cost and dates are preserved.

Event deletion retains checks for receipts, events/{id}/entries, nonzero or
incomplete financial summaries and the hasReceipts marker. An empty event and its
five-field zero summary are deleted together. The previously discussed Finance
insertion/deletion race is deferred under the client's single-user scope.

Amounts in summaries are integer sen. Selling two products at 1200 sen each adds
2400 to salesRevenueCents and 1 to receiptCount. cogsCents adds the receipt's actual
batch allocations, not products.costPriceCents. Old receipts without allocations
can contribute to historical totals, but automatic stock undo remains blocked.
The current simple P001 test product needs a valid recipe, matching ingredients
and usable stock_batches before this inventory-aware version can sell it.

## Integration deferred

- Sii's current Product copy keeps edits in memory. Product/recipe data must be
  persisted to the shared products collection by the Product module for live use.
- Khiew's Inventory copy needs a refresh/listener to display stock changed by Sales.
- Ling reads valid receipt snapshots for Finance/Dashboard/Report aggregation;
  voided receipts are excluded and lineCostCents is already the entire line cost.
  Financial summaries are now saved automatically. Finance entry summary changes,
  profit/dashboard UI and fixes in Ling's newer copy are not merged in this pass.
- Shared authentication, deployed Firestore Rules, team navigation, final naming
  imports and other modules are not merged or deployed by this change.
- This standalone copy still requires authentication if the project's Rules require
  it. Tests and a successful build do not establish production access permissions.
- Firebase options stay local: both lib/firebase_option.dart and lib/firebase_options.dart
  are ignored. The CI workflow is copied from Tang and generates
  lib/firebase_option.dart from the FIREBASE_OPTIONS_DART secret. CI uses that
  secret's project configuration, which can differ from the local test options.

## Files changed in this implementation pass

New files:

- lib/models/app_error.dart
- lib/models/enums.dart
- lib/models/inventory_models.dart
- lib/models/financial_entry.dart
- lib/models/financial_summary.dart
- lib/services/financial_entry_service.dart
- lib/services/financial_summary_service.dart
- test/sales_inventory_test.dart

Modified files:

- lib/models/product.dart
- lib/models/sale_item.dart
- lib/models/receipt.dart
- lib/models/business_event.dart
- lib/services/sales_service.dart
- lib/services/business_event_service.dart
- lib/services/app_store.dart
- lib/screens/SALES/sales_pages.dart
- lib/screens/EVENT/event_pages.dart
- test/widget_test.dart
- pubspec.yaml (crypto for requestHash)
- pubspec.lock
- README.md
- lib/firebase_option.dart (local test configuration, ignored by Git)
- ../.github/workflows/ci.yml

main.dart, shared/common_ui.dart and the native platform source files are not
changed by this merge. Flutter also generates local dependency and build caches
when checks run.

## Validation

```sh
flutter pub get
flutter analyze
flutter test
flutter build web
```

49 tests cover existing behavior, inventory allocations/costs, atomic rejection,
shared ingredients, fractional quantities, expiry rules, request retries, exact
undo, old receipts, event closing, zero summary initialization, summary updates,
per-event totals, Finance field preservation and Sales/Event widget interactions.
All Firestore tests use in-memory fake data. They do not write the live database
or prove deployed Rules, network failure recovery or real backend contention.
