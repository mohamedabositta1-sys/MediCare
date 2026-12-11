// ============================================================
//  الاتصال بـ statistics_api.php (نفس أسلوب ApiService في M6)
// ============================================================
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'stats_models.dart';

class StatsApiResult {
  const StatsApiResult({required this.success, required this.message, this.data});

  final bool success;
  final String message;
  final dynamic data;

  Map<String, dynamic> get dataMap => asMap(data);
}

class StatsApi {
  /// كل النداءات بتعدي من هنا: GET للقراءة، POST للكتابة.
  static Future<StatsApiResult> request(
    String action, {
    Map<String, String> params = const <String, String>{},
    String method = 'GET',
    String? base,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final String endpoint = base ?? statsApiBase;
    final Map<String, String> query = <String, String>{'action': action};
    params.forEach((String key, String value) => query[key] = value);
    if (method != 'GET') {
      query['_method'] = method;
    }

    try {
      final Uri uri = Uri.parse(endpoint).replace(queryParameters: query);
      http.Response response;
      if (method == 'GET') {
        response = await http.get(uri).timeout(timeout);
      } else {
        response = await http
            .post(uri, headers: <String, String>{'Content-Type': 'application/json'}, body: jsonEncode(params))
            .timeout(timeout);
      }
      return _parse(response);
    } catch (error) {
      return StatsApiResult(
        success: false,
        message: 'مش قادر أوصل للسيرفر: $error',
      );
    }
  }

  static StatsApiResult _parse(http.Response response) {
    if (response.bodyBytes.isEmpty) {
      return const StatsApiResult(success: false, message: 'رد فاضي من السيرفر');
    }
    try {
      final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        return const StatsApiResult(success: false, message: 'رد السيرفر مش JSON متوقع');
      }
      final Map<String, dynamic> body = Map<String, dynamic>.from(decoded);
      return StatsApiResult(
        success: body['success'] == true,
        message: asString(body['message']),
        data: body['data'],
      );
    } catch (error) {
      return StatsApiResult(success: false, message: 'مش قادر أقرا رد السيرفر: $error');
    }
  }

  static Future<StatsApiResult> ping() => request('ping');

  static Future<StatsApiResult> overview({
    required int userId,
    required String from,
    required String to,
    int? viewerId,
  }) {
    final Map<String, String> params = <String, String>{
      'user_id': '$userId',
      'from': from,
      'to': to,
    };
    if (viewerId != null) params['viewer_id'] = '$viewerId';
    return request('stats_overview', params: params);
  }

  static Future<StatsApiResult> weekly({
    required int userId,
    int weeks = 4,
    int? viewerId,
  }) {
    final Map<String, String> params = <String, String>{
      'user_id': '$userId',
      'weeks': '$weeks',
    };
    if (viewerId != null) params['viewer_id'] = '$viewerId';
    return request('stats_weekly', params: params);
  }

  static Future<StatsApiResult> medicineStats({
    required int userId,
    required int medicineId,
    required String from,
    required String to,
    int? viewerId,
  }) {
    final Map<String, String> params = <String, String>{
      'user_id': '$userId',
      'medicine_id': '$medicineId',
      'from': from,
      'to': to,
    };
    if (viewerId != null) params['viewer_id'] = '$viewerId';
    return request('medicine_stats', params: params);
  }

  static Future<StatsApiResult> monthlyReport({
    required int userId,
    required String month,
    int? viewerId,
  }) {
    final Map<String, String> params = <String, String>{
      'user_id': '$userId',
      'month': month,
    };
    if (viewerId != null) params['viewer_id'] = '$viewerId';
    return request('report_monthly', params: params);
  }

  static Future<StatsApiResult> saveReport({
    required int userId,
    required String month,
  }) {
    return request(
      'report_save',
      method: 'POST',
      params: <String, String>{'user_id': '$userId', 'month': month},
    );
  }

  static Future<StatsApiResult> reportsList({required int userId, int? viewerId}) {
    final Map<String, String> params = <String, String>{'user_id': '$userId'};
    if (viewerId != null) params['viewer_id'] = '$viewerId';
    return request('reports_list', params: params);
  }

  static Future<StatsApiResult> reportGet({
    required int userId,
    required int reportId,
    int? viewerId,
  }) {
    final Map<String, String> params = <String, String>{
      'user_id': '$userId',
      'report_id': '$reportId',
    };
    if (viewerId != null) params['viewer_id'] = '$viewerId';
    return request('report_get', params: params);
  }

  static Future<StatsApiResult> deleteReport({
    required int userId,
    required int reportId,
  }) {
    return request(
      'report_delete',
      method: 'DELETE',
      params: <String, String>{'user_id': '$userId', 'report_id': '$reportId'},
    );
  }

  /// تسجيل جرعة واحدة - ده اللي M2 (الشاشة الرئيسية) بتناديه.
  static Future<StatsApiResult> markDose({
    required int userId,
    required int medicineId,
    required String date,
    required String time,
    required String status,
  }) {
    return request(
      'dose_log_mark',
      method: 'POST',
      params: <String, String>{
        'user_id': '$userId',
        'medicine_id': '$medicineId',
        'date': date,
        'time': time,
        'status': status,
      },
    );
  }

  /// المرضى اللي بيتابعهم المستخدم - من M6 (family_patients_list).
  static Future<List<FamilyPatient>> familyPatients(int userId) async {
    final StatsApiResult result = await request(
      'family_patients_list',
      base: familyApiBase,
      params: <String, String>{'user_id': '$userId', 'role': 'family'},
    );
    if (!result.success) return <FamilyPatient>[];
    return asMapList(result.dataMap['links']).map(FamilyPatient.fromJson).toList();
  }
}
