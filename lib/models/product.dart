enum ProductCategory {
  tops('Tops'),
  women('Women'),
  baby('Baby'),
  accessories('Accessories');

  const ProductCategory(this.label);

  final String label;
}

/// A blank item the user can decorate.
class Product {
  const Product({
    required this.name,
    required this.front,
    required this.back,
    required this.category,
    this.studioId,
    this.preview,
  });

  final String name;
  final String front;
  final String back;

  /// The product's id in the 3D catalog. Null for products that only have
  /// pictures so far.
  final String? studioId;

  /// A picture of the 3D model for the lists of products.
  final String? preview;

  final ProductCategory category;

  String get picture => preview ?? front;

  List<String> get sides => [front, back];

  /// The product with this id in the 3D catalog.
  static Product inStudio(String studioId) =>
      all.firstWhere((product) => product.studioId == studioId);

  static const all = [
    Product(
      name: 'T-Shirt',
      front: 'assets/images/tshirt_front.png',
      back: 'assets/images/tshirt_back.png',
      category: ProductCategory.tops,
      studioId: 'tshirt',
      preview: 'assets/images/products/tshirt.png',
    ),
    Product(
      name: 'Hoodie',
      front: 'assets/images/hodi.png',
      back: 'assets/images/hoodieBack.png',
      category: ProductCategory.tops,
      studioId: 'hoodie',
      preview: 'assets/images/products/hoodie.png',
    ),
    Product(
      name: 'Sweatshirt',
      front: 'assets/images/products/sweatshirt_front.png',
      back: 'assets/images/products/sweatshirt_back.png',
      category: ProductCategory.tops,
      studioId: 'sweatshirt',
      preview: 'assets/images/products/sweatshirt.png',
    ),
    Product(
      name: 'Long Sleeve Woman',
      front: 'assets/images/long_sleeve_woman_front.png',
      back: 'assets/images/long_sleeve_woman_back.png',
      category: ProductCategory.women,
    ),
    Product(
      name: 'T-Shirt Women',
      front: 'assets/images/front_tshirt_woman.png',
      back: 'assets/images/tshirt_woman_back.png',
      category: ProductCategory.women,
    ),
    Product(
      name: 'Baby T-shirt',
      front: 'assets/images/baby_shirt_front.png',
      back: 'assets/images/baby_shirt_back.png',
      category: ProductCategory.baby,
    ),
    Product(
      name: 'Baby Bodysuit',
      front: 'assets/images/baby_front.png',
      back: 'assets/images/baby_back.png',
      category: ProductCategory.baby,
    ),
    Product(
      name: 'Bag',
      front: 'assets/images/bag.png',
      back: 'assets/images/bag.png',
      category: ProductCategory.accessories,
    ),
    Product(
      name: 'Cover',
      front: 'assets/images/phone.png',
      back: 'assets/images/phone.png',
      category: ProductCategory.accessories,
    ),
  ];
}
