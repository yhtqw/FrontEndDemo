import 'dart:async';

import 'package:objective_c/objective_c.dart' as objc;

import 'generated/ios_bindings.g.dart' as ml;
import 'native_scanner.dart';

final class IosScanner extends ManagedNativeScanner {
  ml.MLKBarcodeScanner? _scanner;

  static ml.MLKBarcodeScanner _createScanner() {
    final allocated = ml.MLKBarcodeScannerOptions.alloc();
    final options = allocated.initWithFormats(
      ml.MLKBarcodeFormat.MLKBarcodeFormatQRCode,
    );
    allocated.ref.release();
    try {
      return ml.MLKBarcodeScanner.barcodeScannerWithOptions(options);
    } finally {
      options.ref.release();
    }
  }

  @override
  Future<List<String>> scanNative(String path) async {
    final scanner = _scanner ??= _createScanner();
    final nativePath = objc.NSString(path);
    final image = ml.UIImage.imageWithContentsOfFile(nativePath);
    nativePath.ref.release();
    if (image == null) throw StateError('图片无法读取');

    final allocated = ml.MLKVisionImage.alloc();
    final visionImage = allocated.initWithImage(image);
    allocated.ref.release();
    final completed = Completer<List<String>>();
    final callback = ml.ObjCBlock_ffiVoid_NSArray_NSError.listener((
      barcodes,
      error,
    ) {
      try {
        if (completed.isCompleted) return;
        if (error != null) {
          final description = error.localizedDescription;
          try {
            throw StateError(
              'ML Kit ${error.code}: ${description.toDartString()}',
            );
          } finally {
            description.ref.release();
          }
        }
        final values = <String>[];
        for (var i = 0; i < (barcodes?.count ?? 0); i++) {
          final object = barcodes!.objectAtIndex(i);
          try {
            final text = ml.MLKBarcode.as(object).rawValue;
            if (text != null) {
              try {
                values.add(text.toDartString());
              } finally {
                text.ref.release();
              }
            }
          } finally {
            object.ref.release();
          }
        }
        completed.complete(values);
      } catch (error, stack) {
        completed.completeError(error, stack);
      } finally {
        barcodes?.ref.release();
        error?.ref.release();
      }
    });

    try {
      scanner.processImage(visionImage, completion: callback);
      return await completed.future;
    } finally {
      // 回调结束后，再释放本次请求持有的引用。
      callback.ref.release();
      visionImage.ref.release();
      image.ref.release();
    }
  }

  @override
  Future<void> disposeNative() async {
    _scanner?.ref.release();
    _scanner = null;
  }
}
