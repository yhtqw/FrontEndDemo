import 'dart:async';

import 'package:direct_barcode/src/native_scanner.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeScanner extends ManagedNativeScanner {
  final completion = Completer<List<String>>();
  int closeCount = 0;

  @override
  Future<List<String>> scanNative(String path) => completion.future;

  @override
  Future<void> disposeNative() async => closeCount++;
}

void main() {
  test('销毁等待任务结束，且只清理一次', () async {
    final scanner = FakeScanner();
    final pending = scanner.scan('sample.png');
    final closing = scanner.dispose();
    expect(scanner.closeCount, 0);
    await expectLater(scanner.scan('second.png'), throwsStateError);
    scanner.completion.complete(['hello']);
    expect(await pending, ['hello']);
    await closing;
    await scanner.dispose();
    expect(scanner.closeCount, 1);
  });

  test('拒绝重入，识别失败后仍然清理', () async {
    final scanner = FakeScanner();
    final pending = scanner.scan('sample.png');
    final failure = expectLater(pending, throwsStateError);
    await expectLater(scanner.scan('second.png'), throwsStateError);
    final closing = scanner.dispose();
    scanner.completion.completeError(StateError('native failure'));
    await failure;
    await closing;
    expect(scanner.closeCount, 1);
  });
}
