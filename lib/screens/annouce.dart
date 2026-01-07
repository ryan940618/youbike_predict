import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import './shownews.dart';

class NewsItem {
  final String date;
  final String title;
  final String url;
  final String id;

  NewsItem({required this.date, required this.title, required this.url, required this.id});
}

class AnnouncePage extends StatefulWidget {
  const AnnouncePage({super.key});

  @override
  State<AnnouncePage> createState() => _AnnouncePageState();
}

class _AnnouncePageState extends State<AnnouncePage> {
  List<NewsItem> _newsList = [];
  bool _isLoading = true;
  String _errorMsg = '';

  final Map<String, String> _regions = {
    "main": "不分區",
    "taipei": "臺北市",
    "ntpc": "新北市",
    "tycg": "桃園市",
    "hsinchu": "新竹縣",
    "hccg": "新竹市",
    "sipa": "新竹科學園區",
    "miaoli": "苗栗縣",
    "i": "臺中市",
    "chiayi": "嘉義市",
    "cyhg": "嘉義縣",
    "tainan": "臺南市",
    "kcg": "高雄市",
    "pthg": "屏東縣",
    "taitung": "臺東縣",
  };

  final Map<String, String> _types = {
    "service": "最新消息",
    "status": "站點公告",
  };

  String _selectedRegion = "main";
  String _selectedType = "service";

  @override
  void initState() {
    super.initState();
    _fetchNews();
  }

  Future<void> _fetchNews() async {
    setState(() {
      _isLoading = true;
      _errorMsg = '';
    });

    final url = 'https://www.youbike.com.tw/region/$_selectedRegion/news/$_selectedType/';
    
    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        var document = parser.parse(response.body);
        var scriptTag = document.getElementById('__NEXT_DATA__');

        if (scriptTag != null) {
          final Map<String, dynamic> rawJson = jsonDecode(scriptTag.text);
          
          final List<dynamic> newsData = rawJson['props']['pageProps']['newsV2SearchRes']['retVal']['data'];

          List<NewsItem> tempList = newsData.map((item) {
            return NewsItem(
              id: item['_id'],
              title: item['title'],
              date: item['start_date'].toString().split(' ')[0],
              url: 'https://www.youbike.com.tw/region/$_selectedRegion/news/$_selectedType/${item['_id']}',
            );
          }).toList();

          setState(() {
            _newsList = tempList;
            _isLoading = false;
          });
        } else {
          throw '找不到公告資料區塊';
        }
      } else {
        setState(() {
          _errorMsg = '無法獲取公告 (${response.statusCode})';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMsg = '解析失敗：資料結構已更動';
        _isLoading = false;
      });
      print(e);
    }
  }

  Future<void> _launchUrl(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('無法開啟連結')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("最新公告"),
      actions: [
          DropdownButton<String>(
            value: _selectedType,
            icon: const Icon(Icons.arrow_drop_down, color: Colors.orange),
            underline: Container(),
            onChanged: (String? newValue) {
              if (newValue != null && newValue != _selectedType) {
                setState(() {
                  _selectedType = newValue;
                });
                _fetchNews();
              }
            },
            items: _types.entries.map<DropdownMenuItem<String>>((entry) {
              return DropdownMenuItem<String>(
                value: entry.key,
                child: Text(entry.value, style: const TextStyle(fontSize: 14)),
              );
            }).toList(),
          ),
          DropdownButton<String>(
            value: _selectedRegion,
            icon: const Icon(Icons.arrow_drop_down, color: Colors.orange),
            underline: Container(),
            onChanged: (String? newValue) {
              if (newValue != null && newValue != _selectedRegion) {
                setState(() {
                  _selectedRegion = newValue;
                });
                _fetchNews();
              }
            },
            items: _regions.entries.map<DropdownMenuItem<String>>((entry) {
              return DropdownMenuItem<String>(
                value: entry.key,
                child: Text(entry.value, style: const TextStyle(fontSize: 14)),
              );
            }).toList(),
          ),
        ],),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMsg.isNotEmpty
              ? _buildErrorView()
              : _buildNewsList(),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.info_outline, size: 48, color: Colors.grey),
          const SizedBox(height: 16),
          Text(_errorMsg, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 8),
          const Text("該地區目前可能暫無服務公告"),
          TextButton(onPressed: _fetchNews, child: const Text("重試")),
        ],
      ),
    );
  }

  Widget _buildNewsList() {
    return RefreshIndicator(
      onRefresh: _fetchNews,
      child: _newsList.isEmpty 
        ? const Center(child: Text("目前暫無公告資料"))
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _newsList.length,
            itemBuilder: (context, index) {
              final news = _newsList[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.orange.withOpacity(0.2)),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(news.date, style: const TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(height: 8),
                      Text(news.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  trailing: const Icon(Icons.open_in_new, size: 20, color: Colors.grey),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ShowNewsPage(url: news.url),
                      ),
                    );
                  },
                ),
              );
            },
          ),
    );
  }
}