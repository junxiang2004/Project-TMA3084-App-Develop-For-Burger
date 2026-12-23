import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_error.dart';
import '../../models/enums.dart';
import '../../models/inventory_models.dart';
import '../../providers/app_store.dart';
import '../../widgets/formatters.dart';
import '../../widgets/secondary_app_bar.dart';
import 'stock_batch_editor_page.dart';

const Color _kPrimaryGreen = Color(0xFF23533A);
const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kDividerGrey = Color(0xFFF3F4F6);
const Color _kTextPrimary = Color(0xFF111827);
const Color _kTextBody = Color(0xFF1F2937);
const Color _kTextMuted = Color(0xFF6B7280);
const Color _kAlertAmber = Color(0xFFC26D1F);
const Color _kDangerRed = Color(0xFFB91C1C);

class IngredientBatchesPage extends StatefulWidget {
  final String ingredientId;

  const IngredientBatchesPage(this.ingredientId, {super.key});

  @override
  IngredientBatchesPageState createState() => IngredientBatchesPageState();
}

class IngredientBatchesPageState extends State<IngredientBatchesPage> {
  late String ingredientId;
  bool _isDeleting = false;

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
        builder: (BuildContext context) =>
            StockBatchEditorPage(StockEditorMode.receive, ingredientId),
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

  Future<void> _confirmAndDeleteBatch(StockBatch batch) async {
    final String? batchId = batch.id;
    if (batchId == null || _isDeleting) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: _kBackgroundWhite,
          title: const Text('Delete batch'),
          content: Text(
            'Delete ${_formatBatchLabel(batchId)}? This cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: _kDangerRed),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await context.read<AppStore>().deleteStockBatch(batchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted ${_formatBatchLabel(batchId)}.')),
      );
    } on AppError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to delete batch: $e')));
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  Future<void> _confirmAndDeleteIngredient(Ingredient? ingredient) async {
    final String name = ingredient?.name ?? ingredientId;
    if (_isDeleting) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: _kBackgroundWhite,
          title: const Text('Delete ingredient'),
          content: Text(
            'Delete "$name" and all of its stock batches? This cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: _kDangerRed),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await context.read<AppStore>().deleteIngredient(ingredientId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AppError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete ingredient: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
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
    final List<StockBatch> batches =
        List<StockBatch>.of(store.batchesFor(ingredientId))..sort(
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
                  final bool isReceivedToday = _isSameCalendarDay(
                    batch.receivedAt,
                    now,
                  );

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
                    onTap: batch.id != null
                        ? () => _openEditBatch(batch)
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: _kDividerGrey, width: 1),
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
                          if (batch.id != null) ...<Widget>[
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: 'Delete batch',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: _isDeleting
                                  ? null
                                  : () => _confirmAndDeleteBatch(batch),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: _kDangerRed,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 22),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: <Widget>[
                  ElevatedButton(
                    onPressed: editorReceiveBatch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kPrimaryGreen,
                      foregroundColor: _kBackgroundWhite,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      '+ Receive stock',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isDeleting
                        ? null
                        : () => _confirmAndDeleteIngredient(ingredient),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kDangerRed,
                      foregroundColor: _kBackgroundWhite,
                      disabledBackgroundColor: _kDangerRed.withValues(
                        alpha: 0.4,
                      ),
                      disabledForegroundColor: _kBackgroundWhite,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text(
                      'Delete ingredient',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
