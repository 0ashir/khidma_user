import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

// Group slugs select the header icon and group existing root categories while
// their parent categories are being configured in admin. Cards use live data.
const _groups = <_CategoryGroup>[
  _CategoryGroup(
    'carCareServices',
    'Car Care Services',
    Icons.directions_car_rounded,
    [
      _ServiceItem(
        'car-wash',
        'Car Wash',
        'assets/images/category_car_wash.jpg',
      ),
      _ServiceItem(
        'car-polishing',
        'Car Polish',
        'assets/images/category_car_polish.jpg',
      ),
      _ServiceItem(
        'interior-cleaning',
        'Interior Cleaning',
        'assets/images/category_interior_cleaning.jpg',
      ),
      _ServiceItem(
        'headlight-restoration',
        'Headlight Restoration',
        'assets/images/category_headlight_restoration.jpg',
      ),
    ],
  ),
  _CategoryGroup(
    'homeCleaningServices',
    'Home Cleaning Services',
    Icons.home_outlined,
    [
      _ServiceItem(
        'sofa-cleaning',
        'Sofa Cleaning',
        'assets/images/category_sofa_cleaning.jpg',
      ),
      _ServiceItem(
        'carpet-cleaning',
        'Carpet Cleaning',
        'assets/images/category_carpet_cleaning.jpg',
      ),
      _ServiceItem(
        'hourly-maids',
        'Hourly Maids',
        'assets/images/category_hourly_maids.jpg',
      ),
      _ServiceItem(
        'window-cleaning',
        'Window Cleaning',
        'assets/images/category_window_cleaning.jpg',
      ),
    ],
  ),
  _CategoryGroup(
    'pestControlServices',
    'Pest Control Services',
    Icons.bug_report_outlined,
    [
      _ServiceItem(
        'pest-control',
        'Pest Control',
        'assets/images/category_pest_control.jpg',
      ),
      _ServiceItem(
        'water-tank-cleaning',
        'Water Tank Cleaning',
        'assets/images/category_water_tank_cleaning.jpg',
      ),
      _ServiceItem(
        'ac-cleaning',
        'AC Cleaning',
        'assets/images/category_ac_cleaning.jpg',
      ),
      _ServiceItem(
        'pool-cleaning',
        'Pool Cleaning',
        'assets/images/category_pool_cleaning.jpg',
      ),
    ],
  ),
  _CategoryGroup(
    'furnitureOtherServices',
    'Furniture & Other Services',
    Icons.weekend_outlined,
    [
      _ServiceItem(
        'furniture-cleaning',
        'Furniture Cleaning',
        'assets/images/category_furniture_cleaning.jpg',
      ),
      _ServiceItem(
        'mattress-cleaning',
        'Mattress Cleaning',
        'assets/images/category_mattress_cleaning.jpg',
      ),
      _ServiceItem(
        'curtain-cleaning',
        'Curtain Cleaning',
        'assets/images/category_curtain_cleaning.jpg',
      ),
    ],
  ),
];

String _label(BuildContext context, String key, String fallback) {
  final translated = key.translate(context: context);
  return translated == key || translated.isEmpty ? fallback : translated;
}

class _ServiceItem {
  const _ServiceItem(this.slug, this.title, [this.asset, this.category]);
  final String slug;
  final String title;
  final String? asset;
  final CategoryModel? category;
}

class _CategoryGroup {
  const _CategoryGroup(this.keyName, this.title, this.icon, this.items);
  final String keyName;
  final String title;
  final IconData icon;
  final List<_ServiceItem> items;
}

class _DisplayItem {
  const _DisplayItem(this.spec, this.category);
  final _ServiceItem spec;
  final CategoryModel? category;
}

String _itemSignature(_DisplayItem item) {
  final category = item.category;
  return [
    item.spec.title,
    category?.id,
    category?.name,
    category?.categoryImage,
    category?.totalProviders,
    category?.totalServices,
  ].join('\u0000');
}

class _CatalogGroupState {
  _CatalogGroupState(_CategoryGroup group)
    : keyName = group.keyName,
      icon = group.icon,
      title = ValueNotifier(group.title),
      itemOrder = ValueNotifier(<String>[]);

  final String keyName;
  final IconData icon;
  final ValueNotifier<String> title;
  final ValueNotifier<List<String>> itemOrder;
  final Map<String, ValueNotifier<_DisplayItem>> items = {};
  final Map<String, String> signatures = {};

  void update(_CategoryGroup group) {
    if (title.value != group.title) title.value = group.title;
    final order = <String>[];
    for (final spec in group.items) {
      final key = spec.slug.isNotEmpty ? spec.slug : spec.category?.id ?? '';
      final item = _DisplayItem(spec, spec.category);
      final signature = _itemSignature(item);
      order.add(key);
      if (items[key] == null) {
        items[key] = ValueNotifier(item);
      } else if (signatures[key] != signature) {
        items[key]!.value = item;
      }
      signatures[key] = signature;
    }
    if (!listEquals(itemOrder.value, order)) itemOrder.value = order;
  }

  void dispose() {
    title.dispose();
    itemOrder.dispose();
    for (final item in items.values) {
      item.dispose();
    }
  }
}

class AllCategoriesScreen extends StatefulWidget {
  const AllCategoriesScreen({super.key});

  static Route route(final RouteSettings routeSettings) =>
      CupertinoPageRoute(builder: (final _) => const AllCategoriesScreen());

  @override
  State<AllCategoriesScreen> createState() => _AllCategoriesScreenState();
}

class _AllCategoriesScreenState extends State<AllCategoriesScreen> {
  final ScrollController _scrollController = ScrollController();
  final CategoryRepository _repository = CategoryRepository();
  final ValueNotifier<List<String>> _groupOrder = ValueNotifier(<String>[]);
  final Map<String, _CatalogGroupState> _groupStates = {};
  Map<String, int> _providerCounts = {};
  List<AllCategoryModel>? _shownTree;
  bool _hasCatalog = false;
  bool _loadError = false;
  int _latestRequest = 0;

  @override
  void initState() {
    super.initState();
    _providerCounts = _repository.cachedCatalogProviderCounts() ?? {};
    final cached = _repository.cachedCatalogTree();
    if (cached != null) {
      _shownTree = cached;
      _applyTree(cached);
      _hasCatalog = true;
    }
    _refresh();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _groupOrder.dispose();
    for (final group in _groupStates.values) {
      group.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    final request = ++_latestRequest;
    final countRequest = _freshProviderCounts();
    try {
      final fresh = await _repository.fetchCatalogTree();
      if (!mounted || request != _latestRequest) return;
      _shownTree = fresh;
      _applyTree(fresh);
      if (!_hasCatalog || _loadError) {
        setState(() {
          _hasCatalog = true;
          _loadError = false;
        });
      }
    } catch (_) {
      if (mounted && request == _latestRequest && !_hasCatalog) {
        setState(() => _loadError = true);
      }
    }
    final counts = await countRequest;
    if (counts != null &&
        counts.isNotEmpty &&
        mounted &&
        request == _latestRequest) {
      _providerCounts = counts;
      if (_shownTree != null) _applyTree(_shownTree!);
    }
  }

  Future<Map<String, int>?> _freshProviderCounts() async {
    try {
      return await _repository.fetchCatalogProviderCounts();
    } catch (_) {
      return null;
    }
  }

  void _applyTree(List<AllCategoryModel> roots) {
    final groups = _backendGroups(roots);
    final order = <String>[];
    for (final group in groups) {
      order.add(group.keyName);
      final state = _groupStates.putIfAbsent(
        group.keyName,
        () => _CatalogGroupState(group),
      );
      state.update(group);
    }
    if (!listEquals(_groupOrder.value, order)) _groupOrder.value = order;
  }

  List<_CategoryGroup> _backendGroups(List<AllCategoryModel> roots) {
    final rootBySlug = {for (final root in roots) root.slug: root};
    final groupSlugs = _groups.map((group) => group.keyName).toSet();
    final assignedSlugs = _groups
        .expand((group) => group.items.map((item) => item.slug))
        .toSet();
    final result = <_CategoryGroup>[];
    for (final template in _groups) {
      final parent = rootBySlug[template.keyName];
      final candidates = <AllCategoryModel>[
        if (template.keyName == 'car-care-services' &&
            rootBySlug['car-wash'] != null)
          rootBySlug['car-wash']!,
        ...(parent?.subCategories ?? <AllCategoryModel>[]),
        for (final spec in template.items)
          if (rootBySlug[spec.slug] != null) rootBySlug[spec.slug]!,
        if (template == _groups.last)
          for (final root in roots)
            if (!groupSlugs.contains(root.slug) &&
                !assignedSlugs.contains(root.slug))
              root,
      ];
      final seen = <String>{};
      final children = candidates
          .where((category) => seen.add(category.slug ?? ''))
          .toList();
      if (children.isEmpty) continue;
      result.add(
        _CategoryGroup(
          template.keyName,
          parent?.translated_name ?? parent?.name ?? template.title,
          template.icon,
          [
            for (final child in children)
              _ServiceItem(
                child.slug ?? '',
                child.translated_name ?? child.name ?? '',
                null,
                CategoryModel(
                  id: child.id,
                  name: child.translated_name ?? child.name,
                  slug: child.slug,
                  categoryImage: child.image,
                  backgroundDarkColor: '',
                  backgroundLightColor: '',
                  totalProviders:
                      _providerCounts[child.id ?? '']?.toString() ??
                      child.totalProviders?.toString(),
                  totalServices: child.servicesCount?.toString(),
                ),
              ),
          ],
        ),
      );
    }
    return result;
  }

  void _openGroup(String keyName) {
    final group = _groupStates[keyName];
    if (group == null) return;
    Navigator.push(
      context,
      CupertinoPageRoute<void>(
        builder: (_) => _CategoryGroupScreen(
          title: group.title.value,
          items: [
            for (final key in group.itemOrder.value) group.items[key]!.value,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: UiUtils.getSystemUiOverlayStyle(context: context),
    child: AnnotatedSafeArea(
      isAnnotated: true,
      applyBottomInset: false,
      child: Scaffold(
        appBar: UiUtils.getSimpleAppBar(
          context: context,
          title: 'categories'.translate(context: context),
          fontWeight: FontWeight.w700,
          fontSize: 20,
          elevation: 0,
        ),
        body: ColoredBox(
          color: context.colors.backgroundPrimary,
          child: CustomRefreshIndicator(
            displacment: 12,
            onRefreshCallback: _refresh,
            child: !_hasCatalog
                ? _loadError
                      ? ErrorContainer(
                          errorMessage: 'somethingWentWrong'.translate(
                            context: context,
                          ),
                          onTapRetry: () {
                            setState(() => _loadError = false);
                            _refresh();
                          },
                        )
                      : _loadingList()
                : ValueListenableBuilder<List<String>>(
                    valueListenable: _groupOrder,
                    builder: (context, order, _) => ListView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 8),
                        if (order.isEmpty)
                          SizedBox(
                            height: 240,
                            child: Center(
                              child: CustomText(
                                'noServicesFound'.translate(context: context),
                                color: context.colors.textPrimary,
                              ),
                            ),
                          ),
                        for (final key in order)
                          Padding(
                            key: ValueKey(key),
                            padding: EdgeInsetsDirectional.only(
                              start: 15.rs(context),
                              end: 15.rs(context),
                              bottom: 20,
                            ),
                            child: _groupSection(_groupStates[key]!),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    ),
  );

  Widget _loadingList() => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      const SizedBox(height: 8),
      for (var section = 0; section < 4; section++)
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: 15.rs(context),
            end: 15.rs(context),
            bottom: 20,
          ),
          child: Column(
            children: [
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Color.lerp(
                    context.colors.backgroundPrimary,
                    context.colors.backgroundBrandSubtle,
                    0.4,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    CustomShimmerLoadingContainer(
                      width: 30,
                      height: 30,
                      borderRadius: 13,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: CustomShimmerLoadingContainer(
                          width: 135,
                          height: 16,
                        ),
                      ),
                    ),
                    CustomShimmerLoadingContainer(width: 56, height: 12),
                  ],
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 5.0;
                  final width = (constraints.maxWidth - gap * 3) / 4;
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        for (var index = 0; index < 4; index++) ...[
                          if (index > 0) const SizedBox(width: gap),
                          SizedBox(width: width, child: _loadingCard()),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
    ],
  );

  Widget _loadingCard() => Material(
    color: context.colors.surfacePrimary,
    borderRadius: BorderRadius.circular(15),
    elevation: 2,
    shadowColor: context.colors.textPrimary.withValues(alpha: 0.12),
    child: const SizedBox(
      height: 124,
      child: Padding(
        padding: EdgeInsets.all(4),
        child: Column(
          children: [
            CustomShimmerLoadingContainer(
              height: 58,
              width: double.infinity,
              borderRadius: 12,
            ),
            SizedBox(height: 4),
            Expanded(
              child: Center(
                child: CustomShimmerLoadingContainer(height: 10, width: 52),
              ),
            ),
            CustomShimmerLoadingContainer(
              height: 18,
              width: double.infinity,
              borderRadius: 20,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _groupSection(_CatalogGroupState group) => Column(
    children: [
      Material(
        color: Color.lerp(
          context.colors.backgroundPrimary,
          context.colors.backgroundBrandSubtle,
          0.4,
        ),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openGroup(group.keyName),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: context.colors.backgroundBrand,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    group.icon,
                    color: context.colors.textInverseLight,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ValueListenableBuilder<String>(
                    valueListenable: group.title,
                    builder: (context, title, _) => CustomText(
                      title,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.colors.textPrimary,
                      maxLines: 2,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                CustomText(
                  'viewAll'.translate(context: context),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.colors.textBrand,
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: context.colors.textBrand,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
      ValueListenableBuilder<List<String>>(
        valueListenable: group.itemOrder,
        builder: (context, order, _) => LayoutBuilder(
          builder: (context, constraints) {
            const gap = 5.0;
            final width = (constraints.maxWidth - gap * 3) / 4;
            final showMore =
                group.keyName == 'furniture-other-services' && order.length < 4;
            final visibleCount = order.length >= 4
                ? 4
                : order.length + (showMore ? 1 : 0);
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  for (var index = 0; index < visibleCount; index++) ...[
                    if (index > 0) const SizedBox(width: gap),
                    SizedBox(
                      width: width,
                      child: index < order.length
                          ? ValueListenableBuilder<_DisplayItem>(
                              key: ValueKey(order[index]),
                              valueListenable: group.items[order[index]]!,
                              builder: (context, item, _) =>
                                  _CategoryServiceCard(item: item),
                            )
                          : _MoreServicesCard(
                              onTap: () => _openGroup(group.keyName),
                            ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _CategoryServiceCard extends StatelessWidget {
  const _CategoryServiceCard({required this.item});
  final _DisplayItem item;

  @override
  Widget build(BuildContext context) {
    final model = item.category;
    final count = int.tryParse(model?.totalProviders ?? '');
    final available =
        (count ?? 0) > 0 ||
        (count == null && (int.tryParse(model?.totalServices ?? '') ?? 0) > 0);
    final label = !available
        ? 'comingsoon'.translate(context: context)
        : count == null
        ? '— ${'providers'.translate(context: context)}'
        : '$count ${count == 1 ? 'provider'.translate(context: context) : 'providers'.translate(context: context)}';
    return Material(
      color: context.colors.surfacePrimary,
      borderRadius: BorderRadius.circular(15),
      elevation: 2,
      shadowColor: context.colors.textPrimary.withValues(alpha: 0.12),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: model == null || !available
            ? null
            : () => UiUtils.navigateToCategoryDetails(
                context,
                categoryId: model.id,
                categoryName: model.name,
              ),
        child: SizedBox(
          height: 124,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 58,
                    width: double.infinity,
                    child: item.spec.asset != null
                        ? Image.asset(item.spec.asset!, fit: BoxFit.cover)
                        : model != null
                        ? CustomCachedNetworkImage(
                            networkImageUrl: model.categoryImage ?? '',
                            fit: BoxFit.cover,
                            defaultColourFilter: false,
                          )
                        : Center(
                            child: Icon(
                              Icons.home_repair_service_outlined,
                              color: context.colors.textBrand,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: Center(
                    child: CustomText(
                      item.spec.category != null
                          ? item.spec.title
                          : _label(
                              context,
                              'category${item.spec.slug.replaceAll('-', '')}',
                              item.spec.title,
                            ),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: context.colors.textPrimary,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    color: available
                        ? context.colors.backgroundBrandSubtle
                        : context.colors.backgroundWarningSubtle,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: CustomText(
                    label,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: available
                        ? context.colors.textBrand
                        : context.colors.textWarning,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreServicesCard extends StatelessWidget {
  const _MoreServicesCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surfacePrimary,
    borderRadius: BorderRadius.circular(15),
    elevation: 2,
    shadowColor: context.colors.textPrimary.withValues(alpha: 0.12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: SizedBox(
        height: 124,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              Expanded(
                child: Icon(
                  Icons.dashboard_customize_outlined,
                  color: context.colors.textBrand,
                  size: 32,
                ),
              ),
              CustomText(
                _label(context, 'categoryMoreServices', 'More Services'),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: context.colors.textPrimary,
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: context.colors.backgroundBrandSubtle,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: CustomText(
                  'viewAll'.translate(context: context),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: context.colors.textBrand,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CategoryGroupScreen extends StatelessWidget {
  const _CategoryGroupScreen({required this.title, required this.items});
  final String title;
  final List<_DisplayItem> items;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: UiUtils.getSimpleAppBar(context: context, title: title),
    body: ColoredBox(
      color: context.colors.backgroundPrimary,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: ResponsiveHelper.isTabletDevice(context) ? 5 : 3,
          crossAxisSpacing: 10,
          mainAxisSpacing: 12,
          mainAxisExtent: 124,
        ),
        itemBuilder: (context, index) =>
            _CategoryServiceCard(item: items[index]),
      ),
    ),
  );
}
