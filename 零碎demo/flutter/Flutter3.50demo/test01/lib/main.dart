import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'src/native_scanner.dart';
import 'src/scanner_factory.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BarcodeApp());
}

class BarcodeApp extends StatelessWidget {
  const BarcodeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal)),
    home: const ScanPage(),
  );
}

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  NativeScanner? _scanner;
  Directory? _directory;
  String? _path;
  bool _busy = false;
  String _result = '正在准备图片';

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    Directory? directory;
    NativeScanner? scanner;
    try {
      final data = await rootBundle.load('assets/barcode.png');
      final temporary = await getTemporaryDirectory();
      directory = await temporary.createTemp('direct_barcode_');
      final file = File('${directory.path}/barcode.png');
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      scanner = createScanner();
      if (!mounted) {
        await scanner.dispose();
        await directory.delete(recursive: true);
        return;
      }
      setState(() {
        _scanner = scanner;
        _directory = directory;
        _path = file.path;
        _result = '点击按钮开始识别';
      });
      if (const bool.fromEnvironment('AUTOSCAN')) await _scan();
    } catch (error) {
      await scanner?.dispose();
      if (directory != null && await directory.exists()) {
        await directory.delete(recursive: true);
      }
      if (mounted) setState(() => _result = '初始化失败：${error.toString().split('\n').first}');
    }
  }

  Future<void> _scan() async {
    final scanner = _scanner;
    final path = _path;
    if (scanner == null || path == null || _busy) return;
    setState(() {
      _busy = true;
      _result = '识别中';
    });
    try {
      final values = await scanner.scan(path);
      if (mounted) {
        setState(() => _result = values.isEmpty ? '没有找到条码' : values.join('\n'));
      }
    } catch (error) {
      if (mounted) setState(() => _result = '识别失败：${error.toString().split('\n').first}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _release() async {
    // 先等识别器结束，再删输入图片。
    try {
      await _scanner?.dispose();
      await _directory?.delete(recursive: true);
    } catch (error) {
      debugPrint('清理失败：$error');
    }
  }

  @override
  void dispose() {
    unawaited(_release());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('直连 ML Kit')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/barcode.png', width: 240, height: 240),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _scanner == null || _busy ? null : _scan,
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(_busy ? '识别中' : '识别图片'),
            ),
            const SizedBox(height: 24),
            SelectableText(_result, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}
