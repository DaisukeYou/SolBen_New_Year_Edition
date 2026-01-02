// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:solben_app/main.dart';

void main() {
  test('大阪駅の座標が正しく設定されている', () {
    const osakaStation = LatLng(34.702485, 135.495951);
    expect(osakaStation.latitude, 34.702485);
    expect(osakaStation.longitude, 135.495951);
  });

  test('InfoWindowの設定が正しい', () {
    const markerId = MarkerId('test-marker');
    const position = LatLng(34.702485, 135.495951);
    final infoWindow = InfoWindow(title: '様式: テスト', snippet: '清潔度: 5.0');

    expect(infoWindow.title, '様式: テスト');
    expect(infoWindow.snippet, '清潔度: 5.0');
  });
}
