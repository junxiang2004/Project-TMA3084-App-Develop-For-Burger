import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_error.dart';
import '../../models/enums.dart';
import '../../models/inventory_models.dart';
import '../../providers/app_store.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/formatters.dart';
import '../../widgets/secondary_app_bar.dart';

const Color _kPrimaryGreen = Color(0xFF23533A);
const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kBorderGrey = Color(0xFFE5E7EB);
const Color _kDisabledFill = Color(0xFFF3F4F6);
const Color _kTextPrimary = Color(0xFF111827);
const Color _kTextBody = Color(0xFF1F2937);
const Color _kTextSecondary = Color(0xFF4B5563);
const Color _kTextMuted = Color(0xFF6B7280);

class StockBatchEditorPage extends StatefulWidget {
  final StockEditorMode mode;
  final String? ingredientId;
  final String? batchId;

  const StockBatchEditorPage(
    this.mode, [
    this.ingredientId,
    this.batchId,
    Key? key,
  ]) : super(key: key);

  @override
  StockBatchEditorPageState createState() => StockBatchEditorPageState();
}

class StockBatchEditorPageState extends State<StockBatchEditorPage> {
  late StockEditorMode mode;
  String? ingredientId;
  String? batchId;

  late final String _requestId;
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _costController = TextEditingController();
  late DateTime _expiryDate;
  bool _initialized = false;

  bool get _isUpdateMode => mode == StockEditorMode.update;

  @override
  void initState() {
    super.initState();
    mode = widget.mode;
    ingredientId = widget.ingredientId;
    batchId = widget.batchId;
    _requestId = 'req_${DateTime.now().microsecondsSinceEpoch}';
    _expiryDate = DateTime.now().add(const Duration(days: 7));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final AppStore store = context.read<AppStore>();

    if (_isUpdateMode && batchId != null) {
      final StockBatch? existingBatch = store.batchById(batchId!);
      if (existingBatch != null) {
        ingredientId ??= existingBatch.ingredientId;
        _quantityController.text = formatEditableQuantity(
          existingBatch.remainingQuantity.milliUnits,
        );
        final int? cents =
            existingBatch.remainingCostCents ?? existingBatch.purchaseCostCents;
        if (cents != null) {
          _costController.text = (cents / 100.0).toStringAsFixed(2);
        }
        _expiryDate = existingBatch.expiryDate;
      }
    }

    if (ingredientId == null && store.ingredients.isNotEmpty) {
      final Ingredient firstActive = store.ingredients.firstWhere(
        (Ingredient i) => i.isActive,
        orElse: () => store.ingredients.first,
      );
      ingredientId = firstActive.id;
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    super.dispose();
  }

  void _pickIngredient(AppStore store) {
    if (_isUpdateMode) return;

    final List<Ingredient> active = store.ingredients
        .where((Ingredient i) => i.isActive)
        .toList();
    if (active.isEmpty) return;

    showDialog<Ingredient>(
      context: context,
      builder: (BuildContext dialogContext) {
        final Size screenSize = MediaQuery.sizeOf(dialogContext);
        return Dialog(
          backgroundColor: _kBackgroundWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 32,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: screenSize.height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text(
                    'Ingredient',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _kTextPrimary,
                    ),
                  ),
                ),
                const Divider(height: 1, color: _kBorderGrey),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: active.length,
                    itemBuilder: (BuildContext context, int index) {
                      final Ingredient ing = active[index];
                      return ListTile(
                        title: Text(
                          ing.name,
                          style: const TextStyle(
                            fontSize: 14,
                            color: _kTextBody,
                          ),
                        ),
                        subtitle: Text(
                          ing.unit.name,
                          style: const TextStyle(
                            fontSize: 12,
                            color: _kTextMuted,
                          ),
                        ),
                        trailing: ing.id == ingredientId
                            ? const Icon(
                                Icons.check,
                                color: _kPrimaryGreen,
                                size: 18,
                              )
                            : null,
                        onTap: () => Navigator.of(dialogContext).pop(ing),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).then((Ingredient? picked) {
      if (!mounted || picked == null) return;
      setState(() {
        ingredientId = picked.id;
      });
    });
  }

  Future<void> _pickExpiryDate() async {
    final DateTime now = DateTime.now();
    final DateTime first = DateTime(now.year - 1, 1, 1);
    final DateTime last = DateTime(now.year + 10, 12, 31);
    final DateTime initial = _expiryDate.isBefore(first) ? now : _expiryDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _kPrimaryGreen,
              onPrimary: _kBackgroundWhite,
              onSurface: _kTextPrimary,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (!mounted || picked == null) return;
    setState(() {
      _expiryDate = DateTime(picked.year, picked.month, picked.day, 23, 59);
    });
  }

  Future<void> submit() async {
    final AppStore store = context.read<AppStore>();
    if (store.isSaving) return;

    final String? targetIngredientId = ingredientId;
    final Ingredient? ingredient = targetIngredientId != null
        ? store.ingredientById(targetIngredientId)
        : null;

    if (ingredient == null || ingredient.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an ingredient.')),
      );
      return;
    }

    final int qtyMilli = parseMilliUnits(_quantityController.text);
    if (qtyMilli <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid quantity.')),
      );
      return;
    }
    final String rawCost = _costController.text.trim();
    final double? parsedCost = rawCost.isEmpty
        ? null
        : double.tryParse(rawCost);
    if (parsedCost == null || parsedCost < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter at least 0 for the batch cost.'),
        ),
      );
      return;
    }
    final int costCents = (parsedCost * 100).round();
    final Quantity quantity = Quantity(
      milliUnits: qtyMilli,
      unit: ingredient.unit,
    );

    try {
      if (mode == StockEditorMode.receive) {
        final StockBatch value = StockBatch(
          id: null,
          ingredientId: ingredient.id!,
          receivedQuantity: quantity,
          remainingQuantity: quantity,
          purchaseCostCents: costCents,
          remainingCostCents: costCents,
          receivedAt: DateTime.now(),
          expiryDate: _expiryDate,
          version: 1,
        );
        final StockBatch saved = await store.receiveStock(value, _requestId);
        if (!mounted) return;
        Navigator.of(context).pop(saved);
      } else {
        final StockBatch? existing = batchId != null
            ? store.batchById(batchId!)
            : null;
        final Quantity receivedQty = existing == null
            ? quantity
            : Quantity(
                milliUnits: existing.receivedQuantity.milliUnits,
                unit: ingredient.unit,
              );
        final StockBatch value = StockBatch(
          id: existing?.id ?? batchId,
          ingredientId: existing?.ingredientId ?? ingredient.id!,
          receivedQuantity: receivedQty,
          remainingQuantity: quantity,
          purchaseCostCents: existing?.purchaseCostCents ?? costCents,
          remainingCostCents: costCents,
          receivedAt: existing?.receivedAt ?? DateTime.now(),
          expiryDate: _expiryDate,
          version: existing?.version ?? 1,
        );
        final StockBatch saved = await store.updateStock(value);
        if (!mounted) return;
        Navigator.of(context).pop(saved);
      }
    } on AppError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final Ingredient? ingredient = ingredientId != null
        ? store.ingredientById(ingredientId!)
        : null;
    final MeasurementUnit unit = ingredient?.unit ?? MeasurementUnit.pcs;

    final int enteredMilli = parseMilliUnits(_quantityController.text);
    final double? parsedCost = double.tryParse(_costController.text.trim());
    final int? unitCostCents =
        (enteredMilli > 0 && parsedCost != null && parsedCost >= 0)
        ? ((parsedCost * 100) / (enteredMilli / 1000.0)).round()
        : null;

    final DateTime now = DateTime.now();
    int currentUsableMilli = 0;
    if (ingredient?.id != null) {
      for (final StockBatch b in store.batchesFor(ingredient!.id!)) {
        if (_isUpdateMode && b.id == batchId) continue;
        if (!b.expiryDate.isBefore(now) && b.remainingQuantity.milliUnits > 0) {
          currentUsableMilli += b.remainingQuantity.milliUnits;
        }
      }
    }

    final int projectedUsableMilli = _expiryDate.isBefore(now)
        ? currentUsableMilli
        : currentUsableMilli + enteredMilli;

    final String currentNumberStr = formatEditableQuantity(currentUsableMilli);
    final String projectedQuantityStr = formatQuantity(
      Quantity(milliUnits: projectedUsableMilli, unit: unit),
    );

    return Scaffold(
      backgroundColor: _kBackgroundWhite,
      appBar: SecondaryAppBar(
        title: _isUpdateMode ? 'Update stock' : 'Receive stock',
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Ingredient',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              if (_isUpdateMode)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _kDisabledFill,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _kBorderGrey, width: 1),
                  ),
                  child: Text(
                    ingredient?.name ?? ingredientId ?? 'Unknown ingredient',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: _kTextMuted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                InkWell(
                  onTap: () => _pickIngredient(store),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _kBackgroundWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _kBorderGrey, width: 1),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            ingredient?.name ?? 'Select ingredient',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: _kTextBody,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down,
                          size: 20,
                          color: _kTextMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Quantity',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: _kTextMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        AppOutlinedTextField(
                          controller: _quantityController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d{0,3}'),
                            ),
                          ],
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Unit',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: _kTextMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: _kDisabledFill,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _kBorderGrey, width: 1),
                          ),
                          child: Text(
                            unit.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: _kTextMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Total batch cost (RM)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              AppOutlinedTextField(
                controller: _costController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                onChanged: (_) => setState(() {}),
              ),
              if (unitCostCents != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '${formatMoney(unitCostCents)} per ${unit.name}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: _kTextMuted,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Expiry date',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickExpiryDate,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _kBackgroundWhite,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _kBorderGrey, width: 1),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        formatFullDate(_expiryDate),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: _kTextBody,
                        ),
                      ),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: _kTextSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Usable stock: $currentNumberStr → $projectedQuantityStr',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const Spacer(),
              AppPrimaryButton(
                label: 'Save stock',
                isLoading: store.isSaving,
                onPressed: submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
