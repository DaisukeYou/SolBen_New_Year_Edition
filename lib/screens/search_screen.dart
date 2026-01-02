import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../main.dart'; // MapWidgetをインポート

class SearchScreen extends StatefulWidget {
  final Function(
    List<String>, {
    required String selectedStyle,
    required RangeValues cleanlinessRange,
    required Map<String, bool> facilities,
    required double maxDistance,
  })?
  onSearchResult; // 検索結果と条件を親に渡すコールバック

  final String? initialSelectedStyle;
  final RangeValues? initialCleanlinessRange;
  final Map<String, bool>? initialFacilities;
  final double? initialMaxDistance;

  const SearchScreen({
    super.key,
    this.onSearchResult,
    this.initialSelectedStyle,
    this.initialCleanlinessRange,
    this.initialFacilities,
    this.initialMaxDistance,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  // 検索条件
  String _selectedStyle = 'all'; // 'all', 'western', 'japanese'
  RangeValues _cleanlinessRange = const RangeValues(1.0, 10.0);
  Map<String, bool> _facilities = {
    'washlet': false,
    'baby_bed': false,
    'heated_seat': false,
  };
  double _maxDistance = 5.0; // km

  // 検索状態
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    // 初期条件を設定（親から渡された値があれば使用、なければデフォルト値）
    _selectedStyle = widget.initialSelectedStyle ?? 'all';
    _cleanlinessRange =
        widget.initialCleanlinessRange ?? const RangeValues(1.0, 10.0);
    _facilities =
        widget.initialFacilities ??
        {'washlet': false, 'baby_bed': false, 'heated_seat': false};
    _maxDistance = widget.initialMaxDistance ?? 5.0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('トイレ検索'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // 検索条件セクション（スクロール可能）
          Expanded(
            child: SingleChildScrollView(child: _buildSearchConditions()),
          ),
          // 検索実行ボタン（常に表示）
          Container(
            padding: const EdgeInsets.all(16.0),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _performSearch,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child:
                    _isSearching
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('検索実行', style: TextStyle(fontSize: 16)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 検索条件を構築
  Widget _buildSearchConditions() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 様式選択
          const Text(
            '様式',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('全て'),
                  selected: _selectedStyle == 'all',
                  onSelected: (selected) {
                    setState(() {
                      _selectedStyle = 'all';
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('洋式'),
                  selected: _selectedStyle == 'western',
                  onSelected: (selected) {
                    setState(() {
                      _selectedStyle = 'western';
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('和式'),
                  selected: _selectedStyle == 'japanese',
                  onSelected: (selected) {
                    setState(() {
                      _selectedStyle = 'japanese';
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 清潔度範囲
          Text(
            '清潔度: ${_cleanlinessRange.start.round()} - ${_cleanlinessRange.end.round()}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          RangeSlider(
            values: _cleanlinessRange,
            min: 1.0,
            max: 10.0,
            divisions: 9,
            labels: RangeLabels(
              _cleanlinessRange.start.round().toString(),
              _cleanlinessRange.end.round().toString(),
            ),
            onChanged: (RangeValues values) {
              setState(() {
                _cleanlinessRange = values;
              });
            },
          ),
          const SizedBox(height: 16),

          // 設備選択
          const Text(
            '設備',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilterChip(
                  label: const Text('ウォシュレット'),
                  selected: _facilities['washlet']!,
                  onSelected: (selected) {
                    setState(() {
                      _facilities['washlet'] = selected;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilterChip(
                  label: const Text('ベビーベッド'),
                  selected: _facilities['baby_bed']!,
                  onSelected: (selected) {
                    setState(() {
                      _facilities['baby_bed'] = selected;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilterChip(
                  label: const Text('暖房便座'),
                  selected: _facilities['heated_seat']!,
                  onSelected: (selected) {
                    setState(() {
                      _facilities['heated_seat'] = selected;
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 距離範囲
          Text(
            '最大距離: ${_maxDistance.round()}km',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Slider(
            value: _maxDistance,
            min: 0.5,
            max: 10.0,
            divisions: 19,
            label: '${_maxDistance.round()}km',
            onChanged: (value) {
              setState(() {
                _maxDistance = value;
              });
            },
          ),
          const SizedBox(height: 20), // 下部に余白を追加
        ],
      ),
    );
  }

  // 検索を実行
  Future<void> _performSearch() async {
    setState(() {
      _isSearching = true;
    });

    try {
      // クエリを単純化してインデックスエラーを回避
      Query query = FirebaseFirestore.instance.collection('toilets');

      // 様式で絞り込み（単一のwhere句のみ使用）
      if (_selectedStyle != 'all') {
        query = query.where('style', isEqualTo: _selectedStyle);
      }

      final snapshot = await query.get();
      final List<String> matchingMarkerIds = [];

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;

        // 清潔度で絞り込み（クライアントサイドでフィルタリング）
        final cleanliness = data['cleanliness'] as double? ?? 0.0;
        if (cleanliness < _cleanlinessRange.start ||
            cleanliness > _cleanlinessRange.end) {
          continue;
        }

        // 設備で絞り込み
        bool matchesFacilities = true;
        if (_facilities.values.any((value) => value)) {
          final facilities = data['facilities'] as Map<String, dynamic>?;
          if (facilities != null) {
            for (String facility in _facilities.keys) {
              if (_facilities[facility]! && facilities[facility] != true) {
                matchesFacilities = false;
                break;
              }
            }
          } else {
            matchesFacilities = false;
          }
        }

        if (matchesFacilities) {
          matchingMarkerIds.add(doc.id);
        }
      }

      setState(() {
        _isSearching = false;
      });

      // 検索結果を処理
      if (matchingMarkerIds.isNotEmpty) {
        // コールバックがある場合は親に結果を渡す
        if (widget.onSearchResult != null) {
          widget.onSearchResult!(
            matchingMarkerIds,
            selectedStyle: _selectedStyle,
            cleanlinessRange: _cleanlinessRange,
            facilities: _facilities,
            maxDistance: _maxDistance,
          );
        } else {
          // コールバックがない場合は従来通り新しい画面で表示
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (context) => Scaffold(
                    appBar: AppBar(
                      title: const Text('検索結果'),
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                    body: MapWidget(highlightMarkerIds: matchingMarkerIds),
                  ),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('条件に合うトイレが見つかりませんでした'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isSearching = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('検索中にエラーが発生しました: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // 地図で表示
  void _showOnMap(Map<String, dynamic> toilet) {
    final location = toilet['location'] as GeoPoint;
    final latLng = LatLng(location.latitude, location.longitude);
    final markerId = toilet['id'] as String;

    // 地図画面に移動して該当位置を表示
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => Scaffold(
              appBar: AppBar(
                title: const Text('地図'),
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              body: MapWidget(
                initialPosition: latLng,
                highlightMarkerId: markerId,
              ),
            ),
      ),
    );
  }
}
