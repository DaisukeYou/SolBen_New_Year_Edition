import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:solben_app/screens/indoor_navigation_screen.dart';

/// 施設詳細BottomSheet
/// 施設情報を表示し、「施設まで案内」「館内案内」ボタンを提供
class FacilityDetailSheet extends StatelessWidget {
  final String facilityId;
  final String? facilityName;
  final GeoPoint? entranceLatLng;
  final List<String>? floors;

  const FacilityDetailSheet({
    super.key,
    required this.facilityId,
    this.facilityName,
    this.entranceLatLng,
    this.floors,
  });

  /// 施設まで案内（Google Maps URLsで外部起動）
  Future<void> _navigateToFacility(BuildContext context) async {
    if (entranceLatLng == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('施設の入口位置が設定されていません')));
      return;
    }

    // 現在地を取得
    Position? currentPosition;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        final requested = await Geolocator.requestPermission();
        if (requested != LocationPermission.whileInUse &&
            requested != LocationPermission.always) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('位置情報の権限が必要です')));
          }
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('位置情報の権限が永続的に拒否されています')));
        }
        return;
      }

      currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      print('### 現在地取得エラー: $e');
      // 現在地が取得できなくても、目的地のみで案内可能
    }

    // Google Maps URLs形式で案内URLを作成
    // api=1 を指定（必須）
    final destination =
        '${entranceLatLng!.latitude},${entranceLatLng!.longitude}';
    String url;

    if (currentPosition != null) {
      // 現在地から目的地へのルート案内
      final origin = '${currentPosition.latitude},${currentPosition.longitude}';
      url =
          'https://www.google.com/maps/dir/?api=1&origin=$origin&destination=$destination';
    } else {
      // 目的地のみ表示
      url = 'https://www.google.com/maps/search/?api=1&query=$destination';
    }

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Google Mapsを起動できませんでした')));
      }
    }
  }

  /// 館内案内画面へ遷移
  void _navigateToIndoor(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (context) => IndoorNavigationScreen(
              facilityId: facilityId,
              facilityName: facilityName ?? '施設',
              floors: floors ?? [],
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ドラッグハンドル
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // 施設名
          Text(
            facilityName ?? '施設',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),

          // 施設ID（デバッグ用）
          Text(
            'ID: $facilityId',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          const SizedBox(height: 24),

          // 案内ボタン
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _navigateToFacility(context),
              icon: const Icon(Icons.directions),
              label: const Text('施設まで案内'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _navigateToIndoor(context),
              icon: const Icon(Icons.map),
              label: const Text('館内案内'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
