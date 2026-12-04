import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/akad_model.dart';

class AkadService {
  Future<AkadListResponse> getAkads({
    String? status,
    bool refresh = false,
  }) async {
    final queryParams = <String, dynamic>{};
    if (status != null && status.isNotEmpty) {
      queryParams['status'] = status;
    }
    if (refresh) {
      queryParams['refresh'] = '1';
    }

    final response = await ApiClient.get<AkadListResponse>(
      ApiConstants.memberAkad,
      queryParams: queryParams.isEmpty ? null : queryParams,
      withAuth: true,
      fromJsonT: (data) => AkadListResponse.fromJson(data as Map<String, dynamic>),
    );

    if (response.success && response.data != null) {
      return response.data!;
    }

    throw ApiException(
      message: response.message.isNotEmpty ? response.message : 'Gagal memuat data akad.',
      errors: response.errors,
    );
  }

  Future<AkadModel> getAkadDetail(int id) async {
    final response = await ApiClient.get<AkadModel>(
      ApiConstants.memberAkadDetail(id),
      withAuth: true,
      fromJsonT: (data) => AkadModel.fromJson(data as Map<String, dynamic>),
    );

    if (response.success && response.data != null) {
      return response.data!;
    }

    throw ApiException(
      message: response.message.isNotEmpty ? response.message : 'Gagal memuat detail akad.',
      errors: response.errors,
    );
  }
}
