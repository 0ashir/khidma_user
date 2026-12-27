import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/screens/category/widgets/bookingModeToggle.dart';
import 'package:e_demand/ui/screens/category/widgets/categoryProviderCard.dart';
import 'package:e_demand/ui/screens/quickService/quickServiceEntryCard.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Providers that cannot come now: busy first, closed last, each once. Inside a
/// group the chosen sort applies, otherwise the earliest free slot comes first.
List<Providers> sortUnavailableProviders(
  final Iterable<Providers> providers, {
  final String? sortBy,
}) {
  final Map<String, Providers> unique = {};
  for (final p in providers) {
    unique.putIfAbsent(p.providerId ?? p.id ?? '', () => p);
  }
  double number(final String? value) => double.tryParse(value ?? '') ?? 0;
  int group(final Providers p) =>
      (p.bookingAvailability?.isClosed ?? false) ? 1 : 0;
  String slot(final Providers p) =>
      '${p.bookingAvailability?.slotDate} ${p.bookingAvailability?.slotTime}';
  return unique.values.toList()..sort((final a, final b) {
    int result = group(a).compareTo(group(b));
    if (result == 0) {
      result = switch (sortBy) {
        'highly_rated' => number(b.ratings).compareTo(number(a.ratings)),
        'price_high_to_low' => number(
          b.startingPrice,
        ).compareTo(number(a.startingPrice)),
        'price_low_to_high' => number(
          a.startingPrice,
        ).compareTo(number(b.startingPrice)),
        _ => 0,
      };
    }
    return result == 0 ? slot(a).compareTo(slot(b)) : result;
  });
}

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

  /// Instant: providers that cannot come now, with their first free slot.
  List<Providers>? _nextAvailable;
  bool _nextFailed = false;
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
      topPadding: 2,
      bottomPadding: 10,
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

  String _tr(final String key, final String fallback) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  Future<void> _loadNextAvailable() async {
    // "All": a provider may offer only a child category (Car Wash > 4x4), so
    // each child is asked too, like the Instant list does.
    final SubCategoryAndProviderState state = context
        .read<SubCategoryAndProviderCubit>()
        .state;
    final List<String> categoryIds = [
      _effectiveCategoryId,
      if (_selectedLeafSubCategoryId == null &&
          state is SubCategoryAndProviderFetchSuccess)
        for (final child in state.subCategoryList)
          if ((child.id ?? '').isNotEmpty) child.id!,
    ];
    // The filters are part of the key, so a late answer for old ones is dropped.
    final String key = [
      ...categoryIds,
      _availableTodayOnly,
      _under1HourOnly,
      _filter?.apiSortBy,
      _filter?.apiRatingMin,
      _filter?.apiProviderType,
      _filter?.apiPriceMax,
    ].join('|');
    if (_nextKey == key) return;
    _nextKey = key;
    bool failed = false;
    final List<List<Providers>> lists = await Future.wait([
      for (final id in categoryIds)
        ProviderRepository()
            .fetchNextAvailableProviders(
              categoryId: id,
              availableToday: _availableTodayOnly ? 1 : null,
              maxDuration: _under1HourOnly ? 60 : null,
              sortBy: _filter?.apiSortBy,
              ratingMin: _filter?.apiRatingMin,
              providerType: _filter?.apiProviderType,
              priceMax: _filter?.apiPriceMax,
            )
            .catchError((final Object _) {
              failed = true;
              return <Providers>[];
            }),
    ]);
    if (!mounted || _nextKey != key) return;
    setState(() {
      _nextAvailable = sortUnavailableProviders(
        lists.expand((final list) => list),
        sortBy: _filter?.apiSortBy,
      );
      _nextFailed = failed;
    });
  }

  /// Busy / closed providers to list after the [available] Instant ones.
  List<Providers> _unavailableNow(final List<Providers> available) {
    if (BookingModeSelection.mode.value != BookingMode.instant) return const [];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadNextAvailable();
    });
    String idOf(final Providers p) => p.providerId ?? p.id ?? '';
    final Set<String> shown = available.map(idOf).toSet();
    return (_nextAvailable ?? const <Providers>[])
        .where((final p) => !shown.contains(idOf(p)))
        .toList();
  }

  /// "Schedule Now" on a next-available provider: switch to Scheduled at that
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

  Widget _loader(final BuildContext context) => Center(
    child: CustomCircularProgressIndicator(color: context.colors.iconBrand),
  );

  /// Nothing to list; a chosen time also offers to change it.
  Widget _emptyState(final BuildContext context) {
    if (BookingModeSelection.mode.value != BookingMode.scheduled) {
      return Center(
        child: NoDataFoundWidget(
          titleKey: 'noProvidersFound'.translate(context: context),
          subtitleKey: 'noProvidersFoundSubTitle'.translate(context: context),
        ),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NoDataFoundWidget(
              titleKey: _tr(
                'noScheduledProvidersTitle',
                'No provider is free at this time',
              ),
              subtitleKey: _tr(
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
              buttonTitle: _tr('changeDateTime', 'Change date & time'),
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
      : Column(spacing: 6, children: cards);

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
            subtitle: CustomText(
              _tr('chooseAProvider', 'Choose a Provider'),
              maxLines: 1,
              fontSize: 12,
              color: context.colors.textSecondary,
            ),
            filterRow: _quickFilterRow(),
          ),
          body: CustomContainer(
            color: context.colors.backgroundSecondary,
            child: Column(
              children: [
                // Ladies Cleaning only: shows nothing for other categories.
                QuickServiceEntryCard(categoryId: widget.categoryId),
                BookingModeToggle(onChanged: _fetch),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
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
                          // Only cached subcategories so far: keep loading,
                          // "no providers" only once the server answered.
                          if (state.providerList.isEmpty &&
                              state.providersLoading) {
                            return _loader(context);
                          }
                          final List<Providers> unavailable = _unavailableNow(
                            state.providerList,
                          );
                          if (state.providerList.isEmpty &&
                              unavailable.isEmpty) {
                            if (BookingModeSelection.mode.value ==
                                BookingMode.instant) {
                              if (_nextAvailable == null) {
                                return _loader(context);
                              }
                              if (_nextFailed) {
                                return ErrorContainer(
                                  errorMessage: 'somethingWentWrong'.translate(
                                    context: context,
                                  ),
                                  showRetryButton: true,
                                  onTapRetry: () => setState(_fetch),
                                );
                              }
                            }
                            return _emptyState(context);
                          }
                          return CustomRefreshIndicator(
                            displacment: 12,
                            onRefreshCallback: () async => _fetch(),
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsetsDirectional.only(
                                bottom: UiUtils.getScrollViewBottomPadding(
                                  context,
                                ),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(
                                    16,
                                    4,
                                    16,
                                    8,
                                  ),
                                  child: CustomText(
                                    _tr('chooseAProvider', 'Choose a Provider'),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: context.colors.textPrimary,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: _cardList(context, [
                                    ...state.providerList.map((final provider) {
                                      BookingModeSelection.rememberSlot(
                                        provider.providerId ??
                                            provider.id ??
                                            '',
                                        provider.bookingAvailability,
                                      );
                                      return CategoryProviderCard(
                                        provider: provider,
                                        categoryId: _effectiveCategoryId,
                                        categoryName: _effectiveCategoryName,
                                      );
                                    }),
                                    ...unavailable.map(
                                      (final provider) => CategoryProviderCard(
                                        provider: provider,
                                        categoryId: _effectiveCategoryId,
                                        categoryName: _effectiveCategoryName,
                                        onTap: () =>
                                            _bookNextAvailable(provider),
                                      ),
                                    ),
                                  ]),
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
