# YouBike通

![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)
![Flask](https://img.shields.io/badge/flask-%23000.svg?style=for-the-badge&logo=flask&logoColor=white)
![MySQL](https://img.shields.io/badge/mysql-%2300f.svg?style=for-the-badge&logo=mysql&logoColor=white)

一個基於大數據分析與雲端同步技術的YouBike個人化查詢系統。透過自動化爬蟲、資料分析模型與跨平台App開發，解決官方工具缺乏「歷史趨勢預測」與「個人化記憶」的痛點。

## 🌟 核心特色

- **📊 大數據趨勢分析**：預測未來 24 小時的借車可能性，並以視覺化直方圖呈現。
- **⚡ 即時細節呈現**：顯示即時站點車輛資訊與電量。
- **☁️ 雲端與離線同步**：實作會員系統，雲端儲存「最近使用」與「最愛站點」。
- **🗺️ 智慧導航集成**：整合Google Maps，一鍵開啟外部導航至目標站點。
- **📢 官方公告即時抓取**：即時查看官方針對各縣市之最新服務公告。

## 🛠️ 技術架構

### 前端 (Mobile App)
- **Framework**: Flutter (Dart)
- **State Management**: StatefulWidget + Lifecycle Management
- **Local Storage**: `shared_preferences` (加密資訊儲存)
- **UI Components**: 
  - `flutter_widget_from_html` (渲染官方公告)
  - `url_launcher` (啟動外部地圖與瀏覽器)
  - `CustomPainter` (時段趨勢直方圖)

### 後端 (Backend Service)
- **Engine**: Flask (Python)
- **Authentication**: JWT (JSON Web Token)
- **Database**: MySQL (由原始 JSON 遷移，並建立複合索引優化大數據查詢)
- **API Design**: RESTful API 結構

### 數據與自動化
- **Web Scraping**: 定時爬蟲機制獲取全台站點快照。
- **Data Processing**: 基於歷史記錄的每小時平均流動量運算。

## 📸 畫面預覽 (Screenshots)

| 會員中心 (Account) | 站點詳情 (Detail) | 服務公告 (Announce) |
|---|---|---|
| 雲端最愛與離線同步 | 趨勢圖與電輔車電量 | 各縣市公告切換與爬取 |

## 🚀 快速開始

### 前端設定
1. 確保已安裝 Flutter SDK。
2. 於 `services/analyzer.dart` 修改 `_baseUrl` 為你的伺服器 IP。
3. 執行 `flutter pub get`。
4. 執行 `flutter run`。

### 後端設定
1. 建立 MySQL 資料庫並匯入架構。
2. 於 `db_manager.py` 設定 `SECRET_KEY` 與資料庫連線資訊。
3. 執行 `python app.py`。

## 🏗️ 資料庫優化亮點
針對歷史紀錄表 `station_records` 建立複合索引 `(station_no, id DESC)`，將 `GROUP BY` 查詢效能從全表掃描優化為索引掃描，大幅降低 API 回應延遲。

---
感謝 **國立高雄科技大學資訊工程系** 提供資助與指導。