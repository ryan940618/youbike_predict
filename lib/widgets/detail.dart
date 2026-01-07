import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/analyzer.dart';
import 'histogram.dart';

class StationDetail extends StatelessWidget {
  final Map<String, dynamic> stationData;
  final List<Map<String, dynamic>> bikeDetails;
  final String stationName;
  final List<Map<String, dynamic>> stations;
  final double lat;
  final double lon;
  final List<Map<String, dynamic>> stationStaticInfo;
  final bool isFavorite;
  const StationDetail({
    super.key,
    required this.stationData,
    required this.bikeDetails,
    required this.stationName,
    required this.stations,
    required this.lat,
    required this.lon,
    required this.stationStaticInfo,
    required this.isFavorite
  });

	Future<void> _openNavigation(BuildContext context) async {
	  final String destination = '$lat,$lon';
	  
	  final Uri navUri = Uri.parse('google.navigation:q=$destination&mode=b');
	  final Uri mapUri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$destination&travelmode=bicycling');

	  try {
		if (await canLaunchUrl(navUri)) {
		  await launchUrl(navUri);
		} else if (await canLaunchUrl(mapUri)) {
		  await launchUrl(mapUri, mode: LaunchMode.externalApplication);
		} else {
		  throw '無法開啟地圖或導航 App';
		}
	  } catch (e) {
		if (context.mounted) {
		  ScaffoldMessenger.of(context).showSnackBar(
			SnackBar(content: Text('導航啟動失敗: $e')),
		  );
		}
	  }
	}

  @override
  Widget build(BuildContext context) {
    //final likelyTimes = Analyzer.predictFutureLikely(stationData['station_no']);
    final nearbyStations = Analyzer.formattedFindNearby(
      lat: lat,
      lon: lon,
      realTimeStations: stations,
      stationStaticInfo: stationStaticInfo,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                "站點名稱: $stationName",
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
                icon: const Icon(Icons.directions, color: Colors.blue),
                tooltip: '導航至此',
                onPressed: () => _openNavigation(context),
              ),
            FavoriteButton(
              stationNo: stationData['station_no'],
              initialIsFavorite: isFavorite,
            ),
          ],
        ),
          Text("編號: ${stationData['station_no']}"),
          Text("停車格總數: ${stationData['parking_spaces']}"),
          Text(
              "可借車數: ${stationData['available_spaces']}（YouBike 2.0: ${stationData['available_spaces_detail']['yb2']}, YouBike 2.0E電輔車: ${stationData['available_spaces_detail']['eyb']}）"),
          Text("空位數: ${stationData['empty_spaces']}"),
          const Divider(),
          bikeDetails.isNotEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("電輔車資訊：",
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...bikeDetails.map((bike) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Text(
                              "${bike['bike_no']} | 電量：${bike['battery_power']}%"),
                        )),
                  ],
                )
              : const SizedBox.shrink(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              const Text("附近有車站點：",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              ...nearbyStations.map((s) => Text("• $s")),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<Map<int, double>>(
            future: Analyzer.getHourlyAvg(stationData['station_no']),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return CircularProgressIndicator();
              } else if (snapshot.hasError) {
                return Text("錯誤: ${snapshot.error}");
              } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Text("沒有資料");
              }

              return HourlyHistogram(
                data: snapshot.data!,
                title: "每小時平均可借車數",
                color: Colors.green,
              );
            },
          ),
          const SizedBox(height: 12),
          FutureBuilder<Map<int, double>>(
            future: Analyzer.getHourlyAvgDelta(stationData['station_no']),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return CircularProgressIndicator();
              } else if (snapshot.hasError) {
                return Text("錯誤: ${snapshot.error}");
              } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Text("沒有資料");
              }

              return HourlyHistogram(
                data: snapshot.data!,
                title: "每小時車輛流動量",
                color: Colors.orange,
              );
            },
          ),
        ],
      ),
    );
  }
}

class FavoriteButton extends StatefulWidget {
  final String stationNo;
  final bool initialIsFavorite;

  const FavoriteButton({
    super.key,
    required this.stationNo,
    required this.initialIsFavorite,
  });

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  late bool isFavorite;
  bool isPending = false; // 防止連續點擊

  @override
  void initState() {
    super.initState();
    isFavorite = widget.initialIsFavorite;
  }

  Future<void> _toggle() async {
    if (isPending) return;
    
    setState(() => isPending = true);
    
    final action = isFavorite ? 'remove' : 'add';
    final result = await Analyzer.toggleFavorite(widget.stationNo, action);

    if (result['success']) {
      setState(() {
        isFavorite = !isFavorite;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("操作失敗: ${result['message']}")),
      );
    }
    
    setState(() => isPending = false);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(
        isFavorite ? Icons.favorite : Icons.favorite_border,
        color: isFavorite ? Colors.red : Colors.grey,
      ),
      onPressed: isPending ? null : _toggle,
    );
  }
}