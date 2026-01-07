import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  // 初始化加密儲存
  static const _storage = FlutterSecureStorage();

  // 儲存 Token
  static Future<void> saveToken(String token) async {
    await _storage.write(key: 'jwt_token', value: token);
  }

  // 讀取 Token
  static Future<String?> getToken() async {
    return await _storage.read(key: 'jwt_token');
  }

  // 刪除 Token (登出)
  static Future<void> logout() async {
    await _storage.delete(key: 'jwt_token');
  }

  // 產生帶有 Token 的 Header
  static Future<Map<String, String>> getAuthHeaders() async {
    String? token = await getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token', // 配合後端 jwt.decode 的格式
    };
  }
}