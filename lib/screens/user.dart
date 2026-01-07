import 'package:flutter/material.dart';
import '../services/analyzer.dart';
import '../services/auth.dart';
import '../services/api.dart';
import '../services/local.dart';
import '../widgets/detail.dart';
import '../screens/map.dart';

// 定義頁面狀態
enum AuthStatus { login, register, logged, offline }

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _isLoading = true;
  // 初始狀態為登入
  AuthStatus _status = AuthStatus.login;
  List<dynamic> _offlineFavorites = [];
  // 模擬從後端獲取的資料
  Map<String, dynamic>? _userData;
  List<dynamic> _recentStations = [];
  List<dynamic> _favoriteStations = [];

@override
  void initState() {
    super.initState();
    // 2. 頁面初始化時立即檢查登入狀態
    _checkLoginStatus();
  }

Future<void> _checkLoginStatus() async {
  try {
    String? token = await AuthService.getToken();
    if (token != null) {
      final result = await Analyzer.fetchUserProfile();
      if (result['success']) {
        // 先讀取本地資料
        _offlineFavorites = await LocalService.getOfflineFavorites();
        
        if (mounted) {
          setState(() {
            _recentStations = result['data']['recent_stations'];
            _favoriteStations = result['data']['favorite_stations'];
            _status = AuthStatus.logged;
          });
        }
        return;
      }
    }
    if (mounted) setState(() => _status = AuthStatus.login);
  } catch (e) {
    print("登入檢查發生錯誤: $e");
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}

  // 控制輸入框
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  // 切換頁面狀態
  void _switchStatus(AuthStatus newStatus) {
    setState(() {
      _status = newStatus;
      _userController.clear();
      _passController.clear();
    });
  }

// 在 AccountPage 內部的方法
void _onLoginPressed() async {
  // 1. 呼叫 API Function
  final result = await Analyzer.login(_userController.text, _passController.text);

  // 2. 根據回傳內容執行 UI SetState
  if (result['success']) {
    // 儲存 Token
    await AuthService.saveToken(result['token']);
    
    // 切換狀態並抓取 Profile
    _onFetchProfile(); 
    _switchStatus(AuthStatus.logged);
  } else {
    // 顯示錯誤 Snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'])),
    );
  }
}

void _onFetchProfile() async {
  final result = await Analyzer.fetchUserProfile();

  if (result['success']) {
    setState(() {
      _recentStations = result['data']['recent_stations'];
      _favoriteStations = result['data']['favorite_stations'];
    });
  } else {
    if (result['isTokenExpired'] == true) {
      AuthService.logout();
      _switchStatus(AuthStatus.login);
    }
    // 提示錯誤
    print(result['message']);
  }
}
void _onRegisterPressed() async {
  final result = await Analyzer.register(_userController.text, _passController.text);

  if (result['success']) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("註冊成功！請登入")),
    );
    _switchStatus(AuthStatus.login); // 註冊成功後導向登入頁
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'])),
    );
  }
}

Future<void> _onLogoutPressed() async {
  await AuthService.logout();
    setState(() {
      _status = AuthStatus.login;
      _userData = null;
      _recentStations = [];
      _favoriteStations = [];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("您已成功登出")),
    );
}
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("會員中心")),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator()) 
        : AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _buildBody(),
          ),
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case AuthStatus.login:
        return _buildLoginView();
      case AuthStatus.register:
        return _buildRegisterView();
      case AuthStatus.logged:
        return _buildLoggedView();
      case AuthStatus.offline:
        return _buildOfflineView();
    }
  }

  // 1. 登入容器
  Widget _buildLoginView() {
    return Padding(
      key: const ValueKey("login"),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("登入帳號", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          TextField(controller: _userController, decoration: const InputDecoration(labelText: "帳號")),
          TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: "密碼")),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => _onLoginPressed(),
            child: const Text("立即登入"),
          ),
          TextButton(
            onPressed: () => _switchStatus(AuthStatus.register),
            child: const Text("還沒有帳號？前往註冊"),
          ),
        ],
      ),
    );
  }

  // 2. 註冊容器
  Widget _buildRegisterView() {
    return Padding(
      key: const ValueKey("register"),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("註冊新會員", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          TextField(controller: _userController, decoration: const InputDecoration(labelText: "設定帳號")),
          TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: "設定密碼")),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => _onRegisterPressed(),
            child: const Text("確認註冊"),
          ),
          TextButton(
            onPressed: () => _switchStatus(AuthStatus.login),
            child: const Text("已有帳號？前往登入"),
          ),
        ],
      ),
    );
  }

  // 3. 已登入容器 (顯示最近與最愛)
  Widget _buildLoggedView() {
    return SingleChildScrollView(
      key: const ValueKey("logged"),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          _stationSection("最近使用站點", Icons.history, Colors.blue, _recentStations),
          const SizedBox(height: 20),
          _stationSection("我的最愛站點", Icons.favorite, Colors.red, _favoriteStations),
          const SizedBox(height: 30),
          OutlinedButton(
            onPressed: () => _onLogoutPressed(),
            child: const Text("登出帳號"),
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineView() {
  return SingleChildScrollView(
    key: const ValueKey("offline"),
    padding: const EdgeInsets.all(16.0),
    child: Column(
      children: [
        if (_status == AuthStatus.logged || _status == AuthStatus.offline)
          ElevatedButton.icon(
            onPressed: () => _syncLogic(fromLoggedToOffline: false), 
            icon: const Icon(Icons.cloud_upload),
            label: const Text("以離線資料覆蓋雲端"),
          ),
        const SizedBox(height: 10),
        _stationSection("離線最愛", Icons.cloud_off, Colors.grey, _offlineFavorites),
        const SizedBox(height: 20),
        TextButton(
          onPressed: () => setState(() => _status = AuthStatus.logged),
          child: const Text("返回線上模式"),
        )
      ],
    ),
  );
}


  // 站點列表通用容器
  Widget _stationSection(String title, IconData icon, Color color, List data) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          const Divider(),
          if (data.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: Text("目前暫無資料", style: TextStyle(color: Colors.grey))),
            )
else
          ...data.map((item) {
            Map<String, dynamic>? staticData = MapPage.stationStaticInfo.firstWhere(
            (info) => info['station_no'] == item['station_no'],
            orElse: () => <String, dynamic>{},
          );
            final lat = staticData['lat'];
            final lon = staticData['lon'];
            final name = staticData['name'];

            return ListTile(
              title: Text("站點: $name"),
              subtitle: Text("剩餘車位: ${item['available_spaces']}"),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                try {
                  final stationName = name;
                    final infoJson = await fetchStationInfo(lat, lon);
                    final stationData = infoJson['retVal'][0];
                    final stationNo = stationData['station_no'];
                    final bikeDetails = await fetchStationDetail(stationNo);
                    final bool isFav = _favoriteStations.any((s) => s['station_no'] == stationNo);
                    Analyzer.recordClick(stationNo);
                    showModalBottomSheet(
                      context: context,
                      builder: (context) => StationDetail(
                        stationData: stationData,
                        bikeDetails: bikeDetails,
                        stationName: stationName,
                        stations: MapPage.stations,
                        lat: lat,
                        lon: lon,
                        stationStaticInfo: MapPage.stationStaticInfo,
                        isFavorite: isFav
                      ),
                    );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('資料讀取失敗：$e')));
                }
              },
            );
          }),
      ],
    ),
  );
}

  Future<void> _syncLogic({required bool fromLoggedToOffline}) async {
  setState(() => _isLoading = true);

  if (fromLoggedToOffline) {
    // 拿 Logged 覆蓋 Offline
    // 邏輯：直接把當前從 API 抓到的 _favoriteStations 存入本地
    await LocalService.saveOfflineFavorites(_favoriteStations);
    _offlineFavorites = List.from(_favoriteStations);
  } else {
    // 拿 Offline 覆蓋 Logged (雲端)
    // 1. 取得兩邊的 ID 集合
    final onlineIds = _favoriteStations.map((e) => e['station_no'].toString()).toSet();
    final offlineIds = _offlineFavorites.map((e) => e['station_no'].toString()).toSet();

    // 2. 比對差異
    // 多出的 (在線上但不在離線) -> 刪除 (unfavorite)
    final toRemove = onlineIds.difference(offlineIds);
    // 少的 (在離線但不在線上) -> 增加 (favorite)
    final toAdd = offlineIds.difference(onlineIds);

    // 3. 執行 API 循環
    for (var id in toRemove) {
      await Analyzer.toggleFavorite(id, 'remove');
    }
    for (var id in toAdd) {
      await Analyzer.toggleFavorite(id, 'add');
    }
    
    // 4. 重新抓取線上資料以保持同步
    _onFetchProfile();
  }

  setState(() => _isLoading = false);
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("同步完成")));
}
}