import '../../app/generalImports.dart';

class GetLiveTrackingDataRepository {
  Future<LiveTrackingDataModel> getLiveTrackingData({
    required String orderId,
  }) async {
    try {
      final Map<String, dynamic> response = await ApiClient.post(
        url: ApiUrl.getLiveTrackingData,
        parameter: {ApiParam.orderId: orderId},
        useAuthToken: true,
      );
      if (response['error'] == true) {
        throw ApiException(response['message']?.toString() ?? 'fetchFailed');
      }
      return LiveTrackingDataModel.fromJson(response);
    } catch (e) {
      throw ApiException(e.toString());
    }
  }

  /// Shares the customer's current position with the technician (on the way).
  /// Returns false when the server no longer wants it (order not on the way).
  Future<bool> updateCustomerLocation({
    required String orderId,
    required double latitude,
    required double longitude,
  }) async {
    final Map<String, dynamic> response = await ApiClient.post(
      url: ApiUrl.updateCustomerLocation,
      parameter: {
        ApiParam.orderId: orderId,
        'latitude': latitude.toStringAsFixed(7),
        'longitude': longitude.toStringAsFixed(7),
      },
      useAuthToken: true,
    );
    if (response['error'] == true) return false;
    final data = response['data'];
    return !(data is Map && data['sharing_allowed'] == false);
  }

  /// Customer turned sharing off: the server forgets their position now
  /// (database + real-time map), instead of letting it age out.
  Future<void> stopCustomerLocation({required String orderId}) async {
    await ApiClient.post(
      url: ApiUrl.updateCustomerLocation,
      parameter: {ApiParam.orderId: orderId, 'stop': '1'},
      useAuthToken: true,
    );
  }
}
