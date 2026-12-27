import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/data/model/quickService/quickServiceModels.dart';

/// The Ladies Cleaning – Quick Service calls (customer side).
class QuickServiceRepository {
  /// Null when Quick Service is off for the customer's country.
  Future<QuickServiceConfig?> config({
    final String? addressId,
    final String? latitude,
    final String? longitude,
  }) async {
    final Map<String, dynamic> response = await ApiClient.post(
      url: ApiUrl.quickServiceConfig,
      parameter: {
        if ((addressId ?? '').isNotEmpty) 'address_id': addressId,
        if ((latitude ?? '').isNotEmpty) 'latitude': latitude,
        if ((longitude ?? '').isNotEmpty) 'longitude': longitude,
      },
      useAuthToken: true,
    );
    final data = response['data'];
    if (data is! Map || data['enabled']?.toString() != '1') return null;
    final config = QuickServiceConfig.fromJson(Map<String, dynamic>.from(data));
    if (config.categoryId.isNotEmpty) {
      HiveRepository.setQuickServiceCategoryId = config.categoryId;
    }
    return config;
  }

  /// Start times ("HH:mm") of [date] that at least one company can take.
  Future<List<String>> slots({
    required final String date,
    required final int cleaners,
    required final int hours,
    required final bool withMaterials,
    final String? addressId,
    final String? latitude,
    final String? longitude,
  }) async {
    final Map<String, dynamic> response = await ApiClient.post(
      url: ApiUrl.quickServiceSlots,
      parameter: {
        'date': date,
        'cleaners': cleaners,
        'hours': hours,
        'with_materials': withMaterials ? '1' : '0',
        if ((addressId ?? '').isNotEmpty) 'address_id': addressId,
        if ((latitude ?? '').isNotEmpty) 'latitude': latitude,
        if ((longitude ?? '').isNotEmpty) 'longitude': longitude,
      },
      useAuthToken: true,
    );
    return [
      for (final t in (response['data'] as Map)['slots'] as List) t.toString(),
    ];
  }

  Map<String, dynamic> _form({
    required final String addressId,
    required final int cleaners,
    required final int hours,
    required final bool withMaterials,
    required final bool now,
    required final String date,
    required final String time,
  }) => {
    'address_id': addressId,
    'cleaners': cleaners,
    'hours': hours,
    'with_materials': withMaterials ? '1' : '0',
    'booking_type': now ? 'now' : 'scheduled',
    'date': date,
    'time': time,
  };

  Future<QuickServiceQuote> quote({
    required final String addressId,
    required final int cleaners,
    required final int hours,
    required final bool withMaterials,
    required final bool now,
    required final String date,
    required final String time,
  }) async {
    final response = await ApiClient.post(
      url: ApiUrl.quickServiceQuote,
      parameter: _form(
        addressId: addressId,
        cleaners: cleaners,
        hours: hours,
        withMaterials: withMaterials,
        now: now,
        date: date,
        time: time,
      ),
      useAuthToken: true,
    );
    return QuickServiceQuote.fromJson(
      Map<String, dynamic>.from(response['data'] as Map),
    );
  }

  /// Sends the request to the companies. A [QuickServiceRequest] with status
  /// `no_match` means no company can take it at that time.
  Future<QuickServiceRequest> send({
    required final String addressId,
    required final int cleaners,
    required final int hours,
    required final bool withMaterials,
    required final bool now,
    required final String date,
    required final String time,
    required final String notes,
    required final String paymentMethod,
  }) async {
    final response = await ApiClient.post(
      url: ApiUrl.quickServiceRequest,
      parameter: {
        ..._form(
          addressId: addressId,
          cleaners: cleaners,
          hours: hours,
          withMaterials: withMaterials,
          now: now,
          date: date,
          time: time,
        ),
        'notes': notes,
        'payment_method': paymentMethod,
      },
      useAuthToken: true,
    );
    final Map<String, dynamic> data = Map<String, dynamic>.from(
      response['data'] as Map,
    );
    if (data['status'] == 'no_match') {
      return QuickServiceRequest.noMatch(
        data['message']?.toString() ?? response['message']?.toString() ?? '',
      );
    }
    return QuickServiceRequest.fromJson(data);
  }

  Future<QuickServiceRequest> status(final String requestId) async {
    final response = await ApiClient.post(
      url: ApiUrl.quickServiceStatus,
      parameter: {'request_id': requestId},
      useAuthToken: true,
    );
    return QuickServiceRequest.fromJson(
      Map<String, dynamic>.from(response['data'] as Map),
    );
  }

  /// Returns the request after the cancel; a company may have accepted first.
  Future<QuickServiceRequest?> cancel(final String requestId) async {
    final response = await ApiClient.post(
      url: ApiUrl.quickServiceCancel,
      parameter: {'request_id': requestId},
      useAuthToken: true,
    );
    final data = response['data'];
    return data is Map && data['id'] != null
        ? QuickServiceRequest.fromJson(Map<String, dynamic>.from(data))
        : null;
  }
}
