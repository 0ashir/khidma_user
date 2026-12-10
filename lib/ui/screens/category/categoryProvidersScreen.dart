import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/screens/category/widgets/bookingModeToggle.dart';
import 'package:e_demand/ui/screens/homeScreen/widgets/homeHeader.dart'
    show homeText;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class CategoryProvidersScreen extends StatefulWidget {
  const CategoryProvidersScreen({
    required this.categoryId,
    required this.categoryName,
    super.key,
  });

  final String categoryId;
  final String categoryName;

  static Route route(final RouteSettings routeSettings) {
    final Map arguments = routeSettings.arguments as Map;
    return CupertinoPageRoute(
      builder: (final _) => BlocProvider<SubCategoryAndProviderCubit>(
        create: (final _) => SubCategoryAndProviderCubit(
          subCategoryRepository: SubCategoryRepository(),
          providerRepository: ProviderRepository(),
        ),
        child: CategoryProvidersScreen(
          categoryId: arguments['categoryId']?.toString() ?? '',
          categoryName: arguments['categoryName']?.toString() ?? '',
        ),
      ),
    );
  }

  @override
  State<CategoryProvidersScreen> createState() =>
      _CategoryProvidersScreenState();
}

class _CategoryProvidersScreenState extends State<CategoryProvidersScreen> {
  final TextEditingController _mapSearchController = TextEditingController();
  ProviderFilterModel? _filter;
  bool _availableTodayOnly = false;
  bool _under1HourOnly = false;

  final List<SubCategory> _drillPath = [];

  String? _selectedLeafSubCategoryId;
  String? _selectedLeafSubCategoryName;
  SubCategoryAndProviderFetchSuccess? _lastProvidersSuccess;

  /// Empty Instant list: providers with their first free slot from tomorrow.
  List<Providers>? _nextAvailable;
  bool _nextLoading = false;
  String? _nextKey;

  String get _appBarTitle =>
      _drillPath.isEmpty ? widget.categoryName : _drillPath.last.name ?? '';

  String get _currentContainerId =>
      _drillPath.isEmpty ? widget.categoryId : _drillPath.last.id ?? '';

  String get _effectiveCategoryId =>
      _selectedLeafSubCategoryId ?? _currentContainerId;

  /// Name of the category whose services the provider page should show.
  String get _effectiveCategoryName => _selectedLeafSubCategoryId != null
      ? (_selectedLeafSubCategoryName ?? _appBarTitle)
      : _appBarTitle;

  @override
  void initState() {
    super.initState();
    // ⚡ Instant is the default; the choice stays for the rest of the booking.
    if (BookingModeSelection.mode.value == null)
      BookingModeSelection.setInstant();
    _fetch();
  }

  @override
  void dispose() {
    _mapSearchController.dispose();
    super.dispose();
  }

  void _openMap() {
    final SubCategoryAndProviderState state = context
        .read<SubCategoryAndProviderCubit>()
        .state;
    Navigator.pushNamed(
      context,
      searchResultMapScreen,
      arguments: {
        'showServices': false,
        'searchController': _mapSearchController,
        'onTapFilter': _showFilterBottomSheet,
        'providers': state is SubCategoryAndProviderFetchSuccess
            ? state.providerList
            : <Providers>[],
      },
    );
  }

  void _fetch() {
    _nextKey = null;
    _nextAvailable = null;
    final SubCategoryAndProviderCubit cubit = context
        .read<SubCategoryAndProviderCubit>();
    if (_selectedLeafSubCategoryId != null) {
      cubit.fetchProvidersForSubCategory(
        categoryID: _effectiveCategoryId,
        availableToday: _availableTodayOnly ? 1 : null,
        maxDuration: _under1HourOnly ? 60 : null,
        sortBy: _filter?.apiSortBy,
        ratingMin: _filter?.apiRatingMin,
        providerType: _filter?.apiProviderType,
        priceMax: _filter?.apiPriceMax,
      );
    } else {
      cubit.getSubCategoriesAndProviderList(
        categoryID: _effectiveCategoryId,
        availableToday: _availableTodayOnly ? 1 : null,
        maxDuration: _under1HourOnly ? 60 : null,
        sortBy: _filter?.apiSortBy,
        ratingMin: _filter?.apiRatingMin,
        providerType: _filter?.apiProviderType,
        priceMax: _filter?.apiPriceMax,
      );
    }
  }

  void _onTapSubCategory(final SubCategory subCategory) {
    if (subCategory.childrenCount != '0') {
      setState(() {
        _drillPath.add(subCategory);
        _selectedLeafSubCategoryId = null;
      });
    } else {
      final bool isDeselecting = _selectedLeafSubCategoryId == subCategory.id;
      setState(() {
        _selectedLeafSubCategoryId = isDeselecting ? null : subCategory.id;
        _selectedLeafSubCategoryName = isDeselecting ? null : subCategory.name;
      });
    }
    _fetch();
  }

  void _showAllSubCategories() {
    if (_selectedLeafSubCategoryId == null) return;
    setState(() {
      _selectedLeafSubCategoryId = null;
      _selectedLeafSubCategoryName = null;
    });
    _fetch();
  }

  bool _handleBackPress() {
    if (_drillPath.isEmpty) return false;
    setState(() {
      _drillPath.removeLast();
      _selectedLeafSubCategoryId = null;
    });
    _fetch();
    return true;
  }

  Future<void> _showFilterBottomSheet() async {
    final SubCategoryAndProviderCubit cubit = context
        .read<SubCategoryAndProviderCubit>();
    final SubCategoryAndProviderState cubitState = cubit.state;
    final double maxPrice = cubitState is SubCategoryAndProviderFetchSuccess
        ? (double.tryParse(cubitState.serviceMaxPrice ?? '') ?? 2000.0)
        : 2000.0;
    final double minPrice = cubitState is SubCategoryAndProviderFetchSuccess
        ? (double.tryParse(cubitState.serviceMinPrice ?? '') ?? 0.0)
        : 0.0;

    final Object? result = await UiUtils.showBottomSheet(
      context: context,
      enableDrag: true,
      isScrollControlled: true,
      useSafeArea: true,
      child: ProviderFilterBottomSheet(
        maxPrice: maxPrice,
        minPrice: minPrice,
        currentFilter: _filter,
      ),
    );

    if (result is ProviderFilterModel && mounted) {
      setState(() => _filter = result.isEmpty ? null : result);
      _fetch();
    }
  }

  void _toggleTopRated() {
    final bool isActive = _filter?.sortBy == ProviderSortBy.topRated;
    setState(() {
      _filter = (_filter ?? const ProviderFilterModel()).copyWith(
        sortBy: isActive ? null : ProviderSortBy.topRated,
        clearSort: isActive,
      );
    });
    _fetch();
  }

  Widget _quickFilterRow() {
    final bool isFilterActive = _filter != null && !_filter!.isEmpty;
    final bool isTopRated = _filter?.sortBy == ProviderSortBy.topRated;

    return CategoryQuickFilterRow(
      chips: [
        CategoryQuickFilterChip(
          icon: AppAssets.sortFilter,
          label: "filter".translate(context: context),
          isSelected: isFilterActive,
          onTap: _showFilterBottomSheet,
        ),
        CategoryQuickFilterChip(
          label: "availableToday".translate(context: context),
          isSelected: _availableTodayOnly,
          onTap: () {
            setState(() => _availableTodayOnly = !_availableTodayOnly);
            _fetch();
          },
        ),
        CategoryQuickFilterChip(
          label: "topRated".translate(context: context),
          isSelected: isTopRated,
          onTap: _toggleTopRated,
        ),
        CategoryQuickFilterChip(
          label: "under1Hour".translate(context: context),
          isSelected: _under1HourOnly,
          onTap: () {
            setState(() => _under1HourOnly = !_under1HourOnly);
            _fetch();
          },
        ),
      ],
    );
  }

  /// Count the providers shown for the selected category or subcategory.
  String _headerProvidersLabel(
    final BuildContext context,
    final SubCategoryAndProviderFetchSuccess success,
  ) {
    final int count = success.totalProviders.convertToInt();
    return '$count ${(count == 1 ? 'provider' : 'providers').translate(context: context)}';
  }

  String _tr(final String key, final String fallback) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  Future<void> _loadNextAvailable() async {
    final String key = _effectiveCategoryId;
    if (_nextKey == key) return;
    _nextKey = key;
    setState(() => _nextLoading = true);
    List<Providers> list = [];
    try {
      list = await ProviderRepository().fetchNextAvailableProviders(
        categoryId: key,
      );
    } catch (_) {}
    if (!mounted || _nextKey != key) return;
    setState(() {
      _nextAvailable = list;
      _nextLoading = false;
    });
  }

  /// "Book Now" on a next-available provider: switch to Scheduled at that
  /// provider's slot and open the provider (checkout pre-fills the slot).
  Future<void> _bookNextAvailable(final Providers provider) async {
    final ProviderBookingAvailability? a = provider.bookingAvailability;
    if (a != null && a.slotDate != null && a.slotTime != null) {
      BookingModeSelection.setScheduled(a.slotDate!, a.slotTime!);
      BookingModeSelection.rememberSlot(
        provider.providerId ?? provider.id ?? '',
        a,
      );
    }
    await Navigator.pushNamed(
      context,
      providerRoute,
      arguments: {
        'providers': provider,
        'providerId': provider.providerId,
        'categoryId': _effectiveCategoryId,
        'categoryName': _effectiveCategoryName,
      },
    );
    if (mounted) _fetch();
  }

  /// Empty Instant list: the client's message, a "Schedule a Booking" button
  /// and the providers that can come from tomorrow.
  Widget _instantEmptyState(final BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadNextAvailable();
    });
    final List<Providers> next = _nextAvailable ?? const [];
    return CustomRefreshIndicator(
      displacment: 12,
      onRefreshCallback: () async => _fetch(),
      child: ListView(
        padding: EdgeInsetsDirectional.only(
          start: 16,
          end: 16,
          top: 12,
          bottom: UiUtils.getScrollViewBottomPadding(context),
        ),
        children: [
          CustomContainer(
            padding: const EdgeInsets.all(16),
            color: context.colors.backgroundPrimary,
            borderRadius: UiUtils.borderRadiusOf12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: context.colors.iconBrand),
                    const CustomSizedBox(width: 8),
                    Expanded(
                      child: CustomText(
                        _tr(
                          'noInstantProvidersTitle',
                          'No providers available right now',
                        ),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: context.colors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const CustomSizedBox(height: 6),
                CustomText(
                  _tr(
                    'noInstantProvidersSubtitle',
                    'Schedule your service for later today or choose another date.',
                  ),
                  fontSize: 13,
                  color: context.colors.textSecondary,
                ),
                const CustomSizedBox(height: 14),
                CustomRoundedButton(
                  widthPercentage: 1,
                  height: 44,
                  showBorder: false,
                  backgroundColor: context.colors.backgroundBrand,
                  buttonTitle: _tr('scheduleABooking', 'Schedule a Booking'),
                  onTap: () async {
                    if (await pickScheduledDateTime(context)) _fetch();
                  },
                ),
              ],
            ),
          ),
          if (_nextLoading && _nextAvailable == null) ...[
            const CustomSizedBox(height: 24),
            Center(
              child: CustomCircularProgressIndicator(
                color: context.colors.iconBrand,
              ),
            ),
          ] else if (next.isNotEmpty) ...[
            const CustomSizedBox(height: 20),
            CustomText(
              _tr('nextAvailableProviders', 'Next Available Providers'),
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: context.colors.textPrimary,
            ),
            const CustomSizedBox(height: 12),
            _cardList(
              context,
              next
                  .map(
                    (final provider) => ProviderCard(
                      providerDetails: provider,
                      categoryId: _effectiveCategoryId,
                      categoryName: _effectiveCategoryName,
                      actionLabel: _tr('bookNow', 'Book Now'),
                      onTap: () => _bookNextAvailable(provider),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  /// Empty list: explains why for the chosen mode and offers the other one.
  Widget _emptyState(final BuildContext context) {
    final BookingMode? mode = BookingModeSelection.mode.value;
    if (mode == BookingMode.instant) return _instantEmptyState(context);
    if (mode == null) {
      return Center(
        child: NoDataFoundWidget(
          titleKey: 'noProvidersFound'.translate(context: context),
          subtitleKey: 'noProvidersFoundSubTitle'.translate(context: context),
        ),
      );
    }
    final bool instant = mode == BookingMode.instant;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NoDataFoundWidget(
              titleKey: instant
                  ? _tr(
                      'noInstantProvidersTitle',
                      'No provider can come right now',
                    )
                  : _tr(
                      'noScheduledProvidersTitle',
                      'No provider is free at this time',
                    ),
              subtitleKey: instant
                  ? _tr(
                      'noInstantProvidersSubtitle',
                      'Schedule a date and time instead, providers will confirm your booking.',
                    )
                  : _tr(
                      'noScheduledProvidersSubtitle',
                      'Try another date or time.',
                    ),
            ),
            const CustomSizedBox(height: 16),
            CustomRoundedButton(
              widthPercentage: 0.7,
              height: 44,
              showBorder: false,
              backgroundColor: context.colors.backgroundBrand,
              buttonTitle: instant
                  ? _tr('scheduleInstead', 'Schedule instead')
                  : _tr('changeDateTime', 'Change date & time'),
              onTap: () async {
                if (await pickScheduledDateTime(context)) _fetch();
              },
            ),
          ],
        ),
      ),
    );
  }

  // Tablet shows 2-column cards (20 gap); phone keeps the single column.
  Widget _cardList(final BuildContext context, final List<Widget> cards) =>
      ResponsiveHelper.isTabletDevice(context)
      ? EqualHeightGrid(spacing: 20, children: cards)
      : Column(spacing: 12, children: cards);

  @override
  Widget build(
    final BuildContext context,
  ) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: UiUtils.getSystemUiOverlayStyle(context: context),
    child: PopScope(
      canPop: _drillPath.isEmpty,
      onPopInvokedWithResult: (final didPop, final _) {
        if (!didPop) _handleBackPress();
      },
      child: AnnotatedSafeArea(
        isAnnotated: true,
        applyBottomInset: false,
        child: Scaffold(
          appBar: CategoryDetailsAppBar.build(
            context: context,
            title: _appBarTitle,
            onTapMap: _openMap,
            onLeadingTap: _drillPath.isNotEmpty
                ? () {
                    if (!_handleBackPress()) Navigator.pop(context);
                  }
                : null,
            subtitle:
                BlocBuilder<
                  SubCategoryAndProviderCubit,
                  SubCategoryAndProviderState
                >(
                  builder: (final context, final state) {
                    if (state is SubCategoryAndProviderFetchSuccess) {
                      _lastProvidersSuccess = state;
                    }
                    final SubCategoryAndProviderFetchSuccess? success =
                        _lastProvidersSuccess;
                    if (success == null) return const CustomSizedBox();
                    // Don't flash "0 providers" before the list arrived.
                    if (success.providersLoading) return const CustomSizedBox();
                    final String? startingFrom = success.serviceMinPrice;
                    return Row(
                      children: [
                        CustomText(
                          _headerProvidersLabel(context, success),
                          maxLines: 1,
                          fontSize: 12,
                          color: context.colors.textSecondary,
                        ),
                        if ((startingFrom ?? '0') != '0') ...[
                          const CustomSizedBox(width: 8),
                          CustomContainer(
                            height: 8,
                            width: 8,
                            shape: BoxShape.circle,
                            color: context.colors.backgroundTertiary,
                          ),
                          const CustomSizedBox(width: 8),
                          Flexible(
                            child: CustomText(
                              '${'startingFrom'.translate(context: context)} ${startingFrom!.countryPriceFormat(context)}',
                              maxLines: 1,
                              fontSize: 12,
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
            filterRow: _quickFilterRow(),
          ),
          body: CustomContainer(
            color: context.colors.backgroundSecondary,
            child: Column(
              children: [
                BookingModeToggle(onChanged: _fetch),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child:
                      BlocBuilder<
                        SubCategoryAndProviderCubit,
                        SubCategoryAndProviderState
                      >(
                        builder: (final context, final state) {
                          if (state is SubCategoryAndProviderFetchSuccess) {
                            _lastProvidersSuccess = state;
                          }
                          return CategorySubCategoryRow(
                            subCategories:
                                _lastProvidersSuccess?.subCategoryList ?? [],
                            selectedSubCategoryId: _selectedLeafSubCategoryId,
                            onTapAll: _showAllSubCategories,
                            onTapSubCategory: _onTapSubCategory,
                          );
                        },
                      ),
                ),
                Expanded(
                  child:
                      BlocBuilder<
                        SubCategoryAndProviderCubit,
                        SubCategoryAndProviderState
                      >(
                        builder: (final context, final state) {
                          if (state is SubCategoryAndProviderFetchFailure) {
                            return ErrorContainer(
                              errorMessage: state.errorMessage.translate(
                                context: context,
                              ),
                              showRetryButton: true,
                              onTapRetry: _fetch,
                            );
                          }
                          if (state is! SubCategoryAndProviderFetchSuccess) {
                            return Center(
                              child: CustomCircularProgressIndicator(
                                color: context.colors.iconBrand,
                              ),
                            );
                          }
                          if (state.providerList.isEmpty) {
                            // Only cached subcategories so far: keep loading,
                            // "no providers" only once the server answered.
                            if (state.providersLoading) {
                              return Center(
                                child: CustomCircularProgressIndicator(
                                  color: context.colors.iconBrand,
                                ),
                              );
                            }
                            return _emptyState(context);
                          }
                          return CustomRefreshIndicator(
                            displacment: 12,
                            onRefreshCallback: () async => _fetch(),
                            child: ListView(
                              padding: EdgeInsetsDirectional.only(
                                top: 12,
                                bottom: UiUtils.getScrollViewBottomPadding(
                                  context,
                                ),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: CustomText(
                                    homeText(
                                      context,
                                      'chooseAProvider',
                                      'Choose a Provider',
                                    ),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: context.colors.textPrimary,
                                  ),
                                ),
                                const CustomSizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: _cardList(
                                    context,
                                    state.providerList.map((final provider) {
                                      BookingModeSelection.rememberSlot(
                                        provider.providerId ??
                                            provider.id ??
                                            '',
                                        provider.bookingAvailability,
                                      );
                                      return ProviderCard(
                                        providerDetails: provider,
                                        categoryId: _effectiveCategoryId,
                                        categoryName: _effectiveCategoryName,
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
