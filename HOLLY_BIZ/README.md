# Tang repair - before Product/Inventory integration

This is a source copy restored from the changes made during the inventory pass.
It represents the repaired Sales/Event implementation before the Product recipe,
stock allocation and exact batch-cost integration was added. It is not an archived
byte-for-byte snapshot. The current tang_repair version is kept separately.

Open this HOLLY_BIZ folder as the Flutter project.

```text
lib/
  main.dart
  firebase_option.dart
  models/
    product.dart
    sale_item.dart
    receipt.dart          # Receipt, ReceiptLine, ReceiptStatus
    business_event.dart   # BusinessEvent, EventStatus
  services/
    app_store.dart
    sales_service.dart
    business_event_service.dart
  screens/
    SALES/sales_pages.dart
    EVENT/event_pages.dart
  shared/
    common_ui.dart
```

One AppStore is provided through Provider. Screens call AppStore; services read
and save Firestore records. There is no main_share.dart or global AppStore.

Retained repairs:

- Stable sale request IDs, deterministic receipt IDs and transaction validation.
- Event/date, product availability, quoted price and missing-cost checks.
- Historical product names, prices and total line costs in receipts.
- Repeated undo preserves its original timestamp. Closed or missing events block
  receipt undo in the service; rejected operations leave the receipt unchanged.
- Event creation retries reuse their request ID. Date ranges are validated and
  editing event details preserves stored status and closedAt.
- Events with receipts, Finance entries, summaries or a sales marker cannot be deleted.
- Loading/error handling, submit guards and a read-only startup without demo seeding.

Pre-integration behavior:

- Products use id, name, sellingPriceCents and isActive; costing reads costPriceCents.
- Collections are products, events and receipts. This copy does not access ingredients
  or stock_batches, deduct/restore stock, read recipes or save stock allocations.
- There is no requestHash, expectedProductVersion, closeEvent button, or new catalogue
  filtering/cart cleanup. These were introduced during the later inventory pass.
- Sales form selections can therefore still include inactive products until submission;
  the service rejects unavailable products. The original catalogue UI limitation remains.
- Existing Open/Closed states are read from Firebase. No automatic closing by end date
  or close-event action is included. Finance and Dashboard integration is deferred.
- Standalone Firebase access still depends on authentication and deployed Rules.

Firebase configuration is local-only and ignored by Git. Supply
`lib/firebase_option.dart` locally; GitHub Actions generates that path using the
existing `FIREBASE_OPTIONS_DART` repository secret. Do not commit either the
singular `firebase_option.dart` or plural `firebase_options.dart` configuration.

This directory contains project source and platform source, without a .git folder
or a copied build/dependency cache. Restore dependencies locally before running:

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

The restored pre-integration suite contains 19 tests using in-memory Firestore;
it does not write production records or verify deployed Rules/backend contention.
