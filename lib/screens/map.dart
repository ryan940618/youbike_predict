import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/sampler.dart';
import '../widgets/settings.dart';
import '../services/api.dart';
import '../widgets/detail.dart';
import '../widgets/search.dart';
import '../services/analyzer.dart';
import '../services/auth.dart';
import '../services/local.dart';
class MapPage extends StatefulWidget {
  const MapPage({super.key, required this.title});
  final String title;
  static List<Map<String, dynamic>> stationStaticInfo = [];
  static List<Map<String, dynamic>> stations = [];
  static void addStationData(Map<String, dynamic> stationData) {
    stationStaticInfo.add(stationData);
  }

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  late final MapController mapController;
  String timestamp = "正在載入...";
  static List<Map<String, dynamic>> get stationStaticInfo => MapPage.stationStaticInfo;
  static List<Map<String, dynamic>> get stations  => MapPage.stations;
  late final Sampler sampler;
  Map<String, dynamic> currentConfig = {};

  bool isSatelliteMap = true;

  static const satelliteUrl = 'https://mt0.google.com/vt/lyrs=s&hl=en&x={x}&y={y}&z={z}&s=Ga';
  static const digitalMapUrl = 'https://mt0.google.com/vt/lyrs=m&hl=en&x={x}&y={y}&z={z}&s=Ga';  // 数字地图
  List<dynamic> _favoriteStations = [];

  @override
  void initState() {
    mapController = MapController();
    super.initState();
    sampler = Sampler();
    fetchStations().then((stations) {
      for (var station in stations) {
        MapPage.addStationData({
          'station_no': station.id,
          'name': station.name,
          'lat': station.lat,
          'lon': station.lon,
        });
      }
      return stations;
    });

    sampler.startJob(
      onLog: (msg) => print("[Log]$msg"),
      onStationsUpdated: onStationsUpdated,
    );
  }

  void focusMap(double lat, double lng) {
    mapController.move(LatLng(lat, lng), 20.0);
  }

  @override
  void dispose() {
    sampler.stopLogging();
    super.dispose();
  }

  void _onFetchFavorite() async {
  final result = await Analyzer.fetchUserProfile();

  if (result['success']) {
    setState(() {
      _favoriteStations = result['data']['favorite_stations'];
    });
  } else {
    if (result['isTokenExpired'] == true) {
      AuthService.logout();
    }
    // 提示錯誤
    print(result['message']);
    _favoriteStations = LocalService.getOfflineFavorites() as List;

  }
}

  List<Marker> markers = [];

  void updateMarkers() {
    int count = 0;
    markers = stations
        .map((station) {
          Map<String, dynamic>? staticData = stationStaticInfo.firstWhere(
            (info) => info['station_no'] == station['station_no'],
            orElse: () => <String, dynamic>{},
          );

          if (staticData.isEmpty) return null;
          count++;
          final lat = staticData['lat'];
          final lon = staticData['lon'];
          final name = staticData['name'];
          final color = getColorByAvailability(station['available_spaces']);
          return Marker(
              width: 25,
              point: LatLng(lat, lon),
              child: GestureDetector(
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
                        stations: stations,
                        lat: lat,
                        lon: lon,
                        stationStaticInfo: stationStaticInfo,
                        isFavorite: isFav,
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('資料讀取失敗：$e')),
                    );
                  }
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(8),
                ),
              ));
        })
        .whereType<Marker>()
        .toList();
    print("共更新站點 ${count} 站");
  }

  Color getColorByAvailability(int availableSpaces) {
    if (availableSpaces == 0) return Colors.red;
    if (availableSpaces < 5) return Colors.orange;
    return Colors.green;
  }

  void onStationsUpdated(List<Map<String, dynamic>> newStations) {
    setState(() {
      MapPage.stations = newStations;
      updateMarkers();
      timestamp = DateTime.now().toString();
    });
  }

  void _openSettings() {
    showDialog(
      context: context,
      builder: (context) => SettingsDialog(
        sampler: sampler,
        onStartLogging: () async {
          final success = await sampler.startLogging(); // 修改這邊回傳 bool
          return success;
        },
        onStopLogging: () async {
          await sampler.stopLogging();
        },
      ),
    );
  }

  void _openAnnouncePage(BuildContext context) {
    Navigator.pushNamed(context, '/announce');
  }

  void _openUserPage(BuildContext context) {
    Navigator.pushNamed(context, '/account');
  }

 void _toggleMapType() {
    setState(() {
      isSatelliteMap = !isSatelliteMap;
    });
  }

 @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: const Color(0xFF292929),
        titleTextStyle: const TextStyle(
          color: Color(0xffa3a3a3),
          fontSize: 18,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.announcement),
            onPressed: () => _openAnnouncePage(context),
          ),
          IconButton(
            icon: const Icon(Icons.login),
            onPressed: () => _openUserPage(context),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: Stack(
        children: [
          SizedBox(
            width: MediaQuery.of(context).size.width,
            height: MediaQuery.of(context).size.height,
            child: FlutterMap(
              mapController: mapController,
              options: const MapOptions(
                initialCenter: LatLng(23.761, 120.958),
                initialZoom: 7.5,
              ),
              children: [
                Container(
                  color: const Color(0xFF292929),
                ),
                TileLayer(
                  urlTemplate: isSatelliteMap ? satelliteUrl : digitalMapUrl,
                ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
          
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: SearchBarWidget(
              stationList: stationStaticInfo,
              onStationSelected: (lat, lng) => focusMap(lat, lng),
            ),
          ),
          
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              height: kToolbarHeight,
              color: const Color(0xFF292929),
              padding: const EdgeInsets.symmetric(horizontal: 10.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '更新時間：',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    timestamp,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            bottom: kToolbarHeight + 20,
            right: 30,
            child: FloatingActionButton(
              onPressed: _toggleMapType,
              backgroundColor: Colors.black,
              child: Icon(
                isSatelliteMap ? Icons.map : Icons.satellite,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}