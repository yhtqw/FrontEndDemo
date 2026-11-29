abstract interface class NativeScanner {
  Future<List<String>> scan(String path);
  Future<void> dispose();
}

abstract base class ManagedNativeScanner implements NativeScanner {
  bool _closing = false;
  Future<List<String>>? _pending;
  Future<void>? _disposal;

  @override
  Future<List<String>> scan(String path) {
    if (_closing) return Future.error(StateError('识别器已关闭'));
    if (_pending != null) return Future.error(StateError('识别器正在处理图片'));
    final task = Future.sync(() => scanNative(path)).whenComplete(() {
      _pending = null;
    });
    _pending = task;
    return task;
  }

  @override
  Future<void> dispose() => _disposal ??= _close();

  Future<void> _close() async {
    _closing = true;
    // 等原生任务结束，失败也继续清理。
    try {
      await _pending;
    } catch (_) {}
    await disposeNative();
  }

  Future<List<String>> scanNative(String path);
  Future<void> disposeNative();
}
