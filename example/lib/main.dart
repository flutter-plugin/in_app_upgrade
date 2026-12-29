import 'package:flutter/material.dart';
import 'package:in_app_upgrade/in_app_upgrade.dart';

void main() => runApp(const MaterialApp(home: DebugPage()));

/// 调试页：填一个已上架的包名，查商店版本、试跳商店。
///
/// iOS 走真实查询。Android 的 Google Play 只回答当前这个包，示例包没有上架，固定查询失败。
class DebugPage extends StatefulWidget {
  const DebugPage({super.key});

  @override
  State<DebugPage> createState() => _DebugPageState();
}

class _DebugPageState extends State<DebugPage> {
  final _packageName = TextEditingController(text: 'com.apple.Pages');
  StoreRelease? _release;
  String _output = '';

  InAppUpgrade get _upgrade => InAppUpgrade(packageName: _packageName.text.trim());

  @override
  void dispose() {
    _packageName.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    StoreRelease? release;
    String output;
    try {
      // 示例不比较版本，查到就算新；正式接入时换成自己的规则。
      release = await _upgrade.checkUpdate(isNewerOnIos: (_) => true);
      output = 'id: ${release?.id}\n'
          'minimumOsVersion: ${release?.minimumOsVersion}\n'
          'storeUrl: ${release?.storeUrl}';
    } catch (error) {
      output = 'Check failed: $error';
    }
    if (!mounted) return;
    setState(() {
      _release = release;
      _output = output;
    });
  }

  Future<void> _open(StoreRelease release) async {
    final opened = await _upgrade.openStore(release);
    if (!mounted) return;
    setState(() => _output = 'openStore: $opened');
  }

  @override
  Widget build(BuildContext context) {
    final release = _release;
    return Scaffold(
      appBar: AppBar(title: const Text('in_app_upgrade')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _packageName,
            decoration: const InputDecoration(labelText: 'Bundle id / package name'),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _check, child: const Text('Check update')),
          OutlinedButton(
            onPressed: release == null ? null : () => _open(release),
            child: const Text('Open store'),
          ),
          const SizedBox(height: 16),
          SelectableText(_output),
        ],
      ),
    );
  }
}
