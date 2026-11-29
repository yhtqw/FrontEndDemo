import 'dart:io';

import 'package:ffigen/ffigen.dart';

Future<void> main() async {
  if (!Platform.isMacOS) throw StateError('iOS 绑定需要在 macOS 生成');
  final root = Platform.script.resolve('../');
  final pods = Directory.fromUri(root.resolve('ios/Pods/'));
  if (!pods.existsSync()) throw StateError('请先在 ios 目录执行 pod install');

  final sdk = await Process.run('xcrun', [
    '--sdk',
    'iphoneos',
    '--show-sdk-path',
  ]);
  if (sdk.exitCode != 0) throw StateError('${sdk.stderr}');
  final frameworkPaths = <String>{};
  await for (final entry in pods.list(recursive: true, followLinks: false)) {
    if (entry is Directory && entry.path.endsWith('.framework')) {
      frameworkPaths.add(entry.parent.path);
    }
  }

  const methods = <String, Set<String>>{
    'UIImage': {'imageWithContentsOfFile:'},
    'MLKVisionImage': {'alloc', 'initWithImage:'},
    'MLKBarcodeScannerOptions': {'alloc', 'initWithFormats:'},
    'MLKBarcodeScanner': {
      'barcodeScannerWithOptions:',
      'processImage:completion:',
    },
    'MLKBarcode': {'rawValue'},
  };

  await FfiGenerator(
    objectiveC: const ObjectiveC(),
    input: Input(
      entryPoints: [root.resolve('tool/mlkit.h')],
      include: (header) =>
          header.path.startsWith(pods.path) ||
          header.path.endsWith('/UIImage.h') ||
          header == root.resolve('tool/mlkit.h'),
      compilerOptions: [
        '-x',
        'objective-c',
        '-fblocks',
        '-fobjc-arc',
        '-isysroot',
        (sdk.stdout as String).trim(),
        '-target',
        'arm64-apple-ios15.5',
        for (final path in frameworkPaths.toList()..sort()) '-F$path',
      ],
    ),
    output: Output(
      dart: DartOutput(
        path: root.resolve('lib/src/generated/ios_bindings.g.dart'),
      ),
      objectiveCFile: root.resolve('ios/Runner/mlkit_bindings.g.m'),
    ),
    visitors: [
      Visitor(
        objCInterface: (node) {
          node.isIncluded = methods.containsKey(node.originalName);
          node.includeCategories = false;
        },
        objCCategory: (node) => node.isIncluded = false,
        objCProtocol: (node) =>
            node.isIncluded = node.originalName == 'MLKCompatibleImage',
        objCMethod: (node) {
          node.isIncluded =
              methods[node.parent.originalName]?.contains(node.selector) ??
              false;
        },
        enumClass: (node) {
          node.isIncluded = node.originalName == 'MLKBarcodeFormat';
          // 头文件明确使用 NSInteger；iOS arm64 对应生成的 ffi.Long。
          if (node.isIncluded) {
            node.style = EnumStyle.intConstants;
            node.silenceWarning = true;
          }
          // 这些枚举只在复用的 Foundation 绑定中，不进入本例输出 API。
          if (const {
            'NSComparisonResult',
            'NSItemProviderRepresentationVisibility',
            'NSURLBookmarkCreationOptions',
            'NSURLBookmarkResolutionOptions',
          }.contains(node.originalName)) {
            node.silenceWarning = true;
          }
        },
      ),
    ],
  ).generate();
}
