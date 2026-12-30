import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/widgets/animation/slide_animation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'widgets/providerDetails/providerDetailsShimmer.dart';
import 'widgets/providerDetails/providerGalleryTab.dart';
import 'package:e_demand/ui/widgets/SliderPromoCode.dart';

import 'widgets/services/providerServiceTile.dart';

enum ProviderDetailsParamType { slug, id }

class ProviderDetailsScreen extends StatefulWidget {
  const ProviderDetailsScreen({
    required this.providerIDOrSlug,
    final Key? key,
    required this.type,
    this.initialCategoryId,
    this.initialCategoryName,
  }) : super(key: key);
  final String providerIDOrSlug;
  final ProviderDetailsParamType type;

  /// Category context from navigation; the profile itself opens on All.
  final String? initialCategoryId;
  final String? initialCategoryName;

  @override
  State<ProviderDetailsScreen> createState() => _ProviderDetailsScreenState();

  static Route route(final RouteSettings routeSettings) {
    final Map arguments = routeSettings.arguments as Map;
    return CupertinoPageRoute(
      builder: (final context) => MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) => ProviderDetailsAndServiceCubit(
              ServiceRepository(),
              ProviderRepository(),
            ),
          ),
          BlocProvider(
            create: (context) => SearchProviderServicesCubit(
              serviceRepository: ServiceRepository(),
            ),
          ),
        ],
        child: ProviderDetailsScreen(
          providerIDOrSlug: arguments["providerId"],
          type: arguments['type'] ?? ProviderDetailsParamType.id,
          initialCategoryId: arguments['categoryId']?.toString(),
          initialCategoryName: arguments['categoryName']?.toString(),
        ),
      ),
    );
  }
}

class _ProviderDetailsScreenState extends State<ProviderDetailsScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late TabController _tabController = TabController(length: 4, vsync: this);

  List<String> tabLabels = ['services', 'about', 'gallery', 'review'];

  int selectedIndex = 0;

  String? _selectedCategoryId;
  String? _selectedCategoryName;
  Future<List<AllCategoryModel>>? _providerCategoriesFuture;
  final Map<String, String> _translatedCategoryNames = {};
  ServiceFilterModel? _serviceFilter;

  ScrollController _serviceListScrollController = ScrollController();

  bool _showBackToTop = false;

  final GlobalKey _providerMenuButtonKey = GlobalKey();
  final Map<String, String> _categoryImages = {};

  static const double _toolbarHeight = 64;
  static const double _tabsHeight = 48;
  static const double _filterRowHeight = 52;

  late final bool isTablet = ResponsiveHelper.isTablet(context);

  @override
  void initState() {
    super.initState();

    fetchProviderDetailsAndServices();

    _tabController.addListener(() {
      if (_tabController.indexIsChanging ||
          _tabController.index != selectedIndex) {
        setState(() {
          selectedIndex = _tabController.index;
        });
      }
    });

    _serviceListScrollController.addListener(_handleBackToTopVisibility);
  }

  void _handleBackToTopVisibility() {
    final bool shouldShow =
        _serviceListScrollController.hasClients &&
        _serviceListScrollController.offset > 300;
    if (shouldShow != _showBackToTop) {
      setState(() => _showBackToTop = shouldShow);
    }
  }

  void _scrollBackToTop() {
    _serviceListScrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  void serviceListScrollController() {
    if (mounted &&
        !context.read<ProviderDetailsAndServiceCubit>().hasMoreServices()) {
      return;
    }
    // nextPageTrigger will have a value equivalent to 70% of the list size.
    final nextPageTrigger =
        0.7 * _serviceListScrollController.position.maxScrollExtent;

    // _scrollController fetches the next paginated data when the current position of the user on the screen has surpassed
    if (_serviceListScrollController.position.pixels > nextPageTrigger) {
      if (mounted) {
        context.read<ProviderDetailsAndServiceCubit>().fetchMoreServices(
          providerId: widget.providerIDOrSlug,
          type: widget.type,
        );
      }
    }
  }

  void fetchProviderDetailsAndServices() {
    context
        .read<ProviderDetailsAndServiceCubit>()
        .fetchProviderDetailsAndServices(
          providerId: widget.providerIDOrSlug,
          type: widget.type,
          categoryId: _selectedCategoryId,
          filter: _serviceFilter,
        );
    context.read<ReviewCubit>().fetchReview(
      providerId: widget.providerIDOrSlug,
      type: widget.type,
    );
    context.read<GetAllPromocodesCubit>().getAllPromocodes(
      providerIdOrSlug: widget.providerIDOrSlug,
      type: widget.type,
    );
  }

  Widget _floatingCircleButton({
    required String icon,
    required VoidCallback onTap,
    Key? key,
  }) {
    return CustomInkWellContainer(
      key: key,
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: CustomSvgPicture(
          svgImage: icon,
          color: context.colors.textPrimary,
          height: 24,
          width: 24,
        ),
      ),
    );
  }

  /// Logo, name (+ verified tick) and rating, as in the toolbar of the design.
  Widget _providerTitle(Providers p) {
    final String rating = p.ratings ?? '0.0';
    final bool hasRating = (double.tryParse(rating) ?? 0) > 0;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: context.colors.borderMuted),
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomCachedNetworkImage(
            networkImageUrl: p.image ?? '',
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            avoideResponsive: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: CustomText(
                      p.translatedCompanyName ?? p.companyName ?? '',
                      maxLines: 1,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.colors.textPrimary,
                    ),
                  ),
                  if (p.isVerified == true) ...[
                    const SizedBox(width: 4),
                    CustomSvgPicture(
                      avoideResponsive: true,
                      svgImage: AppAssets.verified,
                      height: 16,
                      width: 16,
                      color: context.colors.iconBrand,
                    ),
                  ],
                ],
              ),
              if (hasRating)
                GestureDetector(
                  onTap: () => Navigator.pushNamed(
                    context,
                    reviewScreen,
                    arguments: {'providerDetails': p},
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 17, color: Color(0xFFFFB300)),
                      const SizedBox(width: 2),
                      CustomText(
                        (double.tryParse(rating) ?? 0).toStringAsFixed(1),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.colors.textPrimary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: CustomText(
                          '(${pdText(context, 'pdReviewsCount', {'n': p.numberOfRatings ?? '0'})})',
                          maxLines: 1,
                          fontSize: 12,
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chatButton(Providers p) {
    if (p.isPreBookingChatAllowed != "1" || HiveRepository.getUserToken == '') {
      return const SizedBox.shrink();
    }
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(999),
      onTap: () => Navigator.pushNamed(
        context,
        chatMessages,
        arguments: {
          "chatUser": ChatUser(
            id: p.providerId ?? "",
            name: p.translatedCompanyName.toString(),
            translatedName: p.translatedCompanyName.toString(),
            chatUserType: ChatUserType.providerEnquiry,
            partnerId: p.providerId ?? "",
            unReadChats: 0,
            profile: p.image,
          ),
        },
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: CustomSvgPicture(
          svgImage: AppAssets.chat,
          color: context.colors.textPrimary,
          avoideResponsive: true,
          height: 22,
          width: 22,
        ),
      ),
    );
  }

  Future<void> _showCategoriesBottomSheet() async {
    final ProviderDetailsAndServiceState cubitState = context
        .read<ProviderDetailsAndServiceCubit>()
        .state;
    if (cubitState is! ProviderDetailsAndServiceFetchSuccess) {
      return;
    }

    final Object? result = await UiUtils.showBottomSheet(
      context: context,
      enableDrag: true,
      isScrollControlled: true,
      useSafeArea: true,
      child: CategoriesBottomSheet(
        providerId: cubitState.providerDetails.providerId ?? '',
      ),
    );

    if (result is AllCategoryModel && mounted) {
      setState(() {
        _selectedCategoryId = result.id;
        _selectedCategoryName = result.translated_name;
      });
      context.read<ProviderDetailsAndServiceCubit>().fetchFilteredServices(
        providerId: widget.providerIDOrSlug,
        type: widget.type,
        filter: _serviceFilter,
        categoryId: result.id,
      );
    }
  }

  void _clearCategoryFilter() {
    setState(() {
      _selectedCategoryId = null;
      _selectedCategoryName = null;
    });
    context.read<ProviderDetailsAndServiceCubit>().fetchFilteredServices(
      providerId: widget.providerIDOrSlug,
      type: widget.type,
      filter: _serviceFilter,
      categoryId: '',
    );
  }

  void _selectProfileSubcategory(AllCategoryModel category) {
    final id = category.id;
    if (id == null || id.isEmpty || id == _selectedCategoryId) return;
    setState(() {
      _selectedCategoryId = id;
      _selectedCategoryName = category.translated_name ?? category.name;
    });
    context.read<ProviderDetailsAndServiceCubit>().fetchFilteredServices(
      providerId: widget.providerIDOrSlug,
      type: widget.type,
      filter: _serviceFilter,
      categoryId: id,
    );
  }

  List<AllCategoryModel> _offeredSubcategories(
    List<AllCategoryModel> categories,
  ) {
    final result = <AllCategoryModel>[];
    void visit(AllCategoryModel category) {
      final children = category.subCategories ?? const <AllCategoryModel>[];
      if (children.isEmpty) {
        if ((category.servicesCount ?? 0) > 0 &&
            category.id != null &&
            category.id!.isNotEmpty) {
          result.add(category);
        }
      } else {
        for (final child in children) visit(child);
      }
    }

    for (final category in categories) visit(category);
    return result;
  }

  void _rememberTranslatedCategoryNames(List<AllCategoryModel> categories) {
    void visit(AllCategoryModel category) {
      final id = category.id;
      final name = category.translated_name;
      if (id != null && name != null && name.isNotEmpty) {
        _translatedCategoryNames[id] = name;
      }
      if (id != null && (category.image ?? '').isNotEmpty) {
        _categoryImages[id] = category.image!;
      }
      for (final child
          in category.subCategories ?? const <AllCategoryModel>[]) {
        visit(child);
      }
    }

    for (final category in categories) visit(category);
    if (mounted) setState(() {});
  }

  Widget _allServicesCard(bool selected) {
    final Color brand = context.colors.backgroundBrand;
    return Container(
      width: 74,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [brand, Color.lerp(brand, Colors.black, 0.2)!],
        ),
        border: Border.all(
          color: selected ? brand : Colors.transparent,
          width: 2,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.grid_view_rounded, color: Colors.white, size: 26),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              pdText(context, 'pdAllServices'),
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryCard(AllCategoryModel category, bool selected) {
    return Container(
      width: 74,
      decoration: BoxDecoration(
        color: context.colors.backgroundPrimary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected
              ? context.colors.backgroundBrand
              : context.colors.borderMuted,
          width: selected ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          CustomCachedNetworkImage(
            networkImageUrl: category.image ?? '',
            height: 54,
            width: 74,
            fit: BoxFit.cover,
            avoideResponsive: true,
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: CustomText(
                  category.translated_name ?? category.name ?? '',
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? context.colors.textBrand
                      : context.colors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Categories" title with "View All", then All Services + the provider's subcategories.
  Widget _providerSubcategoryBar(BuildContext context) {
    return FutureBuilder<List<AllCategoryModel>>(
      future: _providerCategoriesFuture,
      builder: (context, snapshot) {
        final subcategories = _offeredSubcategories(snapshot.data ?? const []);
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: CustomText(
                        'categories'.translate(context: context),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: context.colors.textPrimary,
                      ),
                    ),
                    CustomInkWellContainer(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _showCategoriesBottomSheet,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CustomText(
                              'viewAll'.translate(context: context),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.colors.textBrand,
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Directionality.of(context).name == 'rtl'
                                  ? Icons.arrow_back_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 18,
                              color: context.colors.textBrand,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 86,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: subcategories.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final isAll = index == 0;
                    final category = isAll ? null : subcategories[index - 1];
                    final selected = isAll
                        ? _selectedCategoryId == null
                        : _selectedCategoryId == category?.id;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: isAll
                          ? () {
                              if (_selectedCategoryId != null) _clearCategoryFilter();
                            }
                          : () => _selectProfileSubcategory(category!),
                      child: isAll
                          ? _allServicesCard(selected)
                          : _categoryCard(category!, selected),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showFilterBottomSheet() async {
    final ProviderDetailsAndServiceState cubitState = context
        .read<ProviderDetailsAndServiceCubit>()
        .state;
    final double maxPrice = cubitState is ProviderDetailsAndServiceFetchSuccess
        ? (cubitState.serviceMaxPrice ?? 2000.0)
        : 2000.0;
    final double minPrice = cubitState is ProviderDetailsAndServiceFetchSuccess
        ? (cubitState.serviceMinPrice ?? 0.0)
        : 0.0;

    final Object? result = await UiUtils.showBottomSheet(
      context: context,
      enableDrag: true,
      isScrollControlled: true,
      useSafeArea: true,
      child: FilterBottomSheet(
        maxPrice: maxPrice,
        minPrice: minPrice,
        currentFilter: _serviceFilter,
      ),
    );

    if (result is ServiceFilterModel && mounted) {
      final ServiceFilterModel? newFilter = result.isEmpty ? null : result;
      setState(() {
        _serviceFilter = newFilter;
      });
      context.read<ProviderDetailsAndServiceCubit>().fetchFilteredServices(
        providerId: widget.providerIDOrSlug,
        type: widget.type,
        filter: newFilter,
        categoryId: _selectedCategoryId,
      );
    }
  }

  void _clearServiceFilter() {
    setState(() {
      _serviceFilter = null;
    });
    context.read<ProviderDetailsAndServiceCubit>().fetchFilteredServices(
      providerId: widget.providerIDOrSlug,
      type: widget.type,
      filter: null,
      categoryId: _selectedCategoryId,
    );
  }

  Widget _backToTopButton(BuildContext context) {
    return CustomInkWellContainer(
      onTap: _scrollBackToTop,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsetsDirectional.all(8),
        decoration: BoxDecoration(
          color: context.colors.backgroundInverse,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: context.colors.overlayFooterShadow,
              blurRadius: 8,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Icon(
              Icons.arrow_upward,
              color: context.colors.iconInverse,
              size: 16,
            ),
            // CustomSvgPicture(
            //   avoideResponsive: true,
            //   svgImage: AppAssets.upArrow,
            //   height: 16,
            //   width: 16,
            //   color: context.colors.iconInverse,
            // ),
            CustomText(
              'backToTop'.translate(context: context),
              fontSize: 12,
              color: context.colors.textInverseDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _providerMenuRow({required String icon, required String label}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          CustomContainer(
            color: context.colors.backgroundSecondary,
            shape: BoxShape.circle,
            padding: const EdgeInsets.all(8),
            child: CustomSvgPicture(
              svgImage: icon,
              width: 24,
              height: 24,
              color: context.colors.textPrimary,
              avoideResponsive: true,
            ),
          ),
          CustomText(label, fontSize: 14, color: context.colors.textPrimary),
        ],
      ),
    );
  }

  void _showProviderMenu({required Providers providerDetails}) {
    final RenderBox? button =
        _providerMenuButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    if (button == null) {
      return;
    }
    final RelativeRect position = RelativeRect.fromRect(
      Rect.fromPoints(
        button.localToGlobal(
          Offset(0, button.size.height + 8),
          ancestor: overlay,
        ),
        button.localToGlobal(
          button.size.bottomRight(const Offset(0, 8)),
          ancestor: overlay,
        ),
      ),
      Offset.zero & overlay.size,
    );

    showMenu<int>(
      context: context,
      position: position,
      color: context.colors.backgroundPrimary,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      items: [
        PopupMenuItem<int>(
          value: 0,
          padding: EdgeInsets.zero,
          child: _providerMenuRow(
            icon: AppAssets.drShare,
            label: "share".translate(context: context),
          ),
        ),
        PopupMenuItem<int>(
          enabled: false,
          height: 1,
          padding: EdgeInsets.zero,
          child: Container(height: 1, color: context.colors.borderMuted),
        ),
        PopupMenuItem<int>(
          padding: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                CustomContainer(
                  color: context.colors.backgroundSecondary,
                  shape: BoxShape.circle,
                  padding: const EdgeInsets.all(8),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: BookMarkIcon(providerData: providerDetails),
                  ),
                ),
                CustomText(
                  "bookmark".translate(context: context),
                  fontSize: 14,
                  color: context.colors.textPrimary,
                ),
              ],
            ),
          ),
        ),
      ],
    ).then((value) {
      if (value == 0) {
        _handleShareButtonClick(providerDetails: providerDetails);
      }
    });
  }

  // Same pill style as the Services tab category chips.
  Widget _quickFilterChip({
    Widget? leading,
    required String label,
    VoidCallback? onTap,
    bool isSelected = false,
  }) {
    final Color brand = context.colors.backgroundBrand;
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(100),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 34,
        padding: EdgeInsets.symmetric(horizontal: isSelected ? 14 : 11),
        decoration: BoxDecoration(
          color: isSelected ? brand : context.colors.backgroundPrimary,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? brand.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              isSelected
                  ? ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        context.colors.iconInverse,
                        BlendMode.srcIn,
                      ),
                      child: leading,
                    )
                  : leading,
              const SizedBox(width: 5),
            ],
            CustomText(
              label,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isSelected
                  ? context.colors.iconInverse
                  : context.colors.textPrimary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickFilterRow() {
    final bool isFilterActive =
        _serviceFilter != null && !_serviceFilter!.isEmpty;
    final bool isTopRated = _serviceFilter?.sortBy == ServiceSortBy.topRated;
    final bool isDoorstep =
        _serviceFilter?.serviceMode == ServiceModeFilter.atDoorstep;
    final bool isPayLater = _serviceFilter?.payLaterAllowed ?? false;

    void _toggleServiceMode(ServiceModeFilter mode) {
      final bool isActive = _serviceFilter?.serviceMode == mode;
      final ServiceFilterModel? updatedFilter;
      if (isActive) {
        final cleared = _serviceFilter?.copyWith(clearServiceMode: true);
        updatedFilter = (cleared != null && !cleared.isEmpty) ? cleared : null;
      } else {
        updatedFilter = (_serviceFilter ?? const ServiceFilterModel()).copyWith(
          serviceMode: mode,
        );
      }
      setState(() {
        _serviceFilter = updatedFilter;
      });
      context.read<ProviderDetailsAndServiceCubit>().fetchFilteredServices(
        providerId: widget.providerIDOrSlug,
        type: widget.type,
        filter: updatedFilter,
        categoryId: _selectedCategoryId,
      );
    }

    void _togglePayLater() {
      final ServiceFilterModel? updatedFilter;
      if (isPayLater) {
        final toggled = (_serviceFilter ?? const ServiceFilterModel()).copyWith(
          payLaterAllowed: false,
        );
        updatedFilter = toggled.isEmpty ? null : toggled;
      } else {
        updatedFilter = (_serviceFilter ?? const ServiceFilterModel()).copyWith(
          payLaterAllowed: true,
        );
      }
      setState(() {
        _serviceFilter = updatedFilter;
      });
      context.read<ProviderDetailsAndServiceCubit>().fetchFilteredServices(
        providerId: widget.providerIDOrSlug,
        type: widget.type,
        filter: updatedFilter,
        categoryId: _selectedCategoryId,
      );
    }

    return Container(
      width: double.infinity,
      height: _filterRowHeight,
      color: context.colors.backgroundPrimary,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            _quickFilterChip(
              leading: CustomSvgPicture(
                avoideResponsive: true,
                svgImage: AppAssets.sortFilter,
                height: 16,
                width: 16,
                color: context.colors.textPrimary,
              ),
              label: "filter".translate(context: context),
              isSelected: isFilterActive,
              onTap: _showFilterBottomSheet,
            ),
            const CustomSizedBox(width: 6),
            _quickFilterChip(
              leading: const Icon(Icons.star_rounded, size: 17, color: Color(0xFFFFB300)),
              label: "topRated".translate(context: context),
              isSelected: isTopRated,
              onTap: () {
                final ServiceFilterModel? updatedFilter;
                if (isTopRated) {
                  final cleared = _serviceFilter?.copyWith(clearSort: true);
                  updatedFilter = (cleared != null && !cleared.isEmpty)
                      ? cleared
                      : null;
                } else {
                  updatedFilter = (_serviceFilter ?? const ServiceFilterModel())
                      .copyWith(sortBy: ServiceSortBy.topRated);
                }
                setState(() {
                  _serviceFilter = updatedFilter;
                });
                context
                    .read<ProviderDetailsAndServiceCubit>()
                    .fetchFilteredServices(
                      providerId: widget.providerIDOrSlug,
                      type: widget.type,
                      filter: updatedFilter,
                      categoryId: _selectedCategoryId,
                    );
              },
            ),
            const CustomSizedBox(width: 6),
            _quickFilterChip(
              leading: Icon(Icons.home_outlined, size: 17, color: context.colors.iconBrand),
              label: "doorstep".translate(context: context),
              isSelected: isDoorstep,
              onTap: () => _toggleServiceMode(ServiceModeFilter.atDoorstep),
            ),
            const CustomSizedBox(width: 6),
            _quickFilterChip(
              leading: Icon(Icons.credit_card_rounded, size: 17, color: context.colors.iconBrand),
              label: "payLater".translate(context: context),
              isSelected: isPayLater,
              onTap: _togglePayLater,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _serviceListScrollController.removeListener(_handleBackToTopVisibility);
    _serviceListScrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    super.build(context);
    return AnnotatedSafeArea(
      isAnnotated: true,
      applyBottomInset: false,
      child: Scaffold(
        bottomNavigationBar: const BannerAdWidget(applyBottomInset: true),
        body: UiUtils.restoreBottomInset(
          inset: MediaQuery.viewPaddingOf(context).bottom,
          child: BlocBuilder<SystemSettingCubit, SystemSettingState>(
            builder: (context, SystemSettingState systemSettingState) {
              if (systemSettingState is! SystemSettingFetchSuccess) {
                return ProviderDetailsShimmer(tabCount: tabLabels.length);
              }
              return BlocBuilder<CartCubit, CartState>(
                builder: (final BuildContext context, final CartState state) => BlocConsumer<ProviderDetailsAndServiceCubit, ProviderDetailsAndServiceState>(
                  listener: (final context, final state) {
                    if (state is ProviderDetailsAndServiceFetchSuccess &&
                        state.providerDetails.isBookmark == '1' &&
                        !context.read<BookmarkCubit>().isPartnerBookmark(
                          state.providerDetails.providerId ?? '',
                        )) {
                      context.read<BookmarkCubit>().addBookmark(
                        state.providerDetails,
                      );
                    }
                  },
                  builder: (final context, final state) {
                    if (state is ProviderDetailsAndServiceFetchFailure) {
                      return Center(
                        child: ErrorContainer(
                          showRetryButton: true,
                          onTapRetry: () {
                            fetchProviderDetailsAndServices();
                          },
                          errorMessage: state.errorMessage.translate(
                            context: context,
                          ),
                        ),
                      );
                    } else if (state is ProviderDetailsAndServiceFetchSuccess) {
                      if (_providerCategoriesFuture == null &&
                          (state.providerDetails.providerId ?? '').isNotEmpty) {
                        _providerCategoriesFuture = CategoryRepository()
                            .fetchAllCategory(
                              providerId: state.providerDetails.providerId,
                            )
                            .then((value) {
                              final categories = List<AllCategoryModel>.from(
                                value,
                              );
                              _rememberTranslatedCategoryNames(categories);
                              return categories;
                            });
                      }
                      final GetAllPromocodesState promocodeState = context
                          .watch<GetAllPromocodesCubit>()
                          .state;
                      final List<Promocode> promocodeList =
                          promocodeState is GetAllPromocodesFetchSuccess
                          ? promocodeState.promocodeList
                          : <Promocode>[];
                      final double bottomHeight =
                          _tabsHeight +
                          (selectedIndex == 0 ? _filterRowHeight : 0);
                      final Providers provider = state.providerDetails;

                      final CartState cartState = context
                          .watch<CartCubit>()
                          .state;
                      final bool showsAddToCartBar =
                          cartState is CartFetchSuccess &&
                          cartState.cartData.providerId ==
                              widget.providerIDOrSlug;
                      final bool showsOtherProviderCartBar =
                          cartState is CartFetchSuccess &&
                          (cartState.cartData.cartDetails ?? []).isNotEmpty &&
                          cartState.cartData.providerId !=
                              widget.providerIDOrSlug;

                      return Stack(
                        children: [
                          NestedScrollView(
                            physics: const ClampingScrollPhysics(),
                            controller: _serviceListScrollController,
                            headerSliverBuilder:
                                (
                                  final BuildContext context,
                                  final bool innerBoxIsScrolled,
                                ) => <Widget>[
                                  SliverAppBar(
                                    pinned: true,
                                    elevation: 0,
                                    scrolledUnderElevation: 0,
                                    toolbarHeight: _toolbarHeight,
                                    backgroundColor:
                                        context.colors.backgroundPrimary,
                                    surfaceTintColor:
                                        context.colors.backgroundPrimary,
                                    systemOverlayStyle:
                                        const SystemUiOverlayStyle(
                                          statusBarColor: Colors.transparent,
                                        ),
                                    titleSpacing: 0,
                                    leading: IconButton(
                                      onPressed: () => Navigator.pop(context),
                                      icon: Icon( Directionality.of(context).name == 'rtl'
                                            ? Icons.arrow_forward_rounded
                                            : Icons.arrow_back_rounded,
                                        color: context.colors.textPrimary,
                                      ),
                                    ),
                                    title: _providerTitle(provider),
                                    actions: [
                                      _chatButton(provider),
                                      _floatingCircleButton(
                                        icon: AppAssets.search,
                                        onTap: () {
                                          Navigator.pushNamed(
                                            context,
                                            providerServiceSearchScreen,
                                            arguments: {
                                              'providerId':
                                                  provider.providerId ?? "0",
                                              'type': widget.type,
                                              'isProviderAvailableAtLocation':
                                                  provider
                                                      .isAvailableAtLocation ??
                                                  '1',
                                              'searchCubit': context
                                                  .read<
                                                    SearchProviderServicesCubit
                                                  >(),
                                            },
                                          );
                                        },
                                      ),
                                      _floatingCircleButton(
                                        key: _providerMenuButtonKey,
                                        icon: AppAssets.menu,
                                        onTap: () => _showProviderMenu(
                                          providerDetails: provider,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    bottom: PreferredSize(
                                      preferredSize: Size(
                                        double.infinity,
                                        bottomHeight,
                                      ),
                                      child: Container(
                                        color: context.colors.backgroundPrimary,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            SizedBox(
                                              height: _tabsHeight,
                                              child: TopRoundedUnderlineTabBar(
                                                border: Border(
                                                  bottom: BorderSide(
                                                    color: context
                                                        .colors
                                                        .borderMuted,
                                                    width: 1,
                                                  ),
                                                ),
                                                controller: _tabController,
                                                labelPadding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                    ),
                                                tabs: tabLabels
                                                    .map(
                                                      (e) => Text(
                                                        e.translate(
                                                          context: context,
                                                        ),
                                                      ),
                                                    )
                                                    .toList(),
                                              ),
                                            ),
                                            if (selectedIndex == 0)
                                              _quickFilterRow(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (selectedIndex == 0)
                                    SliverToBoxAdapter(
                                      child: Container(
                                        color: context.colors.backgroundPrimary,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (promocodeList.isNotEmpty)
                                              Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      16,
                                                      12,
                                                      16,
                                                      0,
                                                    ),
                                                child: SliderPromocode(
                                                  height: 50.rh(context),
                                                  promocode: promocodeList,
                                                  calculatedWidth:
                                                      context.screenWidth - 32,
                                                ),
                                              ),
                                            _providerSubcategoryBar(context),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                            body: TabBarView(
                              controller: _tabController,
                              physics: const BouncingScrollPhysics(),
                              children: [
                                ProviderServicesContainer(
                                  isProviderAvailableAtLocation:
                                      state
                                          .providerDetails
                                          .isAvailableAtLocation ??
                                      '1',
                                  providerID:
                                      state.providerDetails.providerId ?? "0",
                                  selectedCategoryId: _selectedCategoryId,
                                  selectedCategoryName: _selectedCategoryName,
                                  translatedCategoryNames:
                                      _translatedCategoryNames,
                                  categoryImages: _categoryImages,
                                  onClearCategoryFilter: _clearCategoryFilter,
                                  filter: _serviceFilter,
                                  onClearFilter: _clearServiceFilter,
                                ),
                                SlideAnimationScope(
                                  builder: (context, controller) =>
                                      SlideAnimation(
                                        position: 0,
                                        itemCount: 1,
                                        slideDirection:
                                            SlideDirection.fromBottom,
                                        animationController: controller,
                                        child: AboutProviderContainer(
                                          providerDetails:
                                              state.providerDetails,
                                        ),
                                      ),
                                ),
                                SlideAnimationScope(
                                  builder: (context, controller) =>
                                      SlideAnimation(
                                        position: 0,
                                        itemCount: 1,
                                        slideDirection:
                                            SlideDirection.fromBottom,
                                        animationController: controller,
                                        child: ProviderGalleryTab(
                                          images:
                                              state
                                                  .providerDetails
                                                  .otherImagesOfTheService ??
                                              [],
                                        ),
                                      ),
                                ),
                                SlideAnimationScope(
                                  builder: (context, controller) =>
                                      SlideAnimation(
                                        position: 0,
                                        itemCount: 1,
                                        slideDirection:
                                            SlideDirection.fromBottom,
                                        animationController: controller,
                                        child: ReviewContent(
                                          providerDetails:
                                              state.providerDetails,
                                          bottomInset: MediaQuery.viewPaddingOf(
                                            context,
                                          ).bottom,
                                        ),
                                      ),
                                ),
                              ],
                            ),
                          ),
                          if (showsAddToCartBar)
                            PositionedDirectional(
                              start: 0,
                              end: 0,
                              bottom: MediaQuery.viewPaddingOf(context).bottom,
                              child: const AddToCartComtainer(),
                            ),
                          if (showsOtherProviderCartBar)
                            PositionedDirectional(
                              start: 0,
                              end: 0,
                              bottom: 0,
                              child: CartSubDetailsContainer(
                                providerID: state.providerDetails.providerId,
                              ),
                            ),
                          if (_showBackToTop && selectedIndex == 0)
                            PositionedDirectional(
                              start: 0,
                              end: 0,
                              top:
                                  MediaQuery.paddingOf(context).top +
                                  _toolbarHeight +
                                  bottomHeight +
                                  8,
                              child: Center(child: _backToTopButton(context)),
                            ),
                        ],
                      );
                    }
                    return ProviderDetailsShimmer(tabCount: tabLabels.length);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;

  //to prevent multi-taps
  bool isSharing = false;

  Future<void> _handleShareButtonClick({
    required Providers providerDetails,
  }) async {
    if (isSharing) {
      return;
    }
    isSharing = true;
    ClarityService.logAction(ClarityActions.serviceDetailShareTapped, {
      'provider_id': providerDetails.id ?? '',
      'provider_name':
          providerDetails.translatedCompanyName ??
          providerDetails.companyName ??
          '',
    });
    final String shareURL =
        '$deepLinkDomain/provider-details/${providerDetails.slug}?lang=${HiveRepository.getCurrentLanguage()!.languageCode}&lat=${HiveRepository.getLatitude}&lng=${HiveRepository.getLongitude}&share=true';
    await UiUtils.share(context: context, shareURL, subject: "Share Provider");
    isSharing = false;
  }
}
