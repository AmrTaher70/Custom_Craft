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
    required this.frontGrey,
    required this.backGrey,
    this.studioId,
    this.preview,
  });

  final String name;
  final String front;
  final String back;

  /// How bright the cloth is in the grey pictures, from 0 to 255. A chosen
  /// colour is seen as it is once this has been taken out.
  final int frontGrey;
  final int backGrey;

  /// The product's id in the 3D catalog. Null for products that only have
  /// pictures so far.
  final String? studioId;

  /// A small picture for the lists of products.
  final String? preview;

  final ProductCategory category;

  String get picture => preview ?? front;

  /// Each side's picture and how bright its cloth is.
  List<(String, int)> get sides => [(front, frontGrey), (back, backGrey)];

  /// The product with this id in the 3D catalog.
  static Product inStudio(String studioId) =>
      all.firstWhere((product) => product.studioId == studioId);

  static const all = [
    Product(
      name: 'T-Shirt',
      front: 'assets/images/tshirt_front.webp',
      back: 'assets/images/tshirt_back.webp',
      frontGrey: 153,
      backGrey: 150,
      category: ProductCategory.tops,
      studioId: 'tshirt',
      preview: 'assets/images/products/tshirt.webp',
    ),
    Product(
      name: 'Hoodie',
      front: 'assets/images/hodi.webp',
      back: 'assets/images/hoodieBack.webp',
      frontGrey: 143,
      backGrey: 134,
      category: ProductCategory.tops,
      studioId: 'hoodie',
      preview: 'assets/images/products/hoodie.webp',
    ),
    Product(
      name: 'Sweatshirt',
      front: 'assets/images/products/sweatshirt_front.webp',
      back: 'assets/images/products/sweatshirt_back.webp',
      frontGrey: 232,
      backGrey: 233,
      category: ProductCategory.tops,
      studioId: 'sweatshirt',
      preview: 'assets/images/products/sweatshirt.webp',
    ),
    Product(
      name: 'Long Sleeve Woman',
      front: 'assets/images/long_sleeve_woman_front.webp',
      back: 'assets/images/long_sleeve_woman_back.webp',
      frontGrey: 128,
      backGrey: 103,
      category: ProductCategory.women,
      preview: 'assets/images/products/long_sleeve_woman_front.webp',
    ),
    Product(
      name: 'T-Shirt Women',
      front: 'assets/images/front_tshirt_woman.webp',
      back: 'assets/images/tshirt_woman_back.webp',
      frontGrey: 145,
      backGrey: 147,
      category: ProductCategory.women,
      preview: 'assets/images/products/front_tshirt_woman.webp',
    ),
    Product(
      name: 'Baby T-shirt',
      front: 'assets/images/baby_shirt_front.webp',
      back: 'assets/images/baby_shirt_back.webp',
      frontGrey: 137,
      backGrey: 134,
      category: ProductCategory.baby,
      preview: 'assets/images/products/baby_shirt_front.webp',
    ),
    Product(
      name: 'Baby Bodysuit',
      front: 'assets/images/baby_front.webp',
      back: 'assets/images/baby_back.webp',
      frontGrey: 132,
      backGrey: 110,
      category: ProductCategory.baby,
      preview: 'assets/images/products/baby_front.webp',
    ),
    Product(
      name: 'Bag',
      front: 'assets/images/bag.png',
      back: 'assets/images/bag.png',
      frontGrey: 128,
      backGrey: 128,
      category: ProductCategory.accessories,
    ),
    Product(
      name: 'Cover',
      front: 'assets/images/phone.png',
      back: 'assets/images/phone.png',
      frontGrey: 136,
      backGrey: 136,
      category: ProductCategory.accessories,
    ),
  ];
}
