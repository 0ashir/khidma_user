import 'package:e_demand/app/generalImports.dart';

class CategoryRepository {
  int _latestCatalogRequest = 0;
  int _latestProviderCountRequest = 0;

  String get _catalogCacheKey => ApiResponseCache.keyFor(
    ApiUrl.getCategoryHierarchical,
    <String, dynamic>{},
    userSpecific: false,
  );

  Map<String, dynamic> get _providerCountParameters => <String, dynamic>{
    ApiParam.platform: 'app',
    if ((HiveRepository.getLatitude ?? '').isNotEmpty &&
        HiveRepository.getLatitude != '0.0')
      ApiParam.latitude: HiveRepository.getLatitude,
    if ((HiveRepository.getLongitude ?? '').isNotEmpty &&
        HiveRepository.getLongitude != '0.0')
      ApiParam.longitude: HiveRepository.getLongitude,
  };

  String get _providerCountCacheKey => ApiResponseCache.keyFor(
    ApiUrl.getHomeScreenData,
    _providerCountParameters,
    userSpecific: false,
  );

  Map<String, int> _providerCountsFromHome(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! Map || data['featured_sections'] is! List) return {};
    final counts = <String, int>{};
    for (final section in data['featured_sections'] as List) {
      if (section is! Map || section['categories'] is! List) continue;
      for (final category in section['categories'] as List) {
        if (category is! Map) continue;
        final id = category['id']?.toString() ?? '';
        final count = int.tryParse(
          category['total_providers']?.toString() ?? '',
        );
        if (id.isNotEmpty && count != null) counts[id] = count;
      }
    }
    return counts;
  }

  Map<String, int>? cachedCatalogProviderCounts() {
    final cached = ApiResponseCache.read(
      _providerCountCacheKey,
      allowExpired: true,
    );
    if (cached != null) return _providerCountsFromHome(cached);
    final home = HomeScreenRepository().cachedHomeScreenData(
      latitude: HiveRepository.getLatitude ?? '0.0',
      longitude: HiveRepository.getLongitude ?? '0.0',
    );
    if (home == null) return null;
    final counts = <String, int>{};
    for (final section in home.model.sections ?? <Sections>[]) {
      for (final category in section.categories) {
        final id = category.id ?? '';
        final count = int.tryParse(category.totalProviders ?? '');
        if (id.isNotEmpty && count != null) counts[id] = count;
      }
    }
    return counts;
  }

  Future<Map<String, int>> fetchCatalogProviderCounts() async {
    final request = ++_latestProviderCountRequest;
    final parameters = _providerCountParameters;
    final cacheKey = _providerCountCacheKey;
    final result = await ApiClient.post(
      parameter: parameters,
      url: ApiUrl.getHomeScreenData,
      useAuthToken: true,
    );
    final counts = _providerCountsFromHome(result);
    if (request == _latestProviderCountRequest) {
      await ApiResponseCache.write(cacheKey, result);
    }
    return counts;
  }

  List<AllCategoryModel>? cachedCatalogTree() {
    final cached = ApiResponseCache.read(_catalogCacheKey, allowExpired: true);
    if (cached == null || cached['data'] is! List) return null;
    try {
      return (cached['data'] as List)
          .map(
            (raw) => AllCategoryModel.fromJson(Map<String, dynamic>.from(raw)),
          )
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<List<AllCategoryModel>> fetchCatalogTree() async {
    final request = ++_latestCatalogRequest;
    final result = await ApiClient.post(
      parameter: <String, dynamic>{},
      url: ApiUrl.getCategoryHierarchical,
      useAuthToken: false,
    );
    final categories = (result['data'] as List)
        .map((raw) => AllCategoryModel.fromJson(Map<String, dynamic>.from(raw)))
        .toList();
    if (request == _latestCatalogRequest) {
      await ApiResponseCache.write(_catalogCacheKey, result);
    }
    return categories;
  }

  String get _groupsCacheKey => ApiResponseCache.keyFor(
    ApiUrl.getServiceGroups,
    <String, dynamic>{},
    userSpecific: false,
  );

  List<ServiceGroupModel> _groupsFrom(final Map<String, dynamic> result) {
    final data = result['data'];
    if (data is! List) return <ServiceGroupModel>[];
    return data
        .whereType<Map>()
        .map(
          (raw) => ServiceGroupModel.fromJson(Map<String, dynamic>.from(raw)),
        )
        .toList();
  }

  /// Admin Service Groups for the Services tab. Empty = no groups set up.
  List<ServiceGroupModel>? cachedServiceGroups() {
    final cached = ApiResponseCache.read(_groupsCacheKey, allowExpired: true);
    if (cached == null) return null;
    try {
      return _groupsFrom(cached);
    } catch (_) {
      return null;
    }
  }

  Future<List<ServiceGroupModel>> fetchServiceGroups() async {
    final result = await ApiClient.post(
      parameter: <String, dynamic>{},
      url: ApiUrl.getServiceGroups,
      useAuthToken: false,
    );
    if (result['error'] == true) throw Exception('service groups failed');
    final groups = _groupsFrom(result);
    await ApiResponseCache.write(_groupsCacheKey, result);
    return groups;
  }

  ///This method is used to fetch categories
  Future<List<CategoryModel>> fetchCategory({
    final int? limitOfAPIData,
    final int? offset,
    final String? search,
  }) async {
    try {
      final Map<String, dynamic> parameters = <String, dynamic>{
        ApiParam.longitude: HiveRepository.getLongitude,
        // HiveRepository.getLongitude,
        ApiParam.latitude: HiveRepository.getLatitude,
        if (limitOfAPIData != null) ApiParam.limit: limitOfAPIData,
        if (offset != null) ApiParam.offset: offset,
        if (search != null && search.isNotEmpty) ApiParam.search: search,
      };
      final result = await ApiClient.post(
        parameter: parameters,
        url: ApiUrl.getCategories,
        useAuthToken: false,
      );

      return (result['data'] as List)
          .map((final e) => CategoryModel.fromJson(Map.from(e)))
          .toList();
    } catch (e) {
      // The public get_categories endpoint can fail while the category tree
      // endpoint remains available. Keep the catalog usable in that case.
      try {
        final result = await ApiClient.post(
          parameter: <String, dynamic>{},
          url: ApiUrl.getCategoryHierarchical,
          useAuthToken: false,
        );
        final roots = result['data'] as List;
        final Map<String, CategoryModel> homeCategories = {};
        try {
          final home = await HomeScreenRepository().fetchHomeScreenData(
            latitude: HiveRepository.getLatitude ?? '0.0',
            longitude: HiveRepository.getLongitude ?? '0.0',
          );
          for (final section in home.sections ?? <Sections>[]) {
            if (section.sectionType != 'all_categories') continue;
            for (final category in section.categories) {
              homeCategories[category.id ?? ''] = category;
            }
          }
        } catch (_) {
          // The tree is enough to browse even if home counts are unavailable.
        }
        final matches = roots
            .where(
              (raw) =>
                  search == null ||
                  search.isEmpty ||
                  (raw['translated_name'] ?? raw['category_name'] ?? '')
                      .toString()
                      .toLowerCase()
                      .contains(search.toLowerCase()),
            )
            .toList();
        final pageStart = (offset ?? 0).clamp(0, matches.length);
        final pageEnd = limitOfAPIData == null
            ? matches.length
            : (pageStart + limitOfAPIData).clamp(0, matches.length);
        return matches.sublist(pageStart, pageEnd).map((raw) {
          final category = Map<String, dynamic>.from(raw as Map);
          final homeCategory = homeCategories[category['id']?.toString() ?? ''];
          return CategoryModel(
            id: category['id']?.toString() ?? '',
            name:
                (category['translated_name'] ??
                        category['category_name'] ??
                        category['name'])
                    ?.toString(),
            slug: category['slug']?.toString() ?? '',
            categoryImage: category['image']?.toString() ?? '',
            backgroundDarkColor: '',
            backgroundLightColor: '',
            totalProviders:
                homeCategory?.totalProviders ??
                category['total_providers']?.toString(),
            totalServices: category['services_count']?.toString() ?? '0',
            childrenCount: category['children'] is List
                ? (category['children'] as List).length.toString()
                : '0',
          );
        }).toList();
      } catch (_) {
        throw ApiException(e.toString());
      }
    }
  }

  Future fetchAllCategory({final String? providerId}) async {
    try {
      final Map<String, dynamic> parameters = <String, dynamic>{
        if (providerId != null && providerId.isNotEmpty)
          ApiParam.providerId: providerId,
      };
      final result = await ApiClient.post(
        parameter: parameters,
        url: ApiUrl.getCategoryHierarchical,
        useAuthToken: true,
      );

      return (result['data'] as List)
          .map((final e) => AllCategoryModel.fromJson(Map.from(e)))
          .toList();
    } catch (e) {
      throw ApiException(e.toString());
    }
  }
}
