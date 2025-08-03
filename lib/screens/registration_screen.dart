import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // cloud_firestoreパッケージをインポート

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  bool isWesternStyle = true; // 初期値は洋式（ON）
  double cleanlinessRating = 5.0; // 初期値は5.0
  Map<String, bool> facilities = {
    'washlet': false,
    'baby_bed': false,
    'heated_seat': false,
  }; // 設備の選択状態を管理

  Position? _currentPosition; // 現在の位置情報を保持

  @override
  void initState() {
    super.initState();
    // 画面が表示されたときに現在地を取得する場合、ここで呼び出す
    // _getCurrentLocation();
  }

  Future<void> _registerToilet() async {
    print('### 登録処理開始');

    // 位置情報が取得されているか確認
    if (_currentPosition == null) {
      print('### エラー: 位置情報が取得されていません');
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('位置情報が取得されていません。')));
      }
      return;
    }

    print(
      '### 位置情報確認OK: ${_currentPosition!.latitude}, ${_currentPosition!.longitude}',
    );

    // Firestoreのインスタンスを取得
    final firestore = FirebaseFirestore.instance;
    // toiletsコレクションへの参照を取得
    final collectionRef = firestore.collection('toilets');

    // 保存するデータを作成
    final data = <String, dynamic>{
      'location': GeoPoint(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
      ), // GeoPointで緯度経度を保存
      'style': isWesternStyle ? 'western' : 'japanese', // 様式を保存
      'cleanliness': cleanlinessRating, // 清潔度を保存
      'facilities': facilities, // 設備を保存
      'createdAt': FieldValue.serverTimestamp(), // サーバーのタイムスタンプを保存
    };

    print('### 保存データ作成完了: $data');

    // データの追加を試みる
    try {
      print('### Firestoreへの保存開始');
      await collectionRef.add(data); // データをFirestoreに追加
      print('### Firestoreへの保存完了');

      // 成功時の処理
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('登録しました！')));
      }
      print('### 登録成功: SnackBar表示');

      // 成功後、前の画面に戻る（任意）
      if (context.mounted) {
        Navigator.pop(context);
      }
      print('### 登録処理完了: 前の画面に戻る');
    } catch (e) {
      print('### 登録エラー: $e');
      // エラー時の処理
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('登録に失敗しました: $e')));
      }
    }
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // 位置情報サービスが有効かどうかを確認
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // 位置情報サービスが無効な場合
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('位置情報サービスを有効にしてください。')));
      }
      return;
    }

    // 位置情報の許可状態を確認
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      // 位置情報の許可が拒否されている場合、許可をリクエスト
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        // 許可が拒否された場合
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('位置情報の許可が拒否されました。')));
        }
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // 許可が永久に拒否されている場合
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('位置情報の許可が永久に拒否されています。設定から許可してください。')),
        );
      }
      return;
    }

    // 現在の位置情報を取得
    try {
      Position position = await Geolocator.getCurrentPosition();
      // 取得した位置情報を状態変数に格納
      setState(() {
        _currentPosition = position;
      });
      // 成功時にSnackBarを表示
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('現在地を取得しました！')));
      }
      // または、デバッグコンソールに出力
      print('現在の緯度: ${position.latitude}');
      print('現在の経度: ${position.longitude}');
    } catch (e) {
      // 位置情報の取得に失敗した場合
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('位置情報の取得に失敗しました: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('トイレを登録')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 様式を選択するRow
              Row(
                children: [
                  const Text('様式:'),
                  const SizedBox(width: 16),
                  Switch(
                    value: isWesternStyle,
                    activeColor: Colors.blue, // ONの時のスイッチの色
                    activeTrackColor: Colors.lightBlueAccent, // ONの時のトラックの色
                    inactiveThumbColor: Colors.grey, // OFFの時のスイッチの色
                    inactiveTrackColor: Colors.grey[300], // OFFの時のトラックの色
                    onChanged: (bool value) {
                      setState(() {
                        isWesternStyle = value;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Text(isWesternStyle ? '洋式' : '和式'), // 現在の様式を表示
                ],
              ),
              const SizedBox(height: 24),
              // 清潔度を入力するRow
              Row(
                children: [
                  const Text('清潔度:'),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Slider(
                      value: cleanlinessRating,
                      min: 0.0,
                      max: 10.0,
                      divisions: 10,
                      label: cleanlinessRating.toStringAsFixed(
                        1,
                      ), // 現在の値をラベルに表示
                      onChanged: (double value) {
                        setState(() {
                          cleanlinessRating = value;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(cleanlinessRating.toStringAsFixed(1)), // 現在の値を表示
                ],
              ),
              const SizedBox(height: 24),
              // 設備の選択
              const Divider(height: 32.0),
              const Text('設備:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8.0,
                runSpacing: 4.0,
                children: [
                  ChoiceChip(
                    label: const Text('ウォシュレット'),
                    avatar: Icon(
                      Icons.wash,
                      color:
                          facilities['washlet']!
                              ? Colors.white
                              : Colors.black54,
                    ),
                    selected: facilities['washlet']!,
                    selectedColor: Colors.blueAccent,
                    onSelected: (bool selected) {
                      setState(() {
                        facilities['washlet'] = selected;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('ベビーベッド'),
                    avatar: Icon(
                      Icons.baby_changing_station,
                      color:
                          facilities['baby_bed']!
                              ? Colors.white
                              : Colors.black54,
                    ),
                    selected: facilities['baby_bed']!,
                    selectedColor: Colors.blueAccent,
                    onSelected: (bool selected) {
                      setState(() {
                        facilities['baby_bed'] = selected;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('暖房便座'),
                    avatar: Icon(
                      Icons.whatshot,
                      color:
                          facilities['heated_seat']!
                              ? Colors.white
                              : Colors.black54,
                    ),
                    selected: facilities['heated_seat']!,
                    selectedColor: Colors.blueAccent,
                    onSelected: (bool selected) {
                      setState(() {
                        facilities['heated_seat'] = selected;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // 現在地を取得ボタン（例）
              ElevatedButton(
                onPressed: _getCurrentLocation,
                child: const Text('現在地を取得'),
              ),
              const SizedBox(height: 32.0),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _registerToilet,
                  child: const Text('登録する'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
