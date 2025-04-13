import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:solben_app/screens/search_screen.dart';
import 'package:solben_app/screens/settings_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // cloud_firestoreパッケージをインポート
import 'dart:async'; // Futureのために追加 (念のため)
import 'package:solben_app/screens/registration_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Solben App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const MainScreen(), // 最初に表示するのは MainScreen
    );
  }
}

// GoogleMap表示とマーカー読み込みを担当するStatefulWidget
class MapWidget extends StatefulWidget {
  const MapWidget({super.key});

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> {
  Set<Marker> _markers = {}; // 地図に表示するマーカーのセット
  bool _isLoading = true; // データロード中フラグ
  late GoogleMapController mapController; // マップコントローラー

  @override
  void initState() {
    super.initState();
    _loadToiletMarkers(); // Firestoreからデータを取得
  }

  // Firestoreからトイレデータを読み込みマーカーを作成するメソッド
  Future<void> _loadToiletMarkers() async {
    if (!mounted) return; // 画面が破棄されている場合は処理を中断

    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot = await FirebaseFirestore.instance.collection('toilets').get();
      final Set<Marker> tempMarkers = {};
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;

        if (data == null) continue;

        final locationData = data['location'] as GeoPoint?;
        final style = data['style'] as String? ?? '不明'; // styleがnullの場合に備えてデフォルト値を設定
        final cleanliness = data['cleanliness'] as double? ?? 0.0; // cleanlinessがnullの場合に備えてデフォルト値を設定

        if (locationData != null) {
          final lat = locationData.latitude;
          final lng = locationData.longitude;
          final position = LatLng(lat, lng);

          final marker = Marker(
            markerId: MarkerId(doc.id),
            position: position,
            infoWindow: InfoWindow(
              title: '様式: $style', // 動的に設定
              snippet: '清潔度: $cleanliness', // 動的に設定
            ),
            onTap: () {
              _showToiletDetails(doc.id, data); // マーカータップ時に詳細情報を表示
            },
          );

          tempMarkers.add(marker);
        }
      }

      if (mounted) {
        setState(() {
          _markers = tempMarkers;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('### エラー発生 loading toilet data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // マーカータップ時にトイレの詳細情報を表示するメソッド
  void _showToiletDetails(String docId, Map<String, dynamic> data) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'トイレ情報',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text('ドキュメントID: $docId'),
              Text('様式: ${data['style'] ?? '不明'}'),
              Text('清潔度: ${data['cleanliness'] ?? '不明'}'),
              // 他の情報を表示する場合はここに追加
            ],
          ),
        );
      },
    );
  }

  // マップが作成されたときに呼ばれる
  void _onMapCreated(GoogleMapController controller) {
    mapController = controller;
  }

  @override
  Widget build(BuildContext context) {
    // 初期表示位置（サンフランシスコ周辺）
    const LatLng center = LatLng(37.785834, -122.406417);
    return _isLoading
        ? const Center(child: CircularProgressIndicator()) // ロード中はインジケータ表示
        : GoogleMap( // ロード完了後に地図表示
            onMapCreated: _onMapCreated,
            initialCameraPosition: const CameraPosition(
              target: center,
              zoom: 15.0,
            ),
            markers: _markers, // 状態変数からマーカーセットを渡す
          );
  }
}


// アプリ全体のナビゲーションを管理する画面
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0; // IndexedStack のインデックス (0:地図, 1:検索, 2:設定)

  // IndexedStack で切り替える主要3画面のリスト
  final List<Widget> _screens = [
    const MapWidget(), // 地図表示ウィジェット
    const SearchScreen(), // 検索画面 (仮)
    const SettingsScreen(), // 設定画面 (仮)
  ];

  // BottomNavigationBar のタップイベント処理
  void _onItemTapped(int index) {
    // 登録ボタン (index 1) が押された場合
    if (index == 1) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const RegistrationScreen()),
      );
      // 登録ボタンはタブ切り替えではないので _selectedIndex は変更しない
    } else {
      // 他のボタン (index 0, 2, 3) が押された場合
      setState(() {
        // BottomNavigationBarのインデックスをIndexedStackのインデックスにマッピング
        if (index == 0) {
          _selectedIndex = 0; // ホーム/地図
        } else if (index == 2) {
          _selectedIndex = 1; // 検索
        } else if (index == 3) {
          _selectedIndex = 2; // 設定
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack( // 選択されたインデックスの画面のみを表示
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed, // 常にラベルを表示しない場合はfixed
        showSelectedLabels: false,          // 選択中のラベルを非表示
        showUnselectedLabels: false,        // 非選択中のラベルを非表示
        selectedItemColor: Colors.orange,   // 選択中の色
        unselectedItemColor: Colors.grey,   // 非選択中の色
        backgroundColor: Colors.white,      // 背景色
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: '', // ラベルは空
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_location_alt_outlined), // 仮アイコン
            label: '',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: '',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: '',
          ),
        ],
        // 現在選択されているタブに応じてハイライトするアイコンのインデックスを計算
        currentIndex: _selectedIndex == 0 ? 0 : (_selectedIndex == 1 ? 2 : 3),
        onTap: _onItemTapped, // タップ時の処理を呼び出す
      ),
    );
  }
}