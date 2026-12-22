import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_error.dart';
import '../../models/inventory_models.dart';
import '../../models/product_models.dart';
import '../../providers/app_store.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/formatters.dart';
import '../../shared/common_ui.dart';
import 'product_costing_page.dart';

const Color _kPrimaryGreen = Color(0xFF23533A);
const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kTextPrimary = Color(0xFF111827);
const Color _kTextBody = Color(0xFF1F2937);
const Color _kTextSecondary = Color(0xFF4B5563);
const Color _kTextMuted = Color(0xFF6B7280);

class ProductEditorPage extends StatefulWidget {
  final String? productId;

  const ProductEditorPage([this.productId, Key? key]) : super(key: key);

  @override
  ProductEditorPageState createState() => ProductEditorPageState();
}

class ProductEditorPageState extends State<ProductEditorPage> {
  String? productId;
  List<RecipeItem> recipeDraft = <RecipeItem>[];

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _sellingPriceController = TextEditingController();
  final Map<String, TextEditingController> _quantityControllers =
      <String, TextEditingController>{};

  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    productId = widget.productId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final AppStore store = context.read<AppStore>();
    final Product? existing = productId != null
        ? store.productById(productId!)
        : null;

    if (existing != null) {
      _nameController.text = existing.name;
      _sellingPriceController.text = (existing.sellingPriceCents / 100.0)
          .toStringAsFixed(2);
      recipeDraft = existing.recipe
          .map(
            (RecipeItem item) => RecipeItem(
              ingredientId: item.ingredientId,
              quantityPerProduct: Quantity(
                milliUnits: item.quantityPerProduct.milliUnits,
                unit: item.quantityPerProduct.unit,
              ),
            ),
          )
          .toList();
    } else {
      recipeDraft = store.ingredients
          .where((Ingredient ing) => ing.isActive && ing.id != null)
          .map(
            (Ingredient ing) => RecipeItem(
              ingredientId: ing.id!,
              quantityPerProduct: Quantity(milliUnits: 0, unit: ing.unit),
            ),
          )
          .toList();
    }

    for (final RecipeItem item in recipeDraft) {
      _quantityControllers[item.ingredientId] = TextEditingController(
        text: formatEditableQuantity(item.quantityPerProduct.milliUnits),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sellingPriceController.dispose();
    for (final TextEditingController controller
        in _quantityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _syncDraftFromControllers() {
    final List<RecipeItem> updated = <RecipeItem>[];
    for (final RecipeItem item in recipeDraft) {
      final String text = _quantityControllers[item.ingredientId]?.text ?? '0';
      updated.add(
        RecipeItem(
          ingredientId: item.ingredientId,
          quantityPerProduct: Quantity(
            milliUnits: parseMilliUnits(text),
            unit: item.quantityPerProduct.unit,
          ),
        ),
      );
    }
    recipeDraft = updated;
  }

  void editRecipe() {
    final AppStore store = context.read<AppStore>();
    final Set<String> currentIds = recipeDraft
        .map((RecipeItem e) => e.ingredientId)
        .toSet();
    final List<Ingredient> available = store.ingredients
        .where(
          (Ingredient ing) =>
              ing.isActive && ing.id != null && !currentIds.contains(ing.id),
        )
        .toList();

    if (available.isEmpty) {
      setState(() {
        _syncDraftFromControllers();
      });
      return;
    }

    showModalBottomSheet<Ingredient>(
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
                  'Add ingredient',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _kTextPrimary,
                  ),
                ),
              ),
              ...available.map(
                (Ingredient ing) => ListTile(
                  title: Text(
                    '${ing.name} (${ing.unit.name})',
                    style: const TextStyle(fontSize: 14, color: _kTextBody),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(ing),
                ),
              ),
            ],
          ),
        );
      },
    ).then((Ingredient? picked) {
      if (!mounted || picked == null || picked.id == null) return;
      setState(() {
        _syncDraftFromControllers();
        final RecipeItem added = RecipeItem(
          ingredientId: picked.id!,
          quantityPerProduct: Quantity(milliUnits: 0, unit: picked.unit),
        );
        recipeDraft.add(added);
        _quantityControllers[picked.id!] = TextEditingController(text: '0');
      });
    });
  }

  int? _calculateDraftTotalCostCents(AppStore store) {
    int total = 0;
    bool hasIngredient = false;
    for (final RecipeItem item in recipeDraft) {
      if (item.quantityPerProduct.milliUnits <= 0) continue;
      hasIngredient = true;
      final int? lineCents = calculateRecipeItemCostCents(store, item);
      if (lineCents == null) return null;
      total += lineCents;
    }
    return hasIngredient ? total : null;
  }

  Future<void> submit() async {
    final AppStore store = context.read<AppStore>();
    if (store.isSaving) return;

    final String trimmedName = _nameController.text.trim();
    final double? parsedPrice = double.tryParse(
      _sellingPriceController.text.trim(),
    );

    if (trimmedName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a product name.')),
      );
      return;
    }

    if (parsedPrice == null ||
        !parsedPrice.isFinite ||
        (parsedPrice * 100).round() <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid selling price.')),
      );
      return;
    }
    final int sellingPriceCents = (parsedPrice * 100).round();

    _syncDraftFromControllers();
    final List<RecipeItem> filteredRecipe = recipeDraft
        .where((RecipeItem item) => item.quantityPerProduct.milliUnits > 0)
        .toList();

    if (filteredRecipe.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter at least one ingredient quantity.'),
        ),
      );
      return;
    }

    final Product? existing = productId != null
        ? store.productById(productId!)
        : null;

    final Product value = Product(
      id: existing?.id,
      name: trimmedName,
      sellingPriceCents: sellingPriceCents,
      recipe: filteredRecipe,
      isActive: existing?.isActive ?? true,
      version: existing?.version ?? 1,
    );

    try {
      final Product saved = await store.saveProduct(value);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on AppError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final int? liveCostCents = _calculateDraftTotalCostCents(store);

    final Set<String> currentIds = recipeDraft
        .map((RecipeItem e) => e.ingredientId)
        .toSet();
    final bool hasMoreIngredients = store.ingredients.any(
      (Ingredient ing) =>
          ing.isActive && ing.id != null && !currentIds.contains(ing.id),
    );

    return Scaffold(
      backgroundColor: _kBackgroundWhite,
      appBar: const SecondaryAppBar(title: 'Edit recipe'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Product name',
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
                'Selling price (RM)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              AppOutlinedTextField(
                controller: _sellingPriceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Text(
                    'Ingredient amount per product',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _kTextBody,
                    ),
                  ),
                  if (hasMoreIngredients)
                    GestureDetector(
                      onTap: editRecipe,
                      child: const Text(
                        '+ Add',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: _kPrimaryGreen,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              ...recipeDraft.map((RecipeItem item) {
                final Ingredient? ingredient = store.ingredientById(
                  item.ingredientId,
                );
                final String name = ingredient?.name ?? item.ingredientId;
                final String unitLabel =
                    (ingredient?.unit ?? item.quantityPerProduct.unit).name;
                final TextEditingController controller = _quantityControllers
                    .putIfAbsent(
                      item.ingredientId,
                      () => TextEditingController(
                        text: formatEditableQuantity(
                          item.quantityPerProduct.milliUnits,
                        ),
                      ),
                    );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$name ($unitLabel)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: _kTextMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppOutlinedTextField(
                        controller: controller,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,3}'),
                          ),
                        ],
                        onChanged: (_) {
                          setState(() {
                            _syncDraftFromControllers();
                          });
                        },
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Text(
                    'Ingredient cost',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                      color: _kTextSecondary,
                    ),
                  ),
                  Text(
                    liveCostCents != null ? formatMoney(liveCostCents) : '—',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: _kTextBody,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              AppPrimaryButton(
                label: 'Save recipe',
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
