import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/inventory_models.dart';
import '../../providers/app_store.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/formatters.dart';
import '../../widgets/secondary_app_bar.dart';
import 'stock_batch_editor_page.dart';

const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kDividerGrey = Color(0xFFF3F4F6);
const Color _kTextPrimary = Color(0xFF111827);
const Color _kTextBody = Color(0xFF1F2937);
const Color _kTextMuted = Color(0xFF6B7280);
const Color _kAlertAmber = Color(0xFFC26D1F);

class IngredientBatchesPage extends StatefulWidget {
  final String ingredientId;

  const IngredientBatchesPage(this.ingredientId, {super.key});

  @override
  IngredientBatchesPageState createState() => IngredientBatchesPageState();
}

class IngredientBatchesPageState extends State<IngredientBatchesPage> {
  late String ingredientId;

  @override
  void initState() {
    super.initState();
    ingredientId = widget.ingredientId;
  }

  List<StockBatch> readBatches() {
    return context.read<AppStore>().batchesFor(ingredientId);
  }

  void editorReceiveBatch() {
    Navigator.of(context).push<StockBatch?>(
      MaterialPageRoute<StockBatch?>(
        builder: (BuildContext context) => StockBatchEditorPage(
          StockEditorMode.receive,
          ingredientId,
        ),
      ),
    );
  }

  void _openEditBatch(StockBatch batch) {
    Navigator.of(context).push<StockBatch?>(
      MaterialPageRoute<StockBatch?>(
        builder: (BuildContext context) => StockBatchEditorPage(
          StockEditorMode.update,
          ingredientId,
          batch.id,
        ),
      ),
    );
  }

  bool _isSameCalendarDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatBatchLabel(String? batchId) {
    if (batchId == null || batchId.isEmpty) return 'Batch';
    if (batchId.startsWith('Batch ')) return batchId;
    if (batchId.startsWith('#')) return 'Batch $batchId';
    return 'Batch #$batchId';
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final Ingredient? ingredient = store.ingredientById(ingredientId);
    final List<StockBatch> batches = List<StockBatch>.of(
      store.batchesFor(ingredientId),
    )..sort(
        (StockBatch a, StockBatch b) => b.receivedAt.compareTo(a.receivedAt),
      );

    final DateTime now = DateTime.now();
    final MeasurementUnit unit = ingredient?.unit ?? MeasurementUnit.pcs;

    int usableMilliUnits = 0;
    for (final StockBatch batch in batches) {
      if (!batch.expiryDate.isBefore(now) &&
          batch.remainingQuantity.milliUnits > 0) {
        usableMilliUnits += batch.remainingQuantity.milliUnits;
      }
    }

    return Scaffold(
      backgroundColor: _kBackgroundWhite,
      appBar: const SecondaryAppBar(title: 'Stock batches'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                ingredient?.name ?? ingredientId,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  color: _kTextBody,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Usable stock',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatQuantity(
                  Quantity(milliUnits: usableMilliUnits, unit: unit),
                ),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: _kTextPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 18),
              if (batches.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No stock batches recorded yet.',
                    style: TextStyle(fontSize: 13.5, color: _kTextMuted),
                  ),
                )
              else
                ...batches.map((StockBatch batch) {
                  final bool isExpired = batch.expiryDate.isBefore(now);
                  final bool isReceivedToday =
                      _isSameCalendarDay(batch.receivedAt, now);

                  final String statusLine;
                  if (isExpired) {
                    statusLine =
                        'Expired ${formatShortDate(batch.expiryDate)} · Not for sale';
                  } else if (isReceivedToday) {
                    statusLine =
                        'Received ${formatShortDate(batch.receivedAt)} · Expires ${formatShortDate(batch.expiryDate)}';
                  } else {
                    statusLine =
                        'Usable · Expires ${formatShortDate(batch.expiryDate)}';
                  }

                  return InkWell(
                    onTap: batch.id != null ? () => _openEditBatch(batch) : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: _kDividerGrey,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  _formatBatchLabel(batch.id),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w400,
                                    color: _kTextBody,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  statusLine,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: isExpired
                                        ? _kAlertAmber
                                        : _kTextMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatQuantity(batch.remainingQuantity),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: isExpired ? _kAlertAmber : _kTextBody,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 22),
              AppPrimaryButton(
                label: '+ Receive stock',
                onPressed: editorReceiveBatch,
              ),
            ],
          ),
        ),
      ),
    );
  }
}