/// An optional extra of a service, as offered in the cart.
class ServiceAddon {
  ServiceAddon.fromJson(final Map<String, dynamic> json)
    : id = int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name = json['name']?.toString() ?? '',
      price = double.tryParse(json['price']?.toString() ?? '') ?? 0,
      extraMinutes = int.tryParse(json['extra_minutes']?.toString() ?? '') ?? 0;

  final int id;
  final String name;

  /// Tax included, like the price of the service in the cart.
  final double price;
  final int extraMinutes;

  static List<ServiceAddon> listFrom(final dynamic json) => [
    for (final dynamic e in json is List ? json : const [])
      if (e is Map) ServiceAddon.fromJson(Map<String, dynamic>.from(e)),
  ];
}

/// One car (unit) of a cart service and the add-ons picked for it.
class CartUnit {
  CartUnit.fromJson(final Map<String, dynamic> json)
    : unitNo = int.tryParse(json['unit_no']?.toString() ?? '') ?? 1,
      addonIds = {
        for (final dynamic id
            in json['addon_ids'] is List ? json['addon_ids'] as List : const [])
          int.tryParse(id.toString()) ?? 0,
      };

  final int unitNo;
  final Set<int> addonIds;
}

/// One car (unit) of a booked service: its plate and its add-ons as booked.
class BookedUnit {
  BookedUnit.fromJson(final Map<String, dynamic> json)
    : unitNo = int.tryParse(json['unit_no']?.toString() ?? '') ?? 1,
      plate = json['car_plate_number']?.toString() ?? '',
      addons = ServiceAddon.listFrom(json['addons']);

  final int unitNo;
  final String plate;
  final List<ServiceAddon> addons;

  static List<BookedUnit> listFrom(final dynamic json) => [
    for (final dynamic e in json is List ? json : const [])
      if (e is Map) BookedUnit.fromJson(Map<String, dynamic>.from(e)),
  ];
}
