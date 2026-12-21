import '../models/product_models.dart';
import '../services/storage_service.dart';

class ProductRepository {
  final StorageService _storage;

  ProductRepository(this._storage);

  List<Product> fetchProducts() => _storage.products;

  Future<Product> saveProduct(Product value) {
    return _storage.upsertProduct(value);
  }

  Future<void> deleteProduct(String id) {
    return _storage.deleteProduct(id);
  }
}
