import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'dart:io';
import '../services/auth.dart';

class StationLog {
  final DateTime timestamp;
  final int availableSpaces;

  StationLog({required this.timestamp, required this.availableSpaces});
}

class Analyzer {
  static String _baseUrl = "https://localhost:5000";

  static String getBaseUrl() {
    return _baseUrl;
  }

  static setBaseUrl(String url) {
    _baseUrl = url;
  }

  static bool _allowUpload = false;

  static bool getUploadcfg() {
    return _allowUpload;
  }

  static setUploadcfg(bool value) {
    _allowUpload = value;
  }

  static Future<Map<int, double>> getHourlyAvg(String stationNo) async {
    final response =
        await http.get(Uri.parse("$_baseUrl/api/hourly_avg/$stationNo"));
    if (response.statusCode == 200) {
      //sleep(const Duration(milliseconds: 100));
      final List<dynamic> data = jsonDecode(response.body);
      return { for (var item in data) data.indexOf(item) : item.toDouble() };
    } else {
      print(response.statusCode);
      throw Exception("Failed to load hourly average data");
    }
  }

  static Future<Map<int, double>> getHourlyAvgDelta(String stationNo) async {
    final response =
        await http.get(Uri.parse("$_baseUrl/api/hourly_delta/$stationNo"));
    if (response.statusCode == 200) {
      //sleep(const Duration(milliseconds: 100));
      final Map<String, dynamic> data = jsonDecode(response.body);
      return data
          .map((key, value) => MapEntry(int.parse(key), value.toDouble()));
    } else {
      throw Exception("Failed to load hourly delta data");
    }
  }

  static Future<List<String>> predictFutureLikely(String stationNo,
      {int maxItems = 5}) async {
    final hourlyAvg = await getHourlyAvg(stationNo);
    final sorted = hourlyAvg.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return sorted.take(maxItems).map((entry) {
      final hour = entry.key;
      return "${hour.toString().padLeft(2, '0')}時15分";
    }).toList();
  }

  static List<Map<String, dynamic>> findNearby({
    required double lat,
    required double lon,
    required List<Map<String, dynamic>> realTimeStations,
    required List<Map<String, dynamic>> staticStationData,
    double maxDistanceMeters = 400,
    int maxResults = 5,
  }) {
    double distance(double lat1, double lon1, double lat2, double lon2) {
      const r = 6371000;
      final dLat = (lat2 - lat1) * 3.1415926 / 180;
      final dLon = (lon2 - lon1) * 3.1415926 / 180;
      final a = sin(dLat / 2) * sin(dLat / 2) +
          cos(lat1 * 3.1415926 / 180) *
              cos(lat2 * 3.1415926 / 180) *
              sin(dLon / 2) *
              sin(dLon / 2);
      final c = 2 * atan2(sqrt(a), sqrt(1 - a));
      return r * c;
    }

    final result = realTimeStations
        .where((s) => s['available_spaces'] > 0)
        .map((s) {
          final staticInfo = staticStationData.firstWhere(
            (e) => e['station_no'] == s['station_no'],
            orElse: () => {},
          );

          if (staticInfo.isEmpty ||
              staticInfo['lat'] == null ||
              staticInfo['lon'] == null) {
            return <String, dynamic>{};
          }

          final stationLat = staticInfo['lat'];
          final stationLon = staticInfo['lon'];

          return {
            'station_no': s['station_no'],
            'name': staticInfo['name'],
            'available_spaces': s['available_spaces'],
            'yb2': s['available_spaces_detail']?['yb2'] ?? 0,
            'eyb': s['available_spaces_detail']?['eyb'] ?? 0,
            'distance': distance(lat, lon, stationLat, stationLon).round(),
            'parking_spaces': s['parking_spaces'],
          };
        })
        .whereType<Map<String, dynamic>>()
        .where((s) => s['distance'] != null && s['distance'] > 0)
        .toList();

    result.removeWhere((s) => s.isEmpty);

    result.sort((a, b) => a['distance'].compareTo(b['distance']));
    result.length = min(maxResults, result.length);

    return result;
  }

  static List<String> formattedFindNearby({
    required double lat,
    required double lon,
    required List<Map<String, dynamic>> realTimeStations,
    required List<Map<String, dynamic>> stationStaticInfo,
    int maxResults = 5,
  }) {
    final results = findNearby(
      lat: lat,
      lon: lon,
      realTimeStations: realTimeStations,
      maxResults: maxResults,
      staticStationData: stationStaticInfo,
    );

    return results.map((s) {
      final name = (s['name'] ?? '無站名').replaceAll('YouBike2.0_', '');
      final distance = s['distance']?.toStringAsFixed(0) ?? '?';
      final available = s['available_spaces'] ?? 0;
      final total = s['parking_spaces'] ?? 0;
      final yb2 = s['yb2'] ?? 0;
      final eyb = s['eyb'] ?? 0;

      return "$name(${distance}m)\n車輛數:$available/$total (YouBike 2.0: $yb2 電輔車: $eyb)";
    }).toList();
  }

  static Future<void> uploadLogFile(File file) async {
    if (_allowUpload) {
      try {
        final url = Uri.parse('$_baseUrl/upload');
        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: await file.readAsString(),
        );

        if (response.statusCode == 200) {
          print("上傳成功: ${file.path}");
        } else {
          print("上傳失敗: ${response.statusCode} ${response.body}");
        }
      } catch (e) {
        print("上傳失敗: $e");
      }
    }
  }
  static Future<Map<String, dynamic>> login(String username, String password) async {
  final url = Uri.parse("$_baseUrl/api/auth/login");
  
  try {
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'password': password,
      }),
    );

    final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'token': data['token'], 'user': data['user']};
      } else {
        return {'success': false, 'message': data['error'] ?? '登入失敗'};
      }
  } catch (e) {
    return {'success': false, 'message': '登入時發生錯誤: $e'};
  }
}

static Future<Map<String, dynamic>> fetchUserProfile() async {
    try {
      final headers = await AuthService.getAuthHeaders();
      final response = await http.get(
        Uri.parse('$_baseUrl/api/user/profile'),
        headers: headers,
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'data': data['data']};
      } else if (response.statusCode == 401) {
        return {'success': false, 'isTokenExpired': true, 'message': '登入已過期'};
      } else {
        return {'success': false, 'message': '無法讀取資料'};
      }
    } catch (e) {
      return {'success': false, 'message': '網路連線異常: $e'};
    }
  }
  static Future<Map<String, dynamic>> register(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 201) { // 注意後端成功註冊回傳的是 201
        return {'success': true, 'message': '註冊成功'};
      } else {
        return {'success': false, 'message': data['error'] ?? '註冊失敗'};
      }
    } catch (e) {
      return {'success': false, 'message': '網路連線異常: $e'};
    }
  }

  // --- 站點點擊記錄 API ---
  static Future<void> recordClick(String stationId) async {
    try {
      final headers = await AuthService.getAuthHeaders();
      final response = await http.post(
        Uri.parse('$_baseUrl/api/user/click'),
        headers: headers,
        body: jsonEncode({'station_id': stationId}),
      );

      if (response.statusCode == 401) {
        print("Token 已過期，無法記錄點擊");
      }
    } catch (e) {
      print("點擊記錄發送失敗: $e");
    }
  }

static Future<Map<String, dynamic>> toggleFavorite(String stationId, String action) async {
  try {
    final headers = await AuthService.getAuthHeaders();
    final response = await http.post(
      Uri.parse('$_baseUrl/api/user/favorite'),
      headers: headers,
      body: jsonEncode({
        'station_id': stationId,
        'action': action,
      }),
    );

    if (response.statusCode == 200) {
      return {'success': true};
    } else {
      return {'success': false, 'message': '操作失敗'};
    }
  } catch (e) {
    return {'success': false, 'message': '網路異常'};
  }
}

  static Future<bool> syncFavoriteAction(String stationId, bool isAdd) async {
  final action = isAdd ? 'add' : 'remove';
  final res = await toggleFavorite(stationId, action);
  return res['success'] == true;
}
}

