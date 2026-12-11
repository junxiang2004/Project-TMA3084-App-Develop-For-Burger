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
const Color _kTextMuted = Color(0xFF6B7280);

class IngredientEditorPage extends StatefulWidget {
  final String? ingredientId;

  const IngredientEditorPage([this.ingredientId, Key? key]) : super(key: key);

  @override
  IngredientEditorPageState createState() => IngredientEditorPageState();
}

class IngredientEditorPageState extends State<IngredientEditorPage> {
  String? ingredientId;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _thresholdController = TextEditingController();
  MeasurementUnit _selectedUnit = MeasurementUnit.g;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    ingredientId = widget.ingredientId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final AppStore store = context.read<AppStore>();
    final Ingredient? existing =
        ingredientId != null ? store.ingredientById(ingredientId!) : null;
    if (existing != null) {
      _nameController.text = existing.name;
      _selectedUnit = existing.unit;
      if (existing.lowStockThreshold != null) {
        _thresholdController.text = formatEditableQuantity(
          existing.lowStockThreshold!.milliUnits,
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  void _pickUnit() {
    showModalBottomSheet<MeasurementUnit>(
      context: context,
      backgroundColor: _kBackgroundWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'Stock unit',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _kTextPrimary,
                  ),
                ),
              ),
              ...MeasurementUnit.values.map(
                (MeasurementUnit unit) => ListTile(
                  title: Text(
                    unit.name,
                    style: const TextStyle(
                      fontSize: 14,
                      color: _kTextBody,
                    ),
                  ),
                  trailing: unit == _selectedUnit
                      ? const Icon(
                          Icons.check,
                          color: _kPrimaryGreen,
                          size: 18,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(unit),
                ),
              ),
            ],
          ),
        );
      },
    ).then((MeasurementUnit? picked) {
      if (!mounted || picked == null) return;
      setState(() {
        _selectedUnit = picked;
      });
    });
  }

  Future<void> submit() async {
    final AppStore store = context.read<AppStore>();
    if (store.isSaving) return;

    final String trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an ingredient name.')),
      );
      return;
    }

    final String rawThreshold = _thresholdController.text.trim();
    Quantity? threshold;
    if (rawThreshold.isNotEmpty) {
      final int milli = parseMilliUnits(rawThreshold);
      if (milli < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid alert threshold.')),
        );
        return;
      }
      threshold = Quantity(milliUnits: milli, unit: _selectedUnit);
    }

    final Ingredient? existing =
        ingredientId != null ? store.ingredientById(ingredientId!) : null;

    final Ingredient value = Ingredient(
      id: existing?.id,
      name: trimmedName,
      unit: _selectedUnit,
      lowStockThreshold: threshold,
      isActive: existing?.isActive ?? true,
    );

    try {
      final Ingredient saved = await store.saveIngredient(value);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on AppError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final Ingredient? existing =
        ingredientId != null ? store.ingredientById(ingredientId!) : null;

    final bool isUnitLocked = existing != null &&
        existing.id != null &&
        store.batchesFor(existing.id!).isNotEmpty;

    return Scaffold(
      backgroundColor: _kBackgroundWhite,
      appBar: SecondaryAppBar(
        title: existing == null ? 'Add ingredient' : 'Edit ingredient',
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Ingredient name',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              AppOutlinedTextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              const Text(
                'Stock unit',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: isUnitLocked ? null : _pickUnit,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color:
                        isUnitLocked ? _kDisabledFill : _kBackgroundWhite,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _kBorderGrey, width: 1),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        _selectedUnit.name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: isUnitLocked ? _kTextMuted : _kTextBody,
                        ),
                      ),
                      if (!isUnitLocked)
                        const Icon(
                          Icons.keyboard_arrow_down,
                          size: 18,
                          color: _kTextMuted,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Low-stock alert at',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              AppOutlinedTextField(
                controller: _thresholdController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
                ],
                textInputAction: TextInputAction.done,
              ),
              const Spacer(),
              AppPrimaryButton(
                label: 'Save ingredient',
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