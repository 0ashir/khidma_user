/// One admin "Service Group" (e.g. Car Care) for the Services tab: a label,
/// icon key and the ids of the categories inside it, in admin order.
class ServiceGroupModel {
  ServiceGroupModel({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.title,
    required this.titleAr,
    required this.icon,
    required this.categoryIds,
  });

  factory ServiceGroupModel.fromJson(final Map<String, dynamic> json) =>
      ServiceGroupModel(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        nameAr: json['name_ar']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        titleAr: json['title_ar']?.toString() ?? '',
        icon: json['icon']?.toString() ?? 'category',
        categoryIds: json['category_ids'] is List
            ? (json['category_ids'] as List).map((e) => e.toString()).toList()
            : <String>[],
      );

  final String id;
  final String name;
  final String nameAr;
  final String title;
  final String titleAr;
  final String icon;
  final List<String> categoryIds;
}
