import 'package:e_demand/app/generalImports.dart';

abstract class SubCategoryAndProviderState {}

class SubCategoryAndProviderInitial extends SubCategoryAndProviderState {}

class SubCategoryAndProviderFetchInProgress
    extends SubCategoryAndProviderState {}

class FilteredProviderFetchInProgress extends SubCategoryAndProviderState {}

class SubCategoryAndProviderFetchSuccess extends SubCategoryAndProviderState {
  SubCategoryAndProviderFetchSuccess({
    required this.subCategoryList,
    required this.providerList,
    required this.totalProviders,
    this.serviceMinPrice,
    this.serviceMaxPrice,
    this.providersLoading = false,
  });

  /// True while only cached subcategories are shown and the provider list is
  /// still being fetched: the page shows a loader, never "no providers".
  final bool providersLoading;
  final List<SubCategory> subCategoryList;
  final List<Providers> providerList;
  final String totalProviders;
  final String? serviceMinPrice;
  final String? serviceMaxPrice;
}

class SubCategoryAndProviderFetchFailure extends SubCategoryAndProviderState {
  SubCategoryAndProviderFetchFailure({required this.errorMessage});

  final String errorMessage;
}

/* CUBIT */
class SubCategoryAndProviderCubit extends Cubit<SubCategoryAndProviderState> {
  SubCategoryAndProviderCubit({
    required this.subCategoryRepository,
    required this.providerRepository,
  }) : super(SubCategoryAndProviderInitial());
  SubCategoryRepository subCategoryRepository;
  ProviderRepository providerRepository;

  /// Fingerprint of what is on screen; an unchanged refresh is not re-emitted.
  String? _shownFingerprint;
  int _latestRequest = 0;

  /// Network-level failures (offline, timeout, server down). Other errors are
  /// the backend's "nothing found" answer, i.e. a real empty result.
  static bool _isConnectionError(final Object error) {
    final String message = error.toString();
    return const [
      'noInternetFound',
      'somethingWentWrong',
      'internalServerError',
      'serviceUnavailable',
    ].any(message.contains);
  }

  static Map<String, dynamic> _mergeProviderLists(
    final Map<String, dynamic>? parent,
    final List<Map<String, dynamic>> children, {
    final String? sortBy,
  }) {
    final merged = <Providers>[];
    final seen = <String>{};
    for (final result in [if (parent != null) parent, ...children]) {
      for (final provider in result['providerList'] as List<Providers>) {
        final key = provider.providerId ?? provider.id ?? '';
        if (key.isEmpty || seen.add(key)) merged.add(provider);
      }
    }
    final indexed = merged.asMap().entries.toList();
    double metric(final Providers provider) => switch (sortBy) {
      'highly_rated' => -(double.tryParse(provider.ratings ?? '') ?? 0),
      'price_high_to_low' =>
        -(double.tryParse(provider.startingPrice ?? '') ?? 0),
      'price_low_to_high' =>
        double.tryParse(provider.startingPrice ?? '') ?? double.infinity,
      _ => double.tryParse(provider.distance ?? '') ?? double.infinity,
    };
    indexed.sort((a, b) {
      final comparison = metric(a.value).compareTo(metric(b.value));
      return comparison == 0 ? a.key.compareTo(b.key) : comparison;
    });
    return {
      'providerList': indexed.map((entry) => entry.value).toList(),
      'totalProviders': merged.length.toString(),
      'serviceMinPrice': parent?['serviceMinPrice'],
      'serviceMaxPrice': parent?['serviceMaxPrice'],
      'fingerprint': [
        parent?['fingerprint'] ?? 'empty',
        for (final child in children) child['fingerprint'] ?? '',
      ].join('|'),
    };
  }

  Map<String, dynamic> _providerParameter({
    required final String categoryID,
    final String? subCategoryID,
    final String? providerSortBy,
    final int? availableToday,
    final int? maxDuration,
    final String? providerType,
    final String? sortBy,
    final double? ratingMin,
    final double? priceMax,
  }) => ProviderRepository.providerListParameter(
    bookingMode: BookingModeSelection.mode.value,
    scheduledDate: BookingModeSelection.scheduledDate,
    scheduledTime: BookingModeSelection.scheduledTime,
    categoryId: categoryID,
    subCategoryId: subCategoryID ?? '',
    filter: providerSortBy ?? '',
    availableToday: availableToday,
    maxDuration: maxDuration,
    providerType: providerType,
    sortBy: sortBy,
    ratingMin: ratingMin,
    priceMax: priceMax,
  );

  void _show(
    final List<SubCategory> subCategoryList,
    final Map<String, dynamic>? providersData,
    final String fingerprint, {
    final bool providersLoading = false,
  }) {
    if (isClosed) return;
    if (state is SubCategoryAndProviderFetchSuccess &&
        fingerprint == _shownFingerprint) {
      return;
    }
    _shownFingerprint = fingerprint;
    emit(
      SubCategoryAndProviderFetchSuccess(
        subCategoryList: subCategoryList,
        providerList: List<Providers>.from(
          providersData?['providerList'] ?? const <Providers>[],
        ),
        totalProviders: providersData?['totalProviders']?.toString() ?? '0',
        serviceMinPrice: providersData?['serviceMinPrice'],
        serviceMaxPrice: providersData?['serviceMaxPrice'],
        providersLoading: providersLoading,
      ),
    );
  }

  ///This method is used to fetch subCategories and Providers based on CategoryId/SubCategory Id
  ///
  /// Stale-while-revalidate: the last saved page for this category, filters
  /// and location shows at once; subcategories and providers are then fetched
  /// in parallel and the page only updates if the data changed.
  Future<void> getSubCategoriesAndProviderList({
    final String? categoryID,
    final String? subCategoryID,
    final String? providerSortBy,
    final int? availableToday,
    final int? maxDuration,
    final String? providerType,
    final String? sortBy,
    final double? ratingMin,
    final double? priceMax,
  }) async {
    final int request = ++_latestRequest;
    final String subCategoryKey = subCategoryID ?? categoryID ?? '';
    final Map<String, dynamic> providerParameter = _providerParameter(
      categoryID: categoryID ?? '',
      subCategoryID: subCategoryID,
      providerSortBy: providerSortBy,
      availableToday: availableToday,
      maxDuration: maxDuration,
      providerType: providerType,
      sortBy: sortBy,
      ratingMin: ratingMin,
      priceMax: priceMax,
    );

    final Map<String, dynamic>? cachedSubCategories = subCategoryRepository
        .cachedSubCategory(categoryID: subCategoryKey);
    final Map<String, dynamic>? cachedProviders =
        BookingModeSelection.mode.value == BookingMode.instant
        ? null
        : providerRepository.cachedProviderList(providerParameter);
    final bool showedCache = cachedSubCategories != null;
    if (showedCache) {
      categoryTotalServices =
          cachedSubCategories['categoryTotalServices']?.toString() ?? '0';
      _show(
        List<SubCategory>.from(cachedSubCategories['subCategoryList']),
        cachedProviders,
        '${cachedSubCategories['fingerprint']}|${cachedProviders?['fingerprint']}',
        providersLoading: cachedProviders == null,
      );
    } else {
      _shownFingerprint = null;
      emit(SubCategoryAndProviderFetchInProgress());
    }

    // Both requests run in parallel. Providers are fetched separately so that
    // a category with subcategories but no providers of its own (backend
    // throws on zero results) still shows its subcategories.
    final Future<Map<String, dynamic>> subCategoryFuture = subCategoryRepository
        .fetchSubCategory(
          categoryID: subCategoryKey,
          isAuthTokenRequired: false,
          saveToCache: true,
        );
    final Future<Object> providersFuture = providerRepository
        .fetchProviderList(
          isAuthTokenRequired: true,
          categoryId: categoryID ?? '',
          subCategoryId: subCategoryID ?? '',
          filter: providerSortBy ?? '',
          availableToday: availableToday,
          maxDuration: maxDuration,
          providerType: providerType,
          sortBy: sortBy,
          ratingMin: ratingMin,
          priceMax: priceMax,
          bookingMode: BookingModeSelection.mode.value,
          scheduledDate: BookingModeSelection.scheduledDate,
          scheduledTime: BookingModeSelection.scheduledTime,
          saveToCache: true,
        )
        .then<Object>((value) => value)
        .catchError((final Object error) => error);

    final List<SubCategory> subCategoryList;
    final String subCategoryFingerprint;
    try {
      final Map<String, dynamic> subCategoryData = await subCategoryFuture;
      subCategoryList = List<SubCategory>.from(
        subCategoryData['subCategoryList'],
      );
      subCategoryFingerprint = '${subCategoryData['fingerprint']}';
      categoryTotalServices =
          subCategoryData['categoryTotalServices']?.toString() ?? '0';
    } catch (error) {
      if (isClosed || request != _latestRequest) return;
      // Offline: keep the cached page instead of an error.
      if (showedCache) return;
      emit(SubCategoryAndProviderFetchFailure(errorMessage: error.toString()));
      return;
    }

    // A provider may offer only a child category (for example Car Wash > 4x4).
    // Query each child by its own category ID and merge it with the parent list.
    final childProvidersFuture = Future.wait([
      for (final child in subCategoryList)
        if ((child.id ?? '').isNotEmpty)
          providerRepository
              .fetchProviderList(
                isAuthTokenRequired: true,
                categoryId: child.id,
                filter: providerSortBy ?? '',
                availableToday: availableToday,
                maxDuration: maxDuration,
                providerType: providerType,
                sortBy: sortBy,
                ratingMin: ratingMin,
                priceMax: priceMax,
                bookingMode: BookingModeSelection.mode.value,
                scheduledDate: BookingModeSelection.scheduledDate,
                scheduledTime: BookingModeSelection.scheduledTime,
                saveToCache: true,
              )
              .then<Map<String, dynamic>?>((value) => value)
              .catchError((Object _) => null),
    ]);
    final Object providers = await providersFuture;
    final childProviders = (await childProvidersFuture)
        .whereType<Map<String, dynamic>>()
        .toList();
    if (isClosed || request != _latestRequest) return;
    if (providers is Map<String, dynamic>) {
      final combined = childProviders.isEmpty
          ? providers
          : _mergeProviderLists(providers, childProviders, sortBy: sortBy);
      _show(
        subCategoryList,
        combined,
        '$subCategoryFingerprint|${combined['fingerprint']}',
      );
    } else if (showedCache &&
        cachedProviders != null &&
        _isConnectionError(providers)) {
      // Connection problem: keep the cached providers rather than "none".
      final combined = childProviders.isEmpty
          ? cachedProviders
          : _mergeProviderLists(
              cachedProviders,
              childProviders,
              sortBy: sortBy,
            );
      _show(
        subCategoryList,
        combined,
        '$subCategoryFingerprint|${combined['fingerprint']}',
      );
    } else {
      final combined = childProviders.isEmpty
          ? null
          : _mergeProviderLists(null, childProviders, sortBy: sortBy);
      _show(
        subCategoryList,
        combined,
        '$subCategoryFingerprint|${combined?['fingerprint'] ?? 'empty'}',
      );
    }
  }

  Future<void> fetchProvidersForSubCategory({
    required final String categoryID,
    final String? subCategoryID,
    final int? availableToday,
    final int? maxDuration,
    final String? providerType,
    final String? sortBy,
    final double? ratingMin,
    final double? priceMax,
  }) async {
    if (state is! SubCategoryAndProviderFetchSuccess) return;
    final SubCategoryAndProviderFetchSuccess currentState =
        state as SubCategoryAndProviderFetchSuccess;
    final int request = ++_latestRequest;
    final String subCategoryPart = _shownFingerprint?.split('|').first ?? '';

    final Map<String, dynamic>? cachedProviders =
        BookingModeSelection.mode.value == BookingMode.instant
        ? null
        : providerRepository.cachedProviderList(
            _providerParameter(
              categoryID: categoryID,
              subCategoryID: subCategoryID,
              availableToday: availableToday,
              maxDuration: maxDuration,
              providerType: providerType,
              sortBy: sortBy,
              ratingMin: ratingMin,
              priceMax: priceMax,
            ),
          );
    if (cachedProviders != null) {
      _show(
        currentState.subCategoryList,
        cachedProviders,
        '$subCategoryPart|${cachedProviders['fingerprint']}',
      );
    } else {
      _shownFingerprint = null;
      emit(SubCategoryAndProviderFetchInProgress());
    }

    try {
      final providersData = await providerRepository.fetchProviderList(
        isAuthTokenRequired: true,
        categoryId: categoryID,
        subCategoryId: subCategoryID ?? '',
        availableToday: availableToday,
        maxDuration: maxDuration,
        providerType: providerType,
        sortBy: sortBy,
        ratingMin: ratingMin,
        priceMax: priceMax,
        bookingMode: BookingModeSelection.mode.value,
        scheduledDate: BookingModeSelection.scheduledDate,
        scheduledTime: BookingModeSelection.scheduledTime,
        saveToCache: true,
      );
      if (isClosed || request != _latestRequest) return;
      _show(
        currentState.subCategoryList,
        providersData,
        '$subCategoryPart|${providersData['fingerprint']}',
      );
    } catch (error) {
      if (isClosed || request != _latestRequest) return;
      if (cachedProviders != null && _isConnectionError(error)) return;
      _show(currentState.subCategoryList, null, '$subCategoryPart|empty');
    }
  }

  /// Services of the opened category including all of its subcategories
  /// (shown at the top of the category screen).
  String categoryTotalServices = '0';

  List<SubCategory> getSubCategoryList() {
    List<SubCategory> subCategories = <SubCategory>[];
    if (state is SubCategoryAndProviderFetchSuccess) {
      subCategories =
          (state as SubCategoryAndProviderFetchSuccess).subCategoryList;
    }
    return subCategories;
  }

  void emitSuccessState({
    required final List<Providers> providerList,
    required final String totalProviders,
  }) {
    if (state is SubCategoryAndProviderFetchSuccess) {
      final SubCategoryAndProviderFetchSuccess successState =
          state as SubCategoryAndProviderFetchSuccess;

      emit(
        SubCategoryAndProviderFetchSuccess(
          subCategoryList: successState.subCategoryList,
          providerList: providerList,
          totalProviders: totalProviders,
          serviceMinPrice: successState.serviceMinPrice,
          serviceMaxPrice: successState.serviceMaxPrice,
        ),
      );
    }
  }
}
