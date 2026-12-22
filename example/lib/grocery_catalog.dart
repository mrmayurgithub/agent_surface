import 'package:flutter/foundation.dart';

enum GroceryAisle {
  dairy('Dairy'),
  produce('Produce'),
  pantry('Pantry'),
  bakery('Bakery'),
  beverages('Beverages');

  const GroceryAisle(this.label);
  final String label;
}

@immutable
final class GroceryProduct {
  const GroceryProduct({
    required this.id,
    required this.name,
    required this.unit,
    required this.priceInr,
    required this.aisle,
    required this.description,
    this.inStock = true,
  });

  final String id;
  final String name;
  final String unit;
  final int priceInr;
  final GroceryAisle aisle;
  final String description;
  final bool inStock;
}

@immutable
final class CartLine {
  const CartLine({
    required this.product,
    required this.manualQuantity,
    required this.agentQuantity,
    this.substitutedFrom,
  });

  final GroceryProduct product;
  final int manualQuantity;
  final int agentQuantity;
  final String? substitutedFrom;

  int get quantity => manualQuantity + agentQuantity;
  int get lineTotalInr => product.priceInr * quantity;
  bool get isSubstituted => substitutedFrom != null;
  bool get hasAgentItems => agentQuantity > 0;
}

/// Catalog for the invented "Basket" grocery store.
abstract final class BasketCatalog {
  static const GroceryProduct paneer = GroceryProduct(
    id: 'paneer_400g',
    name: 'Paneer',
    unit: '400 g',
    priceInr: 180,
    aisle: GroceryAisle.dairy,
    description: 'Firm cottage cheese block for curries and grilling.',
  );

  static const GroceryProduct tomatoes = GroceryProduct(
    id: 'tomatoes_1kg',
    name: 'Tomatoes',
    unit: '1 kg',
    priceInr: 40,
    aisle: GroceryAisle.produce,
    description: 'Ripe red tomatoes suited for gravies and purees.',
  );

  static const GroceryProduct onions = GroceryProduct(
    id: 'onions_500g',
    name: 'Onions',
    unit: '500 g',
    priceInr: 25,
    aisle: GroceryAisle.produce,
    description: 'Medium red onions packed fresh.',
  );

  static const GroceryProduct butter = GroceryProduct(
    id: 'butter_100g',
    name: 'Butter',
    unit: '100 g',
    priceInr: 62,
    aisle: GroceryAisle.dairy,
    description: 'Salted table butter block.',
  );

  static const GroceryProduct freshCream200 = GroceryProduct(
    id: 'fresh_cream_200ml',
    name: 'Fresh cream',
    unit: '200 ml',
    priceInr: 82,
    aisle: GroceryAisle.dairy,
    description: 'Pouring dairy cream for sauces and soups.',
    inStock: false,
  );

  static const GroceryProduct freshCream100 = GroceryProduct(
    id: 'fresh_cream_100ml',
    name: 'Fresh cream',
    unit: '100 ml',
    priceInr: 42,
    aisle: GroceryAisle.dairy,
    description: 'Small 100 ml pack of pouring dairy cream.',
  );

  static const GroceryProduct cashews = GroceryProduct(
    id: 'cashews_100g',
    name: 'Cashews',
    unit: '100 g',
    priceInr: 120,
    aisle: GroceryAisle.pantry,
    description: 'Whole raw cashews for soaking and blending.',
  );

  static const GroceryProduct gingerGarlicPaste = GroceryProduct(
    id: 'ginger_garlic_paste',
    name: 'Ginger-garlic paste',
    unit: '200 g',
    priceInr: 45,
    aisle: GroceryAisle.pantry,
    description: 'Ground ginger and garlic cooking paste.',
  );

  static const GroceryProduct kasuriMethi = GroceryProduct(
    id: 'kasuri_methi',
    name: 'Kasuri methi',
    unit: '50 g',
    priceInr: 30,
    aisle: GroceryAisle.pantry,
    description: 'Sun-dried fenugreek leaves for finishing curries.',
  );

  // Unrelated products for browsing while the cart fills.
  static const GroceryProduct basmatiRice = GroceryProduct(
    id: 'basmati_rice_1kg',
    name: 'Basmati rice',
    unit: '1 kg',
    priceInr: 145,
    aisle: GroceryAisle.pantry,
    description: 'Aged long-grain rice.',
  );

  static const GroceryProduct wholeWheatAtta = GroceryProduct(
    id: 'wheat_atta_2kg',
    name: 'Whole wheat atta',
    unit: '2 kg',
    priceInr: 118,
    aisle: GroceryAisle.pantry,
    description: 'Stone-ground whole wheat flour for rotis.',
  );

  static const GroceryProduct toorDal = GroceryProduct(
    id: 'toor_dal_1kg',
    name: 'Toor dal',
    unit: '1 kg',
    priceInr: 168,
    aisle: GroceryAisle.pantry,
    description: 'Unpolished split pigeon peas.',
  );

  static const GroceryProduct mustardOil = GroceryProduct(
    id: 'mustard_oil_500ml',
    name: 'Mustard oil',
    unit: '500 ml',
    priceInr: 110,
    aisle: GroceryAisle.pantry,
    description: 'Cold-pressed cooking oil.',
  );

  static const GroceryProduct greekYogurt = GroceryProduct(
    id: 'greek_yogurt_400g',
    name: 'Plain yogurt',
    unit: '400 g',
    priceInr: 95,
    aisle: GroceryAisle.dairy,
    description: 'Thick unsweetened set curd.',
  );

  static const GroceryProduct sourdoughLoaf = GroceryProduct(
    id: 'sourdough_loaf',
    name: 'Country loaf',
    unit: '400 g',
    priceInr: 90,
    aisle: GroceryAisle.bakery,
    description: 'Crusty hearth-baked loaf.',
  );

  static const GroceryProduct greenTea = GroceryProduct(
    id: 'green_tea_25',
    name: 'Green tea bags',
    unit: '25 bags',
    priceInr: 135,
    aisle: GroceryAisle.beverages,
    description: 'Whole-leaf tea bags.',
  );

  static const GroceryProduct filterCoffee = GroceryProduct(
    id: 'filter_coffee_250g',
    name: 'Ground coffee',
    unit: '250 g',
    priceInr: 210,
    aisle: GroceryAisle.beverages,
    description: 'Medium-roast ground coffee.',
  );

  static const GroceryProduct coriander = GroceryProduct(
    id: 'coriander_bunch',
    name: 'Coriander bunch',
    unit: '100 g',
    priceInr: 20,
    aisle: GroceryAisle.produce,
    description: 'Washed fresh coriander leaves.',
  );

  static const List<GroceryProduct> all = <GroceryProduct>[
    paneer,
    tomatoes,
    onions,
    butter,
    freshCream200,
    freshCream100,
    cashews,
    gingerGarlicPaste,
    kasuriMethi,
    basmatiRice,
    wholeWheatAtta,
    toorDal,
    mustardOil,
    greekYogurt,
    sourdoughLoaf,
    greenTea,
    filterCoffee,
    coriander,
  ];
}

/// Example-owned cart state kept separate from `AgentRunController`.
final class BasketCart extends ChangeNotifier {
  final Map<String, CartLine> _lines = <String, CartLine>{};

  List<CartLine> get lines => List<CartLine>.unmodifiable(_lines.values);

  int get totalQuantity =>
      _lines.values.fold<int>(0, (sum, line) => sum + line.quantity);

  int get agentQuantityTotal =>
      _lines.values.fold<int>(0, (sum, line) => sum + line.agentQuantity);

  int get totalInr =>
      _lines.values.fold<int>(0, (sum, line) => sum + line.lineTotalInr);

  bool get isEmpty => _lines.isEmpty;

  int quantityOf(String productId) => _lines[productId]?.quantity ?? 0;

  CartLine? lineFor(String productId) => _lines[productId];

  /// Adds one unit manually from the Shop or Product detail screen.
  void addManual(GroceryProduct product, {int delta = 1}) {
    if (!product.inStock || delta <= 0) return;
    final existing = _lines[product.id];
    _lines[product.id] = CartLine(
      product: product,
      manualQuantity: (existing?.manualQuantity ?? 0) + delta,
      agentQuantity: existing?.agentQuantity ?? 0,
      substitutedFrom: existing?.substitutedFrom,
    );
    notifyListeners();
  }

  /// Decrements one unit from the cart (manual units first, then agent units).
  void decrement(String productId) {
    final existing = _lines[productId];
    if (existing == null) return;
    final nextManual = existing.manualQuantity > 0
        ? existing.manualQuantity - 1
        : existing.manualQuantity;
    final nextAgent = existing.manualQuantity > 0
        ? existing.agentQuantity
        : (existing.agentQuantity > 0 ? existing.agentQuantity - 1 : 0);

    if (nextManual + nextAgent <= 0) {
      _lines.remove(productId);
    } else {
      _lines[productId] = CartLine(
        product: existing.product,
        manualQuantity: nextManual,
        agentQuantity: nextAgent,
        substitutedFrom: nextAgent > 0 ? existing.substitutedFrom : null,
      );
    }
    notifyListeners();
  }

  /// Sets the agent-added quantity for [product] idempotently so retries never
  /// duplicate items.
  void setAgentItem(
    GroceryProduct product, {
    int quantity = 1,
    String? substitutedFrom,
  }) {
    if (!product.inStock || quantity <= 0) return;
    final existing = _lines[product.id];
    _lines[product.id] = CartLine(
      product: product,
      manualQuantity: existing?.manualQuantity ?? 0,
      agentQuantity: quantity,
      substitutedFrom: substitutedFrom ?? existing?.substitutedFrom,
    );
    notifyListeners();
  }

  /// Clears only items added by a previous agent run, preserving manual items.
  void clearAgentItems() {
    var changed = false;
    final ids = _lines.keys.toList(growable: false);
    for (final id in ids) {
      final line = _lines[id]!;
      if (line.agentQuantity == 0 && line.substitutedFrom == null) continue;
      changed = true;
      if (line.manualQuantity == 0) {
        _lines.remove(id);
      } else {
        _lines[id] = CartLine(
          product: line.product,
          manualQuantity: line.manualQuantity,
          agentQuantity: 0,
          substitutedFrom: null,
        );
      }
    }
    if (changed) notifyListeners();
  }
}

/// Formats an integer rupee amount with standard Indian grouping.
String formatInr(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return '₹$digits';
  final lastThree = digits.substring(digits.length - 3);
  final head = digits.substring(0, digits.length - 3);
  final buffer = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) buffer.write(',');
    buffer.write(head[i]);
  }
  return '₹$buffer,$lastThree';
}
