import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

/// 館内案内画面
/// フロアマップを表示し、トイレ位置をピン表示
class IndoorNavigationScreen extends StatefulWidget {
  final String facilityId;
  final String facilityName;
  final List<String> floors;

  const IndoorNavigationScreen({
    super.key,
    required this.facilityId,
    required this.facilityName,
    required this.floors,
  });

  @override
  State<IndoorNavigationScreen> createState() => _IndoorNavigationScreenState();
}

class _IndoorNavigationScreenState extends State<IndoorNavigationScreen> {
  String? _selectedFloor;
  String? _floorMapUrl;
  bool _isLoading = true;
  bool _isUploading = false;
  List<Map<String, dynamic>> _toilets = [];

  @override
  void initState() {
    super.initState();
    if (widget.floors.isNotEmpty) {
      _selectedFloor = widget.floors.first;
    }
    _loadFloorMap();
  }

  /// フロアマップを読み込み
  Future<void> _loadFloorMap() async {
    if (_selectedFloor == null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // フロアマップを取得
      final floorMapQuery =
          await FirebaseFirestore.instance
              .collection('floorMaps')
              .where('facilityId', isEqualTo: widget.facilityId)
              .where('levelLabel', isEqualTo: _selectedFloor)
              .limit(1)
              .get();

      String? imageUrl;
      if (floorMapQuery.docs.isNotEmpty) {
        imageUrl = floorMapQuery.docs.first.data()['imageUrl'] as String?;
      }

      // 該当フロアのトイレを取得
      final toiletsQuery =
          await FirebaseFirestore.instance
              .collection('toilets')
              .where('facilityId', isEqualTo: widget.facilityId)
              .where('floorLevel', isEqualTo: _selectedFloor)
              .get();

      final toilets =
          toiletsQuery.docs.map((doc) {
            final data = doc.data();
            return {
              'id': doc.id,
              'indoorX': data['indoorX'] as double? ?? 0.5,
              'indoorY': data['indoorY'] as double? ?? 0.5,
              'style': data['style'] as String? ?? '不明',
              'cleanliness': data['cleanliness'] as double? ?? 0.0,
            };
          }).toList();

      setState(() {
        _floorMapUrl = imageUrl;
        _toilets = toilets;
        _isLoading = false;
      });
    } catch (e) {
      print('### フロアマップ読み込みエラー: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// フロア選択変更
  void _onFloorChanged(String? floor) {
    if (floor != null) {
      setState(() {
        _selectedFloor = floor;
      });
      _loadFloorMap();
    }
  }

  /// フロアマップ追加
  Future<void> _addFloorMap() async {
    if (_selectedFloor == null) return;

    // 画像選択
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null) return;

    setState(() {
      _isUploading = true;
    });

    try {
      // Firebase Storageにアップロード
      final file = File(image.path);
      final fileName =
          '${widget.facilityId}_${_selectedFloor}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child('floorMaps/$fileName');

      await ref.putFile(file);
      final downloadUrl = await ref.getDownloadURL();

      // Firestoreに保存
      await FirebaseFirestore.instance.collection('floorMaps').add({
        'facilityId': widget.facilityId,
        'levelLabel': _selectedFloor,
        'imageUrl': downloadUrl,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('フロアマップを追加しました')));
        _loadFloorMap();
      }
    } catch (e) {
      print('### フロアマップアップロードエラー: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('アップロードに失敗しました: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.facilityName),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // フロア選択
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[100],
            child: Row(
              children: [
                const Text(
                  'フロア: ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Expanded(
                  child: DropdownButton<String>(
                    value: _selectedFloor,
                    isExpanded: true,
                    items:
                        widget.floors.map((floor) {
                          return DropdownMenuItem(
                            value: floor,
                            child: Text(floor),
                          );
                        }).toList(),
                    onChanged: _onFloorChanged,
                  ),
                ),
              ],
            ),
          ),

          // フロアマップ表示エリア
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _floorMapUrl == null
                    ? _buildNoFloorMapView()
                    : _buildFloorMapView(),
          ),
        ],
      ),
    );
  }

  /// フロアマップ未登録時のUI
  Widget _buildNoFloorMapView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map_outlined, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            const Text(
              'フロアマップが未登録です',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '${_selectedFloor ?? ""}のフロアマップを追加してください',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isUploading ? null : _addFloorMap,
              icon:
                  _isUploading
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.add_photo_alternate),
              label: Text(_isUploading ? 'アップロード中...' : 'フロアマップを追加'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// フロアマップ表示（InteractiveViewer + ピン）
  Widget _buildFloorMapView() {
    return Stack(
      children: [
        // フロアマップ画像（InteractiveViewerでズーム/パン可能）
        InteractiveViewer(
          minScale: 0.5,
          maxScale: 3.0,
          child: Image.network(
            _floorMapUrl!,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const Center(child: CircularProgressIndicator());
            },
            errorBuilder: (context, error, stackTrace) {
              return const Center(child: Text('画像の読み込みに失敗しました'));
            },
          ),
        ),

        // トイレ位置ピン
        ..._toilets.map((toilet) {
          return Positioned(
            left: toilet['indoorX'] * MediaQuery.of(context).size.width,
            top: toilet['indoorY'] * MediaQuery.of(context).size.height,
            child: GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        title: const Text('トイレ情報'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('様式: ${toilet['style']}'),
                            Text('清潔度: ${toilet['cleanliness']}'),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('閉じる'),
                          ),
                        ],
                      ),
                );
              },
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.location_on,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          );
        }).toList(),
      ],
    );
  }
}
