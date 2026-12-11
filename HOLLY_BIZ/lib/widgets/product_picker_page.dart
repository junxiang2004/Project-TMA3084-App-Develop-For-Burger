import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product_models.dart';
import '../providers/app_store.dart';
import 'formatters.dart';
import 'secondary_app_bar.dart';

const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kDividerGrey = Color(0xFFF3F4F6);
const Color _kTextBody = Color(0xFF1F2937);
const Color _kTextMuted = Color(0xFF6B7280);

Future<String?> showProductPicker(BuildContext context) {
  return Navigator.of(context).push<String?>(
    MaterialPageRoute<String?>(
      builder: (BuildContext context) => const ProductPickerPage(),
    ),
  );
}

class ProductPickerPage extends StatefulWidget {
  const ProductPickerPage({super.key});

  @override
  ProductPickerPageState createState() => ProductPickerPageState();
}

class ProductPickerPageState extends State<ProductPickerPage> {
  void choose(String id) {
    Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final List<Product> activeProducts =
        store.products.where((Product p) => p.isActive).toList();

    return Scaffold(
      backgroundColor: _kBackgroundWhite,
      appBar: const SecondaryAppBar(title: 'Choose product'),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        itemCount: activeProducts.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: _kDividerGrey),
        itemBuilder: (BuildContext context, int index) {
          final Product item = activeProducts[index];
          return InkWell(
            onTap: item.id != null ? () => choose(item.id!) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 14,
                        color: _kTextBody,
                      ),
                    ),
                  ),
                  Text(
                    formatMoney(item.sellingPriceCents),
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: _kTextBody,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: _kTextMuted,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}