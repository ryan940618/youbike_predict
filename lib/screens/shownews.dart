import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;
import 'dart:convert';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:url_launcher/url_launcher.dart';

class ShowNewsPage extends StatefulWidget {
  final String url;

  const ShowNewsPage({super.key, required this.url});

  @override
  State<ShowNewsPage> createState() => _ShowNewsPageState();
}

class _ShowNewsPageState extends State<ShowNewsPage> {
  bool _isLoading = true;
  String _errorMsg = '';
  Map<String, dynamic>? _contentData;

  @override
  void initState() {
    super.initState();
    _fetchDetail();
  }

  Future<void> _fetchDetail() async {
    setState(() {
      _isLoading = true;
      _errorMsg = '';
    });

    try {
      final response = await http.get(Uri.parse(widget.url));

      if (response.statusCode == 200) {
        var document = parser.parse(response.body);
        var scriptTag = document.getElementById('__NEXT_DATA__');

        if (scriptTag != null) {
          final Map<String, dynamic> rawJson = jsonDecode(scriptTag.text);
          final detail = rawJson['props']['pageProps']['newSingleContentRes']['retVal'];

          setState(() {
            _contentData = detail;
            _isLoading = false;
          });
        } else {
          throw '無法解析頁面內容資料';
        }
      } else {
        throw '連線失敗 (${response.statusCode})';
      }
    } catch (e) {
      setState(() {
        _errorMsg = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("公告詳情"),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMsg.isNotEmpty
              ? _buildErrorView()
              : _buildContentView(),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(_errorMsg, textAlign: TextAlign.center),
            TextButton(onPressed: _fetchDetail, child: const Text("重試")),
          ],
        ),
      ),
    );
  }

  Future<void> _launchUrl(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('無法開啟連結')));
    }
  }

  Widget _buildContentView() {
    if (_contentData == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. 標題
          Text(
            _contentData!['title'] ?? "",
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          
          // 2. 張貼日期與更新時間
          Row(
            children: [
              const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text(
                "發布日期：${_contentData!['start_date'].split(' ')[0]}",
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ],
          ),
          const Divider(height: 32),

          // 3. 封面圖片 (如果有)
          if (_contentData!['cover_img'] != null && _contentData!['cover_img'].toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  _contentData!['cover_img'],
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                ),
              ),
            ),

          // 4. 主要 HTML 內容
          // 使用 HtmlWidget 渲染公告中的富文本與圖片
          HtmlWidget(
            _contentData!['content'] ?? "",
            textStyle: const TextStyle(fontSize: 16, height: 1.5),
            onTapUrl: (url) {
              _launchUrl(url);
              return true; 
            },
          ),
          
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}