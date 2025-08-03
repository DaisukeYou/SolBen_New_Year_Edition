import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // 設定値
  String _defaultStyle = 'western';
  bool _notificationsEnabled = true;
  bool _highAccuracyLocation = true;
  bool _darkModeEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  // 設定を読み込み
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _defaultStyle = prefs.getString('defaultStyle') ?? 'western';
      _notificationsEnabled = prefs.getBool('notificationsEnabled') ?? true;
      _highAccuracyLocation = prefs.getBool('highAccuracyLocation') ?? true;
      _darkModeEnabled = prefs.getBool('darkModeEnabled') ?? false;
    });
  }

  // 設定を保存
  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('defaultStyle', _defaultStyle);
    await prefs.setBool('notificationsEnabled', _notificationsEnabled);
    await prefs.setBool('highAccuracyLocation', _highAccuracyLocation);
    await prefs.setBool('darkModeEnabled', _darkModeEnabled);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('設定'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        children: [
          // ユーザー設定セクション
          _buildSectionHeader('ユーザー設定'),
          _buildDefaultStyleSetting(),
          _buildNotificationSetting(),
          _buildLocationAccuracySetting(),
          _buildDarkModeSetting(),

          const Divider(height: 32),

          // アプリ情報セクション
          _buildSectionHeader('アプリ情報'),
          _buildAppVersionInfo(),
          _buildTermsOfService(),
          _buildPrivacyPolicy(),

          const Divider(height: 32),

          // その他の設定セクション
          _buildSectionHeader('その他'),
          _buildClearDataOption(),
          _buildAboutApp(),
        ],
      ),
    );
  }

  // セクションヘッダーを構築
  Widget _buildSectionHeader(String title) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.blue,
        ),
      ),
    );
  }

  // デフォルト様式設定
  Widget _buildDefaultStyleSetting() {
    return ListTile(
      leading: const Icon(Icons.home, color: Colors.blue),
      title: const Text('デフォルトの様式'),
      subtitle: Text(_defaultStyle == 'western' ? '洋式' : '和式'),
      trailing: DropdownButton<String>(
        value: _defaultStyle,
        items: const [
          DropdownMenuItem(value: 'western', child: Text('洋式')),
          DropdownMenuItem(value: 'japanese', child: Text('和式')),
        ],
        onChanged: (value) {
          if (value != null) {
            setState(() {
              _defaultStyle = value;
            });
            _saveSettings();
          }
        },
      ),
    );
  }

  // 通知設定
  Widget _buildNotificationSetting() {
    return SwitchListTile(
      secondary: const Icon(Icons.notifications, color: Colors.blue),
      title: const Text('通知'),
      subtitle: const Text('新しいトイレ情報の通知'),
      value: _notificationsEnabled,
      onChanged: (value) {
        setState(() {
          _notificationsEnabled = value;
        });
        _saveSettings();
      },
    );
  }

  // 位置情報精度設定
  Widget _buildLocationAccuracySetting() {
    return SwitchListTile(
      secondary: const Icon(Icons.location_on, color: Colors.blue),
      title: const Text('高精度位置情報'),
      subtitle: const Text('より正確な位置情報を取得'),
      value: _highAccuracyLocation,
      onChanged: (value) {
        setState(() {
          _highAccuracyLocation = value;
        });
        _saveSettings();
      },
    );
  }

  // ダークモード設定
  Widget _buildDarkModeSetting() {
    return SwitchListTile(
      secondary: const Icon(Icons.dark_mode, color: Colors.blue),
      title: const Text('ダークモード'),
      subtitle: const Text('ダークテーマを有効にする'),
      value: _darkModeEnabled,
      onChanged: (value) {
        setState(() {
          _darkModeEnabled = value;
        });
        _saveSettings();
        // TODO: ダークモードの適用
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ダークモード設定は次回アップデートで実装予定です'),
            duration: Duration(seconds: 2),
          ),
        );
      },
    );
  }

  // アプリバージョン情報
  Widget _buildAppVersionInfo() {
    return ListTile(
      leading: const Icon(Icons.info, color: Colors.blue),
      title: const Text('バージョン'),
      subtitle: const Text('1.0.0'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        _showAppVersionDialog();
      },
    );
  }

  // 利用規約
  Widget _buildTermsOfService() {
    return ListTile(
      leading: const Icon(Icons.description, color: Colors.blue),
      title: const Text('利用規約'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        _showTermsOfService();
      },
    );
  }

  // プライバシーポリシー
  Widget _buildPrivacyPolicy() {
    return ListTile(
      leading: const Icon(Icons.privacy_tip, color: Colors.blue),
      title: const Text('プライバシーポリシー'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        _showPrivacyPolicy();
      },
    );
  }

  // データクリアオプション
  Widget _buildClearDataOption() {
    return ListTile(
      leading: const Icon(Icons.delete_forever, color: Colors.red),
      title: const Text('データをクリア'),
      subtitle: const Text('保存された設定とデータを削除'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        _showClearDataDialog();
      },
    );
  }

  // アプリについて
  Widget _buildAboutApp() {
    return ListTile(
      leading: const Icon(Icons.apps, color: Colors.blue),
      title: const Text('アプリについて'),
      subtitle: const Text('SolBen - トイレ検索アプリ'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        _showAboutAppDialog();
      },
    );
  }

  // アプリバージョンダイアログ
  void _showAppVersionDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('アプリ情報'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('アプリ名: SolBen'),
              Text('バージョン: 1.0.0'),
              Text('開発者: SolBen Team'),
              SizedBox(height: 8),
              Text('トイレ検索・登録アプリです。'),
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

  // 利用規約ダイアログ
  void _showTermsOfService() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('利用規約'),
          content: const SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SolBen利用規約',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                SizedBox(height: 8),
                Text('1. 本アプリはトイレの検索・登録を目的としています。'),
                Text('2. 登録される情報は正確であることを心がけてください。'),
                Text('3. 不適切な情報の登録は禁止されています。'),
                Text('4. 本アプリの利用により生じた損害について、開発者は責任を負いません。'),
                SizedBox(height: 8),
                Text('最終更新日: 2024年12月'),
              ],
            ),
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

  // プライバシーポリシーダイアログ
  void _showPrivacyPolicy() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('プライバシーポリシー'),
          content: const SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'プライバシーポリシー',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                SizedBox(height: 8),
                Text('1. 位置情報はトイレの登録・検索にのみ使用されます。'),
                Text('2. 個人を特定できる情報は収集しません。'),
                Text('3. 登録されたトイレ情報は他のユーザーと共有されます。'),
                Text('4. データはFirebaseで安全に管理されています。'),
                SizedBox(height: 8),
                Text('最終更新日: 2024年12月'),
              ],
            ),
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

  // データクリアダイアログ
  void _showClearDataDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('データをクリア'),
          content: const Text('保存された設定とデータを削除しますか？\nこの操作は取り消せません。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _clearAllData();
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('削除'),
            ),
          ],
        );
      },
    );
  }

  // アプリについてダイアログ
  void _showAboutAppDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('SolBenについて'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SolBen',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              SizedBox(height: 8),
              Text('トイレ検索・登録アプリ'),
              SizedBox(height: 8),
              Text('機能:'),
              Text('• トイレの登録'),
              Text('• 周辺トイレの検索'),
              Text('• 詳細な検索・絞り込み'),
              Text('• 地図での表示'),
              SizedBox(height: 8),
              Text('開発者: SolBen Team'),
              Text('© 2024 SolBen'),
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

  // 全データをクリア
  Future<void> _clearAllData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      // 設定をデフォルト値にリセット
      setState(() {
        _defaultStyle = 'western';
        _notificationsEnabled = true;
        _highAccuracyLocation = true;
        _darkModeEnabled = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('データをクリアしました'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('データのクリアに失敗しました: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
