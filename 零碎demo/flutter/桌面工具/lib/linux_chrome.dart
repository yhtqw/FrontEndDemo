import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter/src/widgets/_window_linux.dart';
import 'package:material_ui/material_ui.dart';

bool enableLinuxChrome(WindowController controller) {
  if (!Platform.isLinux || controller is! WindowControllerLinux) return false;
  controller
    ..setDecorated(false)
    ..setAppPaintable(true)
    ..setBackgroundColor(Colors.transparent);
  return true;
}

class LinuxPreviewChrome extends StatelessWidget {
  const LinuxPreviewChrome({
    super.key,
    required this.controller,
    required this.child,
    required this.onClose,
  });

  final WindowController controller;
  final Widget child;
  final VoidCallback onClose;

  void _startDrag(PointerDownEvent event, [WindowDragEdge? edge]) {
    if (controller is! WindowControllerLinux ||
        controller.isDestroyed ||
        event.kind != PointerDeviceKind.mouse ||
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    final linux = controller as WindowControllerLinux;
    final point = _GtkDrag.instance.rootPosition(linux, event.position);
    if (point == null) return;
    // 此版本 Linux 引擎将 GDK 毫秒时间乘 1000 后传入 Flutter。
    final time = event.timeStamp.inMilliseconds & 0xffffffff;
    if (edge == null) {
      linux.beginMoveDrag(
        button: 1,
        rootX: point.$1,
        rootY: point.$2,
        timestamp: time,
      );
    } else {
      linux.beginResizeDrag(
        edge: edge,
        button: 1,
        rootX: point.$1,
        rootY: point.$2,
        timestamp: time,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (controller.isDestroyed) return const SizedBox.shrink();
        final maximized = controller.isMaximized;
        return Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.all(maximized ? 0 : 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(maximized ? 0 : 16),
                child: Material(
                  color: const Color(0xfff8fafc),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 44,
                        child: Row(
                          children: [
                            Expanded(
                              child: Listener(
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: _startDrag,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 16),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      controller.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Semantics(
                              label: '最小化',
                              child: IconButton(
                                onPressed: () => controller.setMinimized(true),
                                icon: const Icon(Icons.remove, size: 18),
                              ),
                            ),
                            Semantics(
                              label: maximized ? '恢复' : '最大化',
                              child: IconButton(
                                onPressed: () =>
                                    controller.setMaximized(!maximized),
                                icon: Icon(
                                  maximized
                                      ? Icons.filter_none
                                      : Icons.crop_square,
                                  size: 17,
                                ),
                              ),
                            ),
                            Semantics(
                              label: '关闭',
                              child: IconButton(
                                onPressed: onClose,
                                icon: const Icon(Icons.close, size: 18),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(child: child),
                    ],
                  ),
                ),
              ),
            ),
            if (!maximized)
              for (final edge in WindowDragEdge.values) _resizeHandle(edge),
          ],
        );
      },
    );
  }

  Widget _resizeHandle(WindowDragEdge edge) {
    final x = switch (edge) {
      WindowDragEdge.northWest ||
      WindowDragEdge.west ||
      WindowDragEdge.southWest => -1,
      WindowDragEdge.northEast ||
      WindowDragEdge.east ||
      WindowDragEdge.southEast => 1,
      _ => 0,
    };
    final y = switch (edge) {
      WindowDragEdge.northWest ||
      WindowDragEdge.north ||
      WindowDragEdge.northEast => -1,
      WindowDragEdge.southWest ||
      WindowDragEdge.south ||
      WindowDragEdge.southEast => 1,
      _ => 0,
    };
    final cursor = switch (edge) {
      WindowDragEdge.north ||
      WindowDragEdge.south => SystemMouseCursors.resizeUpDown,
      WindowDragEdge.east ||
      WindowDragEdge.west => SystemMouseCursors.resizeLeftRight,
      WindowDragEdge.northWest ||
      WindowDragEdge.southEast => SystemMouseCursors.resizeUpLeftDownRight,
      _ => SystemMouseCursors.resizeUpRightDownLeft,
    };
    return Positioned(
      left: x <= 0 ? (x == 0 ? 16 : 0) : null,
      right: x >= 0 ? (x == 0 ? 16 : 0) : null,
      top: y <= 0 ? (y == 0 ? 16 : 0) : null,
      bottom: y >= 0 ? (y == 0 ? 16 : 0) : null,
      width: x == 0 ? null : 16,
      height: y == 0 ? null : 16,
      child: MouseRegion(
        cursor: cursor,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => _startDrag(event, edge),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

typedef _GetWindowNative = ffi.Pointer<ffi.Void> Function(
  ffi.Pointer<ffi.Void>,
);
typedef _GetWindow = ffi.Pointer<ffi.Void> Function(ffi.Pointer<ffi.Void>);
typedef _TranslateNative = ffi.Int Function(
  ffi.Pointer<ffi.Void>,
  ffi.Pointer<ffi.Void>,
  ffi.Int,
  ffi.Int,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Int32>,
);
typedef _Translate = int Function(
  ffi.Pointer<ffi.Void>,
  ffi.Pointer<ffi.Void>,
  int,
  int,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Int32>,
);
typedef _RootNative = ffi.Void Function(
  ffi.Pointer<ffi.Void>,
  ffi.Int,
  ffi.Int,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Int32>,
);
typedef _Root = void Function(
  ffi.Pointer<ffi.Void>,
  int,
  int,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Int32>,
);

class _GtkDrag {
  // 只在 Linux 真正开始拖动时加载，其他平台不会打开 GTK。
  static final _GtkDrag instance = _GtkDrag();
  final _gtk = ffi.DynamicLibrary.open('libgtk-3.so.0');
  final _gdk = ffi.DynamicLibrary.open('libgdk-3.so.0');
  late final _getWindow = _gtk.lookupFunction<_GetWindowNative, _GetWindow>(
    'gtk_widget_get_window',
  );
  late final _translate = _gtk.lookupFunction<_TranslateNative, _Translate>(
    'gtk_widget_translate_coordinates',
  );
  late final _root = _gdk.lookupFunction<_RootNative, _Root>(
    'gdk_window_get_root_coords',
  );

  (int, int)? rootPosition(WindowControllerLinux controller, Offset position) {
    final values = calloc<ffi.Int32>(4);
    try {
      // FlutterView 坐标先转到 GTK 顶层窗口，再转到桌面根坐标。
      final translated = _translate(
        controller.flutterViewHandle,
        controller.windowHandle,
        position.dx.toInt(),
        position.dy.toInt(),
        values,
        values + 1,
      );
      if (translated == 0) return null;
      final window = _getWindow(controller.windowHandle);
      if (window == ffi.nullptr) return null;
      _root(window, values[0], values[1], values + 2, values + 3);
      return (values[2], values[3]);
    } finally {
      calloc.free(values);
    }
  }
}
