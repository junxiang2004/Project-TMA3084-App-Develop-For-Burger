import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/inventory_models.dart';
import '../../models/product_models.dart';
import '../../providers/app_store.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/formatters.dart';
import '../../widgets/product_picker_page.dart';
import '../../shared/common_ui.dart';
import 'product_editor_page.dart';
import '../../core/app_error.dart';

const Color _kPrimaryGreen = Color(0xFF23533A);
const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kBorderGrey = Color(0xFFE5E7EB);
const Color _kDividerGrey = Color(0xFFF3F4F6);
const Color _kTextPrimary = Color(0xFF111827);
const Color _kTextBody = Color(0xFF1F2937);
const Color _kTextSecondary = Color(0xFF4B5563);
const Color _kTextMuted = Color(0xFF6B7280);

int? calculateRecipeItemCostCents(AppStore store, RecipeItem item) {
  final List<StockBatch> batches = store.batchesFor(item.ingredientId);
  if (batches.isEmpty) return null;

  final DateTime now = DateTime.now();
  final List<StockBatch> usableBatches = batches
      .where(
        (StockBatch b) =>
            b.remainingQuantity.milliUnits > 0 && !b.expiryDate.isBefore(now),
      )
      .toList();
  final List<StockBatch> activeBatches = usableBatches.isNotEmpty
      ? usableBatches
      : batches
            .where((StockBatch b) => b.remainingQuantity.milliUnits > 0)
            .toList();
  final List<StockBatch> candidates = activeBatches.isNotEmpty
      ? activeBatches
      : batches;

  for (final StockBatch batch in candidates) {
    if (batch.remainingQuantity.milliUnits > 0 &&
        batch.remainingCostCents != null) {
      return ((item.quantityPerProduct.milliUnits * batch.remainingCostCents!) /
              batch.remainingQuantity.milliUnits)
          .round();
    }
    if (batch.receivedQuantity.milliUnits > 0 &&
        batch.purchaseCostCents != null) {
      return ((item.quantityPerProduct.milliUnits * batch.purchaseCostCents!) /
              batch.receivedQuantity.milliUnits)
          .round();
    }
  }
  return null;
}

class ProductCostingPage extends StatefulWidget {
  final String? productId;

  const ProductCostingPage([this.productId, Key? key]) : super(key: key);

  @override
  ProductCostingPageState createState() => ProductCostingPageState();
}

class ProductCostingPageState extends State<ProductCostingPage> {
  String? productId;

  @override
  void initState() {
    super.initState();
    productId = widget.productId;
  }

  Future<void> chooseProduct() async {
    final String? pickedId = await showProductPicker(context);
    if (!mounted || pickedId == null) return;
    setState(() {
      productId = pickedId;
    });
  }

  ProductCostResult calculate() {
    final AppStore store = context.read<AppStore>();
    final String? id = productId;
    if (id == null) {
      return ProductCostResult(
        productId: '',
        costCents: null,
        unitProfitCents: null,
        marginPercent: null,
        missingIngredientIds: const <String>[],
      );
    }
    return store.costFor(id);
  }

  void editProduct() {
    Navigator.of(context)
        .push<Product?>(
          MaterialPageRoute<Product?>(
            builder: (BuildContext context) => ProductEditorPage(productId),
          ),
        )
        .then((Product? saved) {
          if (!mounted || saved == null) return;
          setState(() {
            productId = saved.id;
          });
        });
  }

  void _addProduct() {
    Navigator.of(context)
        .push<Product?>(
          MaterialPageRoute<Product?>(
            builder: (BuildContext context) => const ProductEditorPage(),
          ),
        )
        .then((Product? saved) {
          if (!mounted || saved == null) return;
          setState(() {
            productId = saved.id;
          });
        });
  }

  Future<void> _deleteProduct() async {
    final AppStore store = context.read<AppStore>();
    final List<Product> products = store.products
        .where((Product p) => p.id != null)
        .toList();

    if (products.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No products to delete.')));
      return;
    }

    final Set<String> selectedIds = <String>{};

    final Set<String>? idsToDelete = await showDialog<Set<String>>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              backgroundColor: _kBackgroundWhite,
              title: const Text(
                'Delete products',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _kTextPrimary,
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: products.length,
                  itemBuilder: (BuildContext context, int index) {
                    final Product p = products[index];
                    final String id = p.id!;
                    final bool isChecked = selectedIds.contains(id);

                    return CheckboxListTile(
                      value: isChecked,
                      activeColor: const Color(0xFFDC2626),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        p.name,
                        style: const TextStyle(fontSize: 14, color: _kTextBody),
                      ),
                      onChanged: (bool? checked) {
                        setDialogState(() {
                          if (checked == true) {
                            selectedIds.add(id);
                          } else {
                            selectedIds.remove(id);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(null),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: _kTextSecondary),
                  ),
                ),
                TextButton(
                  onPressed: selectedIds.isEmpty
                      ? null
                      : () => Navigator.of(dialogContext).pop(selectedIds),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                  ),
                  child: Text(
                    selectedIds.isEmpty
                        ? 'Delete'
                        : 'Delete (${selectedIds.length})',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (idsToDelete == null || idsToDelete.isEmpty || !mounted) return;

    try {
      for (final String id in idsToDelete) {
        await store.deleteProduct(id);
      }
      if (!mounted) return;

      setState(() {
        if (productId != null && idsToDelete.contains(productId)) {
          final List<Product> remaining = store.products
              .where((Product p) => p.isActive && p.id != null)
              .toList();
          productId = remaining.isNotEmpty ? remaining.first.id : null;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted ${idsToDelete.length} product(s).')),
      );
    } on AppError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _openEventFinances(AppStore store) {
    final String? targetEventId = store.selectedEventId;
    if (targetEventId == null) return;
    Navigator.of(context)
        .pushNamed('/event-finances', arguments: targetEventId);
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();

    if (productId == null && store.products.isNotEmpty) {
      final Product defaultProduct = store.products.firstWhere(
        (Product p) => p.isActive,
        orElse: () => store.products.first,
      );
      productId = defaultProduct.id;
    }

    final Product? product = productId != null
        ? store.productById(productId!)
        : null;

    if (store.isLoading && product == null) {
      return const Scaffold(
        backgroundColor: _kBackgroundWhite,
        appBar: SecondaryAppBar(title: 'Product costing'),
        body: Center(child: CircularProgressIndicator(color: _kPrimaryGreen)),
        bottomNavigationBar: MainNavigationBar(selectedIndex: 3),
      );
    }

    if (product == null) {
      return Scaffold(
        backgroundColor: _kBackgroundWhite,
        appBar: const SecondaryAppBar(title: 'Product costing'),
        bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'No products available.',
                style: TextStyle(fontSize: 14, color: _kTextSecondary),
              ),
              const SizedBox(height: 16),
              AppPrimaryButton(label: '+ Add product', onPressed: _addProduct),
            ],
          ),
        ),
      );
    }

    final ProductCostResult costResult = calculate();

    return Scaffold(
      backgroundColor: _kBackgroundWhite,
      appBar: const SecondaryAppBar(title: 'Product costing'),
      bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  GestureDetector(
                    onTap: _addProduct,
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '+ Add product',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: _kPrimaryGreen,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _deleteProduct,
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        'Delete product',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Product',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: chooseProduct,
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
                          product.name,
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
              const SizedBox(height: 20),
              const Text(
                'Recipe · per product',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              ...product.recipe.map((RecipeItem item) {
                final Ingredient? ingredient = store.ingredientById(
                  item.ingredientId,
                );
                final String ingredientName =
                    ingredient?.name ?? item.ingredientId;
                final int? itemCostCents = calculateRecipeItemCostCents(
                  store,
                  item,
                );

                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: _kDividerGrey, width: 1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '$ingredientName · ${formatQuantity(item.quantityPerProduct)}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: _kTextBody,
                          ),
                        ),
                      ),
                      Text(
                        itemCostCents != null
                            ? formatMoney(itemCostCents)
                            : '—',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: _kTextBody,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 22),
              const Text(
                'Ingredient cost per product',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _kTextMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                costResult.costCents != null
                    ? formatMoney(costResult.costCents!)
                    : '—',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: _kTextPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 18),
              AppMetricRow(
                label: 'Selling price',
                value: formatMoney(product.sellingPriceCents),
              ),
              AppMetricRow(
                label: 'Gross profit per product',
                value: costResult.unitProfitCents != null
                    ? formatMoney(costResult.unitProfitCents!)
                    : '—',
              ),
              AppMetricRow(
                label: 'Gross margin',
                value: costResult.marginPercent != null
                    ? '${costResult.marginPercent!.toStringAsFixed(1)}%'
                    : '—',
              ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () => _openEventFinances(store),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    'View event finances ›',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _kPrimaryGreen,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              AppPrimaryButton(label: 'Edit recipe', onPressed: editProduct),
            ],
          ),
        ),
      ),
    );
  }
}
