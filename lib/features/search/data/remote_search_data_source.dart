import 'package:dio/dio.dart';
import '../../../../core/constants/app_constants.dart';
import '../domain/models/punjabi_search_query.dart';

class RemoteSearchDataSource {
  RemoteSearchDataSource(this._dio);
  final Dio _dio;

  Future<List<dynamic>> search(
    PunjabiSearchQuery query, {
    int limit = 500,
    CancelToken? cancelToken,
  }) async {
    try {
      final encodedQuery = Uri.encodeComponent(query.raw.trim());
      final response = await _dio.get(
        '${AppConstants.banidbBaseUrl}/search/$encodedQuery', 
        queryParameters: {
          'searchtype': (query.kind == PunjabiSearchKind.romanInitial) ? 7 : 0,
          'results': limit,
        },
        cancelToken: cancelToken,
      );
      return response.data['verses'] ?? [];
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> getShabad(
    String shabadId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final res = await _dio.get(
        '${AppConstants.banidbBaseUrl}/shabads/$shabadId',
        cancelToken: cancelToken,
      );
      return res.data as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// The Tukks of one Ang ([sourceId] 'G' = Sri Guru Granth Sahib Ji), or [] on error.
  Future<List<dynamic>> getAng(int ang, String sourceId, {CancelToken? cancelToken}) async {
    try {
      final res = await _dio.get(
        '${AppConstants.banidbBaseUrl}/angs/$ang/$sourceId',
        cancelToken: cancelToken,
      );
      return (res.data as Map<String, dynamic>)['page'] as List<dynamic>? ?? [];
    } catch (e) {
      return [];
    }
  }

  Future<List<dynamic>> getBanis({CancelToken? cancelToken}) async {
    try {
      final response = await _dio.get(
        '${AppConstants.banidbBaseUrl}/banis',
        cancelToken: cancelToken,
      );
      return response.data as List<dynamic>;
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> getBaniDetails(int baniId, {CancelToken? cancelToken}) async {
    try {
      final response = await _dio.get(
        '${AppConstants.banidbBaseUrl}/banis/$baniId',
        cancelToken: cancelToken,
      );
      return response.data as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }
}
