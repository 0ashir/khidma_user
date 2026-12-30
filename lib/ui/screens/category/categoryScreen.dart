import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Services tab: search, category chips, one section per top category with
/// its sub-categories as photo cards, and a "custom service" banner.
class CategoryScreen extends StatefulWidget {
  const CategoryScreen({required this.scrollController, final Key? key})
    : super(key: key);
  final ScrollController scrollController;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

String svText(final BuildContext context, final String key) {
  final bool isArabic = Directionality.of(context).name == 'rtl';
  final String text = key.translate(context: context);
  final bool serverOk =
      text.isNotEmpty &&
      text != key &&
      (!isArabic || RegExp('[\u0600-\u06FF]').hasMatch(text));
  if (serverOk) return text;
  final List<String>? pair = _svTexts[key];
  return pair == null ? key : pair[isArabic ? 1 : 0];
}

const Map<String, List<String>> _svTexts = {
  'svTitle': ['Services', 'الخدمات'],
  'svSubtitle': ['Choose the service you need', 'اختر الخدمة التي تحتاجها'],
  'svSearch': ['Search for a service', 'ابحث عن خدمة'],
  'svAll': ['All', 'الكل'],
  'svOther': ['Other', 'أخرى'],
  'svViewAll': ['View All', 'عرض الكل'],
  'svServicesSuffix': ['Services', 'خدمات'],
  'svCustomTitle': ['Need a Custom Service?', 'تحتاج خدمة مخصصة؟'],
  'svCustomBody': [
    "Can't find what you need? Send a request and we'll get the right provider for you.",
    'لم تجد ما تحتاجه؟ أرسل طلبًا وسنجد لك مقدم الخدمة المناسب.',
  ],
  'svCreateRequest': ['Create Request', 'إنشاء طلب'],
  'svEmpty': ['No services found', 'لا توجد خدمات'],
  'svProvider': ['Provider', 'مزوّد خدمة'],
  'svProviders': ['Providers', 'مزوّدي خدمة'],
  'svRetry': ['Try again', 'حاول مرة أخرى'],
};

IconData _iconFor(final String name) {
  final n = name.toLowerCase();
  bool has(final List<String> words) => words.any(n.contains);
  if (has(['car', 'سيار', 'vehicle']))
    return Icons.directions_car_filled_rounded;
  if (has(['wash', 'غسيل'])) return Icons.local_car_wash_outlined;
  if (has(['polish', 'تلميع'])) return Icons.auto_awesome_outlined;
  if (has(['interior', 'داخل'])) return Icons.event_seat_outlined;
  if (has(['sofa', 'كنب'])) return Icons.weekend_outlined;
  if (has(['carpet', 'سجاد'])) return Icons.grid_on_outlined;
  if (has(['ac', 'air', 'تكييف'])) return Icons.ac_unit_outlined;
  if (has(['maid', 'ladies', 'clean', 'تنظيف', 'عامل'])) {
    return Icons.cleaning_services_outlined;
  }
  if (has(['pest', 'حشر'])) return Icons.pest_control_outlined;
  if (has(['plumb', 'سباك'])) return Icons.plumbing_outlined;
  if (has(['electric', 'كهرب'])) return Icons.electrical_services_outlined;
  if (has(['paint', 'دهان'])) return Icons.format_paint_outlined;
  if (has(['home', 'house', 'منزل', 'بيت'])) return Icons.home_rounded;
  if (has(['maint', 'repair', 'صيان'])) return Icons.handyman_outlined;
  return Icons.miscellaneous_services_outlined;
}

IconData _groupIcon(final String key) => switch (key) {
  'car' => Icons.directions_car_filled_rounded,
  'home' => Icons.home_rounded,
  'cleaning' => Icons.cleaning_services_outlined,
  'pest' => Icons.pest_control_outlined,
  'maid' => Icons.person_outline_rounded,
  'plumbing' => Icons.plumbing_outlined,
  'electric' => Icons.electrical_services_outlined,
  'ac' => Icons.ac_unit_outlined,
  'paint' => Icons.format_paint_outlined,
  'tools' => Icons.handyman_outlined,
  'beauty' => Icons.face_retouching_natural_outlined,
  'moving' => Icons.local_shipping_outlined,
  'garden' => Icons.yard_outlined,
  'laundry' => Icons.local_laundry_service_outlined,
  _ => Icons.grid_view_rounded,
};

/// One section on the page: an admin group, or (no groups) a top category.
class _Section {
  _Section({
    required this.id,
    required this.chipLabel,
    required this.title,
    required this.icon,
    required this.items,
    this.category,
  });
  final String id;
  final String chipLabel;
  final String title;
  final IconData icon;
  final List<AllCategoryModel> items;

  /// Set for category sections: "View All" opens this category.
  final AllCategoryModel? category;
}

class _CategoryScreenState extends State<CategoryScreen> {
  final CategoryRepository _repository = CategoryRepository();
  List<AllCategoryModel>? _tree;
  List<ServiceGroupModel> _groups = <ServiceGroupModel>[];
  bool _loading = true;
  bool _error = false;
  String? _selectedId; // null = All
  int _request = 0;
  static const int _maxChips = 4;
  static const String _otherId = '__other__';

  @override
  void initState() {
    super.initState();
    final cached = _repository.cachedCatalogTree();
    if (cached != null && cached.isNotEmpty) {
      _tree = cached;
      _loading = false;
    }
    _groups = _repository.cachedServiceGroups() ?? <ServiceGroupModel>[];
    _refresh();
  }

  Future<void> _refresh() async {
    final request = ++_request;
    // Groups are optional: if they fail, keep the last ones (or none).
    final groupsFuture = _repository
        .fetchServiceGroups()
        .then<List<ServiceGroupModel>?>((g) => g)
        .catchError((_) => null);
    try {
      final fresh = await _repository.fetchCatalogTree();
      final groups = await groupsFuture;
      if (!mounted || request != _request) return;
      setState(() {
        _tree = fresh;
        if (groups != null) _groups = groups;
        _loading = false;
        _error = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = _tree == null || _tree!.isEmpty;
      });
    }
  }

  String _name(final AllCategoryModel c) =>
      (c.translated_name ?? '').isNotEmpty ? c.translated_name! : c.name ?? '';

  void _open(final AllCategoryModel c) {
    UiUtils.navigateToCategoryDetails(
      context,
      categoryId: c.id,
      categoryName: _name(c),
    );
  }

  @override
  Widget build(final BuildContext context) =>
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: UiUtils.getSystemUiOverlayStyle(context: context),
        child: AnnotatedSafeArea(
          isAnnotated: true,
          applyBottomInset: false,
          child: Scaffold(
            backgroundColor: context.colors.backgroundPrimary,
            body: CustomRefreshIndicator(
              displacment: 12,
              onRefreshCallback: _refresh,
              child: CustomScrollView(
                controller: widget.scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _buildHeader()),
                  ..._buildBody(),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height:
                          kBottomNavigationBarHeight.rh(context) +
                          MediaQuery.paddingOf(context).bottom +
                          60,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _buildHeader() => Padding(
    padding: EdgeInsetsDirectional.fromSTEB(
      12,
      14 + MediaQuery.paddingOf(context).top,
      12,
      4,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          svText(context, 'svTitle'),
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: context.colors.textPrimary,
        ),
        const SizedBox(height: 2),
        CustomText(
          svText(context, 'svSubtitle'),
          fontSize: 14,
          color: context.colors.textSecondary,
        ),
        const SizedBox(height: 14),
        _buildSearchBar(),
      ],
    ),
  );

  Widget _buildSearchBar() => CustomInkWellContainer(
    borderRadius: BorderRadius.circular(14),
    onTap: () => Navigator.pushNamed(context, searchCategoriesScreen),
    child: Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: context.colors.backgroundPrimary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.borderDefault),
      ),
      child: Row(
        children: [
          CustomSvgPicture(
            svgImage: AppAssets.search,
            height: 20,
            width: 20,
            color: context.colors.iconSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CustomText(
              svText(context, 'svSearch'),
              fontSize: 14,
              color: context.colors.textTertiary,
              maxLines: 1,
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _buildBody() {
    final tree = _tree;
    if (tree == null || tree.isEmpty) {
      if (_loading) {
        return [SliverToBoxAdapter(child: _buildShimmer())];
      }
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 60),
            child: NoDataFoundWidget(
              titleKey: _error
                  ? 'somethingWentWrong'.translate(context: context)
                  : svText(context, 'svEmpty'),
              showRetryButton: true,
              onTapRetry: () {
                setState(() => _loading = true);
                _refresh();
              },
            ),
          ),
        ),
      ];
    }
    final grouped = _groupSections(tree);
    final sections = grouped ?? _categorySections(tree);
    final bool hasOther = grouped == null && sections.length > _maxChips;
    final chipSections = grouped != null
        ? sections.where((x) => x.id != _otherId).toList()
        : hasOther
        ? sections.take(_maxChips - 1).toList()
        : sections;
    final bool otherChip =
        hasOther || (grouped != null && sections.any((x) => x.id == _otherId));
    final String? selected =
        _selectedId == null ||
            _selectedId == _otherId ||
            sections.any((x) => x.id == _selectedId)
        ? _selectedId
        : null;
    final List<_Section> shown;
    if (selected == null) {
      shown = sections;
    } else if (selected == _otherId) {
      shown = grouped != null
          ? sections.where((x) => x.id == _otherId).toList()
          : sections.skip(chipSections.length).toList();
    } else {
      shown = sections.where((x) => x.id == selected).toList();
    }
    return [
      SliverToBoxAdapter(child: _buildChips(chipSections, otherChip, selected)),
      for (final x in shown)
        SliverToBoxAdapter(child: _buildSection(x, selected)),
      SliverToBoxAdapter(child: _buildCustomBanner()),
    ];
  }

  /// Sections from the admin's Service Groups, or null when there are none
  /// (or none of their categories are in the loaded list).
  List<_Section>? _groupSections(final List<AllCategoryModel> tree) {
    if (_groups.isEmpty) return null;
    final byId = <String, AllCategoryModel>{};
    for (final c in tree) {
      if (c.id != null) byId[c.id!] = c;
      for (final sub in c.subCategories ?? <AllCategoryModel>[]) {
        if (sub.id != null) byId.putIfAbsent(sub.id!, () => sub);
      }
    }
    final bool isArabic = Directionality.of(context).name == 'rtl';
    final String suffix = svText(context, 'svServicesSuffix');
    final used = <String>{};
    final out = <_Section>[];
    for (final g in _groups) {
      final items = [
        for (final id in g.categoryIds)
          if (byId[id] != null) byId[id]!,
      ];
      if (items.isEmpty) continue;
      used.addAll(items.map((c) => c.id!));
      final name = isArabic && g.nameAr.isNotEmpty ? g.nameAr : g.name;
      final String title;
      if (isArabic) {
        title = g.titleAr.isNotEmpty ? g.titleAr : '$suffix $name';
      } else {
        title = g.title.isNotEmpty ? g.title : '$name $suffix';
      }
      out.add(
        _Section(
          id: 'g${g.id}',
          chipLabel: name,
          title: title,
          icon: _groupIcon(g.icon),
          items: items,
        ),
      );
    }
    if (out.isEmpty) return null;
    // Categories the admin did not put in any group stay reachable.
    final rest = tree
        .where(
          (c) =>
              !used.contains(c.id) &&
              !(c.subCategories ?? <AllCategoryModel>[]).any(
                (sub) => used.contains(sub.id),
              ),
        )
        .toList();
    if (rest.isNotEmpty) {
      final other = svText(context, 'svOther');
      out.add(
        _Section(
          id: _otherId,
          chipLabel: other,
          title: isArabic ? '$suffix $other' : '$other $suffix',
          icon: Icons.more_horiz_rounded,
          items: rest,
        ),
      );
    }
    return out;
  }

  /// No groups: one section per top category, its sub-categories as cards.
  List<_Section> _categorySections(final List<AllCategoryModel> tree) {
    final bool isArabic = Directionality.of(context).name == 'rtl';
    final out = <_Section>[];
    for (final c in tree) {
      final children = c.subCategories ?? <AllCategoryModel>[];
      final name = _name(c);
      out.add(
        _Section(
          id: c.id ?? '',
          chipLabel: name,
          title: isArabic || name.toLowerCase().endsWith('services')
              ? name
              : '$name ${svText(context, 'svServicesSuffix')}',
          icon: _iconFor('${c.name} ${c.translated_name}'),
          items: children.isEmpty ? [c] : children,
          category: c,
        ),
      );
    }
    return out;
  }

  Widget _buildChips(
    final List<_Section> sections,
    final bool otherChip,
    final String? selected,
  ) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 6),
    child: SingleChildScrollView(
      clipBehavior: Clip.none,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip(
            label: svText(context, 'svAll'),
            icon: Icons.grid_view_outlined,
            selected: selected == null,
            onTap: () => setState(() => _selectedId = null),
          ),
          for (final x in sections)
            _chip(
              label: x.chipLabel,
              icon: x.icon,
              selected: selected == x.id,
              onTap: () => setState(() => _selectedId = x.id),
            ),
          if (otherChip)
            _chip(
              label: svText(context, 'svOther'),
              icon: Icons.more_horiz_rounded,
              selected: selected == _otherId,
              onTap: () => setState(() => _selectedId = _otherId),
            ),
        ],
      ),
    ),
  );

  Widget _chip({
    required final String label,
    required final IconData icon,
    required final bool selected,
    required final VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 6),
    child: CustomInkWellContainer(
      borderRadius: BorderRadius.circular(100),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 34,
        padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 11),
        decoration: BoxDecoration(
          color: selected
              ? context.colors.backgroundBrand
              : context.colors.backgroundPrimary,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? context.colors.backgroundBrand.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected
                  ? context.colors.iconInverse
                  : context.colors.iconBrand,
            ),
            const SizedBox(width: 5),
            CustomText(
              label,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected
                  ? context.colors.iconInverse
                  : context.colors.textPrimary,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildSection(final _Section section, final String? selected) {
    final items = section.items;
    final visible = selected == null && items.length > 6
        ? items.take(6).toList()
        : items;
    final bool isArabic = Directionality.of(context).name == 'rtl';
    final AllCategoryModel? target = section.category;
    // View All: a category opens itself, a group with one category opens it,
    // a bigger group shows only that group.
    final VoidCallback onViewAll;
    if (target != null) {
      onViewAll = () => _open(target);
    } else if (items.length == 1) {
      onViewAll = () => _open(items.first);
    } else {
      onViewAll = () => setState(() => _selectedId = section.id);
    }
    final bool showViewAll =
        target != null || items.length == 1 || selected != section.id;
    final bool twoUp = items.length == 2;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 14, 12, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: context.colors.backgroundBrand,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  section.icon,
                  size: 17,
                  color: context.colors.iconInverse,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomText(
                  section.title,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: context.colors.textPrimary,
                  maxLines: 1,
                ),
              ),
              if (showViewAll)
                CustomInkWellContainer(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onViewAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        CustomText(
                          svText(context, 'svViewAll'),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.colors.textBrand,
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          isArabic ? Icons.arrow_back : Icons.arrow_forward,
                          size: 16,
                          color: context.colors.iconBrand,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: visible.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: ResponsiveHelper.isTabletDevice(context)
                  ? 4
                  : twoUp
                  ? 2
                  : 3,
              crossAxisSpacing: twoUp ? 8 : 6,
              mainAxisSpacing: 8,
              childAspectRatio: twoUp ? 1.3 : 1.0,
            ),
            itemBuilder: (_, i) => _buildCard(visible[i]),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(final AllCategoryModel c) {
    final String image = c.image ?? '';
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _open(c),
      child: Container(
        decoration: BoxDecoration(
          color: context.colors.backgroundPrimary,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF5B4BDB).withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: image.isEmpty
                  ? ColoredBox(
                      color: context.colors.backgroundBrandSubtle,
                      child: Icon(
                        _iconFor('${c.name} ${c.translated_name}'),
                        size: 32,
                        color: context.colors.iconBrand,
                      ),
                    )
                  : CustomCachedNetworkImage(
                      networkImageUrl: image,
                      fit: BoxFit.cover,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Icon on the same line as the name.
                        Row(
                          children: [
                            Icon(
                              _iconFor('${c.name} ${c.translated_name}'),
                              size: 18,
                              color: context.colors.iconBrand,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: CustomText(
                                _name(c),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: context.colors.textPrimary,
                                maxLines: 1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomBanner() => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 16, 12, 24),
    child: Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 10, 10),
      decoration: BoxDecoration(
        // Same faint tint as the provider page's category bars.
        color: Theme.of(context).brightness == Brightness.dark
            ? context.colors.backgroundBrandSubtle
            : const Color(0xFFF7F6FB),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5B4BDB).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(
            width: 40,
            height: 48,
            child: FittedBox(child: _ClipboardArt()),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: CustomText(
                        svText(context, 'svCustomTitle'),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: context.colors.textPrimary,
                        maxLines: 2,
                        height: 1.15,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    CustomInkWellContainer(
                      borderRadius: BorderRadius.circular(100),
                      onTap: () {
                        if (!HiveRepository.isUserLoggedIn) {
                          UiUtils.showBottomSheet(
                            context: context,
                            enableDrag: true,
                            isScrollControlled: true,
                            useSafeArea: true,
                            child: const LoginRequiredBottomSheet(),
                          );
                          return;
                        }
                        Navigator.pushNamed(
                          context,
                          requestServiceCategorySelectionScreen,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.backgroundBrand,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CustomText(
                              svText(context, 'svCreateRequest'),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: context.colors.iconInverse,
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Directionality.of(context).name == 'rtl'
                                  ? Icons.arrow_back_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 13,
                              color: context.colors.iconInverse,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                CustomText(
                  svText(context, 'svCustomBody'),
                  fontSize: 11,
                  color: context.colors.textSecondary,
                  maxLines: 4,
                  height: 1.2,
                  letterSpacing: -0.1,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// Loading placeholder shaped like the real page: chips, two sections
  /// with a 3-column card grid, then the custom-request box.
  Widget _buildShimmer() {
    Widget bar(final double w, final double h, [final double r = 6]) =>
        CustomShimmerLoadingContainer(width: w, height: h, borderRadius: r);
    Widget section() => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 14, 12, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              bar(22, 22, 11),
              const SizedBox(width: 8),
              bar(150, 16),
              const Spacer(),
              bar(60, 12),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: 6,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: ResponsiveHelper.isTabletDevice(context) ? 4 : 3,
              crossAxisSpacing: 6,
              mainAxisSpacing: 8,
              childAspectRatio: 1.0,
            ),
            itemBuilder: (_, _) =>
                const CustomShimmerLoadingContainer(borderRadius: 14),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 6),
          child: Row(
            children: [
              for (final w in const [62.0, 96.0, 100.0, 76.0])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: bar(w, 34, 100),
                ),
            ],
          ),
        ),
        section(),
        section(),
        const Padding(
          padding: EdgeInsetsDirectional.fromSTEB(12, 16, 12, 24),
          child: CustomShimmerLoadingContainer(height: 76, borderRadius: 20),
        ),
      ],
    );
  }
}

/// Purple clipboard with three green ticks, as in the design sample.
class _ClipboardArt extends StatelessWidget {
  const _ClipboardArt();

  @override
  Widget build(final BuildContext context) {
    final Color brand = context.colors.backgroundBrand;
    Widget row() => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: const Color(0xFF34C759),
              borderRadius: BorderRadius.circular(2.5),
            ),
            child: const Icon(Icons.check, size: 7, color: Colors.white),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 3,
              decoration: BoxDecoration(
                color: brand.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
    return Transform.rotate(
      angle: -0.14,
      child: SizedBox(
        width: 50,
        height: 60,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned.fill(
              top: 5,
              child: Container(
                padding: const EdgeInsets.fromLTRB(5, 9, 5, 5),
                decoration: BoxDecoration(
                  color: brand,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: brand.withValues(alpha: 0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(5, 3, 5, 1),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [row(), row(), row()],
                  ),
                ),
              ),
            ),
            Container(
              width: 20,
              height: 10,
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  Colors.black.withValues(alpha: 0.15),
                  brand,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
