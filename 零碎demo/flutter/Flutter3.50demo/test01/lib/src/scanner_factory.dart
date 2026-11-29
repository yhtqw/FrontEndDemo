import 'dart:io';

import 'android_scanner.dart';
import 'ios_scanner.dart';
import 'native_scanner.dart';

NativeScanner createScanner() {
  if (Platform.isAndroid) return AndroidScanner();
  if (Platform.isIOS) return IosScanner();
  throw UnsupportedError('请在 Android 或 iOS 上运行');
}
