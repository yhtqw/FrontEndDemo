import 'dart:io';

import 'package:jnigen/jnigen.dart';

Future<void> main() async {
  final root = Platform.script.resolve('../');
  await JniGenerator(
    input: Input(
      classes: [
        'android.graphics.BitmapFactory',
        'android.graphics.Bitmap',
        'com.google.mlkit.vision.barcode.BarcodeScanning',
        'com.google.mlkit.vision.barcode.BarcodeScanner',
        'com.google.mlkit.vision.barcode.BarcodeScannerOptions',
        'com.google.mlkit.vision.barcode.common.Barcode',
        'com.google.mlkit.vision.common.InputImage',
        'com.google.android.gms.tasks.Task',
        'com.google.android.gms.tasks.OnCompleteListener',
      ],
      androidSdk: AndroidSdk(addGradleDeps: true, androidExample: root),
    ),
    output: Output(
      dart: DartOutput(
        path: root.resolve('lib/src/generated/android_bindings.g.dart'),
        structure: OutputStructure.singleFile,
      ),
    ),
  ).generate();
}
