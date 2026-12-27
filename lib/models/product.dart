/// A blank item the user can decorate.
class Product {
  const Product({
    required this.name,
    required this.front,
    required this.back,
    this.studioId,
  });

  final String name;
  final String front;
  final String back;

  /// The product's id in the 3D catalog. Null for products that only have
  /// pictures so far.
  final String? studioId;

  List<String> get sides => [front, back];

  static const all = [
    Product(
      name: 'Hoodie',
      front: 'assets/images/hodi.png',
      back: 'assets/images/hoodieBack.png',
      studioId: 'hoodie',
    ),
    Product(
      name: 'T-Shirt',
      front: 'assets/images/tshirt_front.png',
      back: 'assets/images/tshirt_back.png',
      studioId: 'tshirt',
    ),
    Product(
      name: 'Long Sleeve Woman',
      front: 'assets/images/long_sleeve_woman_front.png',
      back: 'assets/images/long_sleeve_woman_back.png',
    ),
    Product(
      name: 'T-Shirt Women',
      front: 'assets/images/front_tshirt_woman.png',
      back: 'assets/images/tshirt_woman_back.png',
    ),
    Product(
      name: 'Baby T-shirt',
      front: 'assets/images/baby_shirt_front.png',
      back: 'assets/images/baby_shirt_back.png',
    ),
    Product(
      name: 'Baby Bodysuit',
      front: 'assets/images/baby_front.png',
      back: 'assets/images/baby_back.png',
    ),
    Product(
      name: 'Bag',
      front: 'assets/images/bag.png',
      back: 'assets/images/bag.png',
    ),
    Product(
      name: 'Cover',
      front: 'assets/images/phone.png',
      back: 'assets/images/phone.png',
    ),
  ];
}
