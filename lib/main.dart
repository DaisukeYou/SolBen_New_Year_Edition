import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:solben_app/screens/search_screen.dart';
import 'package:solben_app/screens/settings_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // cloud_firestoreパッケージをインポート
import 'dart:async'; // Futureのために追加 (念のため)
import 'package:solben_app/screens/registration_screen.dart';
import 'package:geolocator/geolocator.dart'; // 位置情報取得用
import 'package:solben_app/screens/facility_detail_sheet.dart'; // 施設詳細BottomSheet

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Solben App',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const MainScreen(), // 最初に表示するのは MainScreen
    );
  }
}

// GoogleMap表示とマーカー読み込みを担当するStatefulWidget
class MapWidget extends StatefulWidget {
  final LatLng? initialPosition; // 初期表示位置（検索結果から移動する場合）
  final String? highlightMarkerId; // ハイライトするマーカーのID
  final List<String>? highlightMarkerIds; // 複数のマーカーをハイライトする場合
  final VoidCallback? onClearSearchResults; // 検索結果クリアのコールバック

  const MapWidget({
    super.key,
    this.initialPosition,
    this.highlightMarkerId,
    this.highlightMarkerIds,
    this.onClearSearchResults,
  });

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> {
  Set<Marker> _markers = {}; // 地図に表示するマーカーのセット
  Set<Marker> _allMarkers = {}; // 全てのマーカー
  Set<Marker> _highlightedMarkers = {}; // ハイライトされたマーカー
  bool _isLoading = true; // データロード中フラグ
  bool _isHighlighting = false; // ハイライト中フラグ
  late GoogleMapController mapController; // マップコントローラー
  Position? _currentPosition; // 現在地
  Timer? _animationTimer; // アニメーション用タイマー
  double _animationScale = 1.0; // アニメーションスケール

  @override
  void initState() {
    super.initState();
    _loadToiletMarkers(); // Firestoreからデータを取得

    // 特定のマーカーをハイライトする場合
    if (widget.highlightMarkerId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _highlightSpecificMarker(widget.highlightMarkerId!);
      });
    }

    // 複数のマーカーをハイライトする場合
    if (widget.highlightMarkerIds != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _highlightMultipleMarkers(widget.highlightMarkerIds!);
      });
    }
  }

  @override
  void dispose() {
    _animationTimer?.cancel();
    super.dispose();
  }

  // Firestoreからトイレデータを読み込みマーカーを作成するメソッド
  Future<void> _loadToiletMarkers() async {
    if (!mounted) return; // 画面が破棄されている場合は処理を中断

    print('### マーカー読み込み開始');
    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('toilets').get();

      print('### Firestoreから取得したドキュメント数: ${snapshot.docs.length}');

      final Set<Marker> tempMarkers = {};
      for (var doc in snapshot.docs) {
        print('### ドキュメントID: ${doc.id}');
        final data = doc.data() as Map<String, dynamic>?;

        if (data == null) {
          print('### データがnull: ${doc.id}');
          continue;
        }

        print('### データ内容: $data');

        final locationData = data['location'] as GeoPoint?;
        final style = data['style'] as String? ?? '不明';
        final cleanliness = data['cleanliness'] as double? ?? 0.0;

        print('### 位置データ: $locationData');

        if (locationData != null) {
          final lat = locationData.latitude;
          final lng = locationData.longitude;
          final position = LatLng(lat, lng);

          print('### マーカー作成: $lat, $lng');

          final markerId = MarkerId(doc.id);
          final marker = Marker(
            markerId: markerId,
            position: position,
            infoWindow: InfoWindow(
              title: '様式: $style',
              snippet: '清潔度: $cleanliness',
            ),
            onTap: () {
              // InfoWindowを表示
              mapController.showMarkerInfoWindow(markerId);
              // 詳細ダイアログも表示
              _showToiletDetails(doc.id, data);
            },
          );

          tempMarkers.add(marker);
          print('### マーカー追加完了: ${doc.id}');
        } else {
          print('### 位置データがnull: ${doc.id}');
        }
      }

      print('### 作成されたマーカー数: ${tempMarkers.length}');

      if (mounted) {
        setState(() {
          _allMarkers = tempMarkers;
          _markers = tempMarkers;
          _isLoading = false;
        });
        print('### マーカー読み込み完了: ${_markers.length}件');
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

  // 現在地を取得するメソッド
  Future<void> _getCurrentLocation() async {
    try {
      // 位置情報の権限を確認
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('位置情報の権限が必要です')));
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('位置情報の権限が永続的に拒否されています')));
        return;
      }

      // 現在地を取得
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _currentPosition = position;
      });

      print('### 現在地取得完了: ${position.latitude}, ${position.longitude}');
    } catch (e) {
      print('### 現在地取得エラー: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('現在地の取得に失敗しました: $e')));
    }
  }

  // 周囲のトイレをハイライトするメソッド
  void _highlightNearbyToilets() async {
    print('### ハイライト機能開始');

    if (_currentPosition == null) {
      print('### 現在地が未取得、取得を開始');
      // 現在地が取得されていない場合は先に取得
      await _getCurrentLocation();
      if (_currentPosition == null) {
        print('### 現在地取得失敗、大阪駅を基準にします');
        // 現在地取得に失敗した場合は大阪駅を基準にする
        _currentPosition = Position(
          latitude: 34.702485,
          longitude: 135.495951,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
      }
    }

    print(
      '### 現在地: ${_currentPosition!.latitude}, ${_currentPosition!.longitude}',
    );
    print('### 全マーカー数: ${_allMarkers.length}');

    setState(() {
      _isHighlighting = !_isHighlighting;
    });

    if (_isHighlighting) {
      print('### ハイライトモード開始');
      // ハイライトモード: 現在地から2km以内のトイレのみ表示（テスト用に範囲を広げる）
      const double radiusInMeters = 2000.0; // 2km
      final Set<Marker> nearbyMarkers = {};

      for (final marker in _allMarkers) {
        final distance = Geolocator.distanceBetween(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
          marker.position.latitude,
          marker.position.longitude,
        );

        print(
          '### マーカー距離: ${marker.markerId.value} - ${distance.toStringAsFixed(1)}m',
        );

        if (distance <= radiusInMeters) {
          print('### 範囲内マーカー: ${marker.markerId.value}');

          final highlightedMarker = Marker(
            markerId: marker.markerId,
            position: marker.position,
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueRed,
            ),
            infoWindow: marker.infoWindow,
            onTap: marker.onTap,
            // アニメーション効果を追加
            flat: true, // 地図の傾きに合わせない
            rotation: 0, // 回転なし
            anchor: const Offset(0.5, 1.0), // アンカーポイント
          );

          nearbyMarkers.add(highlightedMarker);
        }
      }

      print('### ハイライト対象マーカー数: ${nearbyMarkers.length}');

      // デバッグ用: 対象マーカーが0件の場合は全て表示
      if (nearbyMarkers.isEmpty) {
        print('### デバッグ: 対象マーカーが0件のため、全てのマーカーを表示します');
        setState(() {
          _highlightedMarkers = _allMarkers;
          _markers = _allMarkers;
        });
      } else {
        setState(() {
          _highlightedMarkers = nearbyMarkers;
          _markers = nearbyMarkers;
        });
      }

      // ハイライトアニメーション開始
      _startHighlightAnimation();

      // 現在地にカメラを移動
      mapController.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
          16.0,
        ),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('周囲2kmのトイレをハイライトしました (${nearbyMarkers.length}件)'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      print('### 通常モードに戻る');
      // アニメーション停止
      _animationTimer?.cancel();
      setState(() {
        _animationScale = 1.0;
      });

      // 通常モード: 全てのトイレを表示
      setState(() {
        _markers = _allMarkers;
        _highlightedMarkers.clear();
      });

      // 大阪駅に戻る
      mapController.animateCamera(
        CameraUpdate.newLatLngZoom(const LatLng(34.702485, 135.495951), 15.0),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('全てのトイレを表示しました'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // 特定のマーカーをハイライトするメソッド
  void _highlightSpecificMarker(String markerId) {
    final Set<Marker> highlightedMarkers = {};

    for (final marker in _allMarkers) {
      if (marker.markerId.value == markerId) {
        // 指定されたマーカーを赤色でハイライト
        final highlightedMarker = Marker(
          markerId: marker.markerId,
          position: marker.position,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: marker.infoWindow,
          onTap: marker.onTap,
        );
        highlightedMarkers.add(highlightedMarker);
      } else {
        // 他のマーカーは通常表示
        highlightedMarkers.add(marker);
      }
    }

    setState(() {
      _markers = highlightedMarkers;
    });

    // 3秒後に通常表示に戻す
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _markers = _allMarkers;
        });
      }
    });
  }

  // 複数のマーカーをハイライトするメソッド
  void _highlightMultipleMarkers(List<String> markerIds) {
    final Set<Marker> highlightedMarkers = {};

    for (final marker in _allMarkers) {
      if (markerIds.contains(marker.markerId.value)) {
        // 指定されたマーカーを赤色でハイライト
        final highlightedMarker = Marker(
          markerId: marker.markerId,
          position: marker.position,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: marker.infoWindow,
          onTap: marker.onTap,
        );
        highlightedMarkers.add(highlightedMarker);
      } else {
        // 他のマーカーは通常表示
        highlightedMarkers.add(marker);
      }
    }

    setState(() {
      _markers = highlightedMarkers;
    });

    // 5秒後に通常表示に戻す（複数マーカーの場合は少し長め）
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() {
          _markers = _allMarkers;
        });
      }
    });
  }

  // ハイライトアニメーションを開始するメソッド
  void _startHighlightAnimation() {
    _animationTimer?.cancel();
    _animationTimer = Timer.periodic(const Duration(milliseconds: 500), (
      timer,
    ) {
      if (mounted && _isHighlighting) {
        setState(() {
          _animationScale = _animationScale == 1.0 ? 1.2 : 1.0;
        });
      } else {
        timer.cancel();
        setState(() {
          _animationScale = 1.0;
        });
      }
    });
  }

  // マーカータップ時にトイレの詳細情報を表示するメソッド
  Future<void> _showToiletDetails(
    String docId,
    Map<String, dynamic> data,
  ) async {
    // 施設IDがある場合は施設情報を取得してBottomSheetを表示
    final facilityId = data['facilityId'] as String?;
    if (facilityId != null) {
      try {
        final facilityDoc =
            await FirebaseFirestore.instance
                .collection('facilities')
                .doc(facilityId)
                .get();

        if (facilityDoc.exists) {
          final facilityData = facilityDoc.data()!;
          final facilityName = facilityData['name'] as String?;
          final entranceLatLng = facilityData['entranceLatLng'] as GeoPoint?;
          final floors =
              (facilityData['floors'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList();

          if (context.mounted) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder:
                  (context) => FacilityDetailSheet(
                    facilityId: facilityId,
                    facilityName: facilityName,
                    entranceLatLng: entranceLatLng,
                    floors: floors,
                  ),
            );
          }
          return;
        }
      } catch (e) {
        print('### 施設情報取得エラー: $e');
        // エラー時は既存のAlertDialogを表示
      }
    }

    // 施設情報がない場合は既存のAlertDialogを表示（後方互換）
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('トイレ詳細情報'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ID: $docId'),
                Text('様式: ${data['style'] ?? '不明'}'),
                Text('清潔度: ${data['cleanliness']?.toString() ?? '不明'}'),
                if (data['facilities'] != null) ...[
                  const SizedBox(height: 8),
                  const Text('設備:'),
                  ...(data['facilities'] as Map<String, dynamic>).entries.map(
                    (entry) =>
                        Text('  ${entry.key}: ${entry.value ? 'あり' : 'なし'}'),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('閉じる'),
              ),
            ],
          );
        },
      );
    }
  }

  // マップが作成されたときに呼ばれる
  void _onMapCreated(GoogleMapController controller) {
    mapController = controller;

    // 初期表示位置を設定
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (mounted) {
        if (widget.initialPosition != null) {
          // 検索結果から移動する場合
          mapController.moveCamera(
            CameraUpdate.newLatLngZoom(widget.initialPosition!, 16.0),
          );
          print(
            '### カメラを検索結果位置に移動しました: ${widget.initialPosition!.latitude}, ${widget.initialPosition!.longitude}',
          );
        } else {
          // 位置情報を取得して現在地に移動、取得できなければ大阪駅をデフォルト
          await _getCurrentLocation();
          if (_currentPosition != null) {
            // 現在地に移動
            mapController.moveCamera(
              CameraUpdate.newLatLngZoom(
                LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
                15.0,
              ),
            );
            print(
              '### カメラを現在地に移動しました: ${_currentPosition!.latitude}, ${_currentPosition!.longitude}',
            );
          } else {
            // 位置情報が取得できない場合は大阪駅をデフォルト
            mapController.moveCamera(
              CameraUpdate.newLatLngZoom(
                const LatLng(34.702485, 135.495951),
                15.0,
              ),
            );
            print('### カメラを大阪駅に移動しました: 34.702485, 135.495951');
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // 初期表示位置（大阪駅/梅田周辺）
    const LatLng osakaStation = LatLng(34.702485, 135.495951); // 大阪駅
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : Stack(
          children: [
            GoogleMap(
              onMapCreated: _onMapCreated,
              initialCameraPosition: const CameraPosition(
                target: osakaStation,
                zoom: 15.0,
              ),
              markers: _markers,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false, // ズームボタンを無効化
              zoomGesturesEnabled: false, // ピンチズームを無効化
              scrollGesturesEnabled: true, // スクロール（移動）は有効
              rotateGesturesEnabled: false, // 回転を無効化
              tiltGesturesEnabled: false, // 傾きを無効化
              // マーカーが空の場合でも大阪駅を表示
              onCameraMove: (position) {
                // カメラ移動を監視（デバッグ用）
                print(
                  'Camera moved to: ${position.target.latitude}, ${position.target.longitude}',
                );
              },
            ),
            // 周囲のトイレをハイライトするボタン
            Positioned(
              top: 50,
              right: 16,
              child: Column(
                children: [
                  FloatingActionButton(
                    onPressed: _highlightNearbyToilets,
                    backgroundColor: _isHighlighting ? Colors.red : Colors.blue,
                    child: Icon(
                      _isHighlighting
                          ? Icons.location_on
                          : Icons.location_searching,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _isHighlighting ? Colors.red : Colors.blue,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _isHighlighting ? 'ハイライト中' : '周辺検索',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 検索結果表示インジケーター
            if (widget.highlightMarkerIds != null)
              Positioned(
                top: 50,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.search, color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        '検索結果: ${widget.highlightMarkerIds!.length}件',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: widget.onClearSearchResults,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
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
  List<String>? _searchResultMarkerIds; // 検索結果のマーカーID

  // 検索条件を保持
  String _savedSelectedStyle = 'all';
  RangeValues _savedCleanlinessRange = const RangeValues(1.0, 10.0);
  Map<String, bool> _savedFacilities = {
    'washlet': false,
    'baby_bed': false,
    'heated_seat': false,
  };
  double _savedMaxDistance = 5.0;

  // IndexedStack で切り替える主要3画面のリスト
  List<Widget> get _screens => [
    MapWidget(
      highlightMarkerIds: _searchResultMarkerIds,
      onClearSearchResults: _clearSearchResults,
    ), // 地図表示ウィジェット（動的に更新）
    SearchScreen(
      onSearchResult: _handleSearchResult,
      initialSelectedStyle: _savedSelectedStyle,
      initialCleanlinessRange: _savedCleanlinessRange,
      initialFacilities: _savedFacilities,
      initialMaxDistance: _savedMaxDistance,
    ), // 検索画面
    SettingsScreen(), // 設定画面
  ];

  // 検索結果を処理するメソッド
  void _handleSearchResult(
    List<String> markerIds, {
    required String selectedStyle,
    required RangeValues cleanlinessRange,
    required Map<String, bool> facilities,
    required double maxDistance,
  }) {
    setState(() {
      _searchResultMarkerIds = markerIds;
      _selectedIndex = 0; // 地図画面に戻る

      // 検索条件を保存
      _savedSelectedStyle = selectedStyle;
      _savedCleanlinessRange = cleanlinessRange;
      _savedFacilities = Map.from(facilities);
      _savedMaxDistance = maxDistance;
    });
  }

  // 検索結果をクリアするメソッド
  void _clearSearchResults() {
    setState(() {
      _searchResultMarkerIds = null;
    });
  }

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
      body: IndexedStack(
        // 選択されたインデックスの画面のみを表示
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed, // 常にラベルを表示しない場合はfixed
        showSelectedLabels: false, // 選択中のラベルを非表示
        showUnselectedLabels: false, // 非選択中のラベルを非表示
        selectedItemColor: Colors.orange, // 選択中の色
        unselectedItemColor: Colors.grey, // 非選択中の色
        backgroundColor: Colors.white, // 背景色
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: '', // ラベルは空
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_location_alt_outlined), // 仮アイコン
            label: '',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: ''),
        ],
        // 現在選択されているタブに応じてハイライトするアイコンのインデックスを計算
        currentIndex: _selectedIndex == 0 ? 0 : (_selectedIndex == 1 ? 2 : 3),
        onTap: _onItemTapped, // タップ時の処理を呼び出す
      ),
    );
  }
}
