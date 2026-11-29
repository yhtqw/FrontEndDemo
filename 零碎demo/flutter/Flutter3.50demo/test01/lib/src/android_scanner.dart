import 'dart:async';

import 'package:jni/jni.dart';

import 'generated/android_bindings.g.dart' as android;
import 'native_scanner.dart';

final class AndroidScanner extends ManagedNativeScanner {
  final android.BarcodeScanner _scanner = using((arena) {
    final builder = android.BarcodeScannerOptions$Builder()..releasedBy(arena);
    // Java 的可变参数对应一个空数组。
    final otherFormats = JIntArray(0)..releasedBy(arena);
    builder.setBarcodeFormats(android.Barcode.FORMAT_QR_CODE, otherFormats)
        .release();
    final options = builder.build()..releasedBy(arena);
    return android.BarcodeScanning.getClient(options);
  });

  @override
  Future<List<String>> scanNative(String path) async {
    final arena = Arena();
    android.Bitmap? bitmap;
    try {
      final nativePath = path.toJString()..releasedBy(arena);
      bitmap = android.BitmapFactory.decodeFile(nativePath);
      if (bitmap == null) throw StateError('无法读取图片');
      bitmap.releasedBy(arena);
      // 示例图片已摆正，旋转角度为 0。
      final image = android.InputImage.fromBitmap(bitmap, 0)..releasedBy(arena);
      final task = _scanner.process$1(image)..releasedBy(arena);
      final completion = _BarcodeCompletion();
      final listener =
          android.OnCompleteListener<JList<android.Barcode?>?>.implement(
            completion,
          )..releasedBy(arena);
      // 注册方法返回另一个 JNI 引用，立即归还。
      task.addOnCompleteListener(listener).release();
      return await completion.result.future;
    } finally {
      try {
        // 必须等识别完成后才能回收像素。
        bitmap?.recycle();
      } finally {
        arena.releaseAll();
      }
    }
  }

  @override
  Future<void> disposeNative() async {
    try {
      _scanner.close();
    } finally {
      _scanner.release();
    }
  }
}

final class _BarcodeCompletion
    with android.$OnCompleteListener<JList<android.Barcode?>?> {
  final result = Completer<List<String>>();

  @override
  bool get onComplete$async => true;

  @override
  void onComplete(android.Task<JObject?> task) {
    try {
      final values = using((arena) {
        task.releasedBy(arena);
        if (task.isCanceled) throw StateError('识别已取消');
        if (!task.isSuccessful) {
          final error = task.exception?..releasedBy(arena);
          throw StateError('ML Kit 识别失败：${error ?? '未知错误'}');
        }
        final rawResult = task.result;
        if (rawResult == null) return <String>[];
        final barcodes = rawResult.as(JList.type, releaseOriginal: true)
          ..releasedBy(arena);
        final values = <String>[];
        final count = barcodes.size();
        for (var i = 0; i < count; i++) {
          final raw = barcodes.get(i);
          if (raw == null) continue;
          final barcode = raw.as(android.Barcode.type, releaseOriginal: true);
          try {
            final value = barcode.rawValue?.toDartString(releaseOriginal: true);
            if (value != null) values.add(value);
          } finally {
            barcode.release();
          }
        }
        return List<String>.unmodifiable(values);
      });
      result.complete(values);
    } catch (error, stack) {
      result.completeError(error, stack);
    }
  }
}
