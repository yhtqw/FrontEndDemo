import 'dart:async';
import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:material_ui/material_ui.dart';

import 'linux_chrome.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runWidget(const TaskTool());
}

class TaskItem {
  TaskItem(this.id, this.title, String text) : body = ValueNotifier(text);
  final int id;
  final String title;
  final ValueNotifier<String> body;
}

class TaskTool extends StatefulWidget {
  const TaskTool({super.key});
  @override
  State<TaskTool> createState() => _TaskToolState();
}

class _TaskToolState extends State<TaskTool> {
  final _tasks = [
    TaskItem(1, '本周开发计划', '完成任务编辑器\n为桌面预览窗口接入独立导航'),
    TaskItem(2, '发布前检查', '检查窗口关闭与重开\n记录各个平台的透明效果'),
  ];
  final _previews = <int, _PreviewSession>{};
  late final WindowController _main;
  late final WindowEntry _mainEntry;
  WindowRegistry? _registry;
  bool _exiting = false;
  bool _disposing = false;

  @override
  void initState() {
    super.initState();
    _main = WindowController(
      size: const Size(760, 720),
      constraints: const BoxConstraints(minWidth: 480, minHeight: 480),
      title: '任务工具箱',
      delegate: _WindowDelegate(_closeMain, _mainDestroyed),
    );
    _mainEntry = WindowEntry(
      controller: _main,
      builder: (context) {
        _registry = WindowRegistry.of(context);
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: Colors.teal),
          home: Scaffold(
            appBar: AppBar(title: const Text('任务工具箱')),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                for (final task in _tasks)
                  _TaskEditor(task: task, onPreview: () => _openPreview(task)),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPreview(TaskItem task) {
    if (_exiting) return;
    final existing = _previews[task.id];
    if (existing != null &&
        !existing.closing &&
        !existing.controller.isDestroyed) {
      existing.controller.activate();
      return;
    }
    final session = _PreviewSession(task.id);
    session.controller = WindowController(
      size: const Size(520, 580),
      constraints: const BoxConstraints(minWidth: 380, minHeight: 360),
      title: task.title,
      delegate: _WindowDelegate(
        () => _closePreview(session),
        () => _previewDestroyed(session),
      ),
    );
    final customChrome = enableLinuxChrome(session.controller);
    session.entry = WindowEntry(
      controller: session.controller,
      builder: (_) => MaterialApp(
        key: ValueKey(task.id),
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.teal,
          scaffoldBackgroundColor: customChrome ? Colors.transparent : null,
        ),
        builder: (_, child) => customChrome
            ? LinuxPreviewChrome(
                controller: session.controller,
                onClose: () => _closePreview(session),
                child: child!,
              )
            : child!,
        home: _PreviewPage(task: task),
      ),
    );
    _previews[task.id] = session;
    session.registered = true;
    _registry!.register(session.entry);
  }

  void _detachPreview(_PreviewSession session) {
    if (session.registered) {
      session.registered = false;
      _registry?.unregister(session.entry);
    }
    if (identical(_previews[session.taskId], session)) {
      _previews.remove(session.taskId);
    }
  }

  void _closePreview(_PreviewSession session) {
    if (session.closing) return;
    session.closing = true;
    _detachPreview(session);
    session.controller.destroy();
  }

  void _previewDestroyed(_PreviewSession session) {
    session.closing = true;
    _detachPreview(session);
    if (session.disposalScheduled) return;
    session.disposalScheduled = true;
    // 等原生回调结束、窗口子树卸载后再释放通知对象。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      session.controller.dispose();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _closeMain() {
    if (_exiting) return;
    _exiting = true;
    for (final session in _previews.values.toList()) {
      _closePreview(session);
    }
    _registry?.unregister(_mainEntry);
    _main.destroy();
  }

  void _mainDestroyed() {
    _exiting = true;
    _registry?.unregister(_mainEntry);
    for (final session in _previews.values.toList()) {
      _closePreview(session);
    }
    if (!_disposing) {
      unawaited(ServicesBinding.instance.exitApplication(AppExitType.required));
    }
  }

  @override
  void dispose() {
    _disposing = true;
    for (final session in _previews.values.toList()) {
      _closePreview(session);
    }
    if (!_main.isDestroyed) _main.destroy();
    _main.dispose();
    for (final task in _tasks) {
      task.body.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      WindowManager(initialWindows: [_mainEntry]);
}

class _PreviewSession {
  _PreviewSession(this.taskId);
  final int taskId;
  late final WindowController controller;
  late final WindowEntry entry;
  bool registered = false;
  bool closing = false;
  bool disposalScheduled = false;
}

class _WindowDelegate with WindowControllerDelegate {
  _WindowDelegate(this.close, this.destroyed);
  final VoidCallback close;
  final VoidCallback destroyed;
  @override
  void onWindowCloseRequested(WindowController controller) => close();
  @override
  void onWindowDestroyed() => destroyed();
}

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({required this.task, required this.onPreview});
  final TaskItem task;
  final VoidCallback onPreview;
  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  late final _text = TextEditingController(text: widget.task.body.value);
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.task.title,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (value) => widget.task.body.value = value,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: widget.onPreview,
              child: const Text('预览'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PreviewPage extends StatefulWidget {
  const _PreviewPage({required this.task});
  final TaskItem task;
  @override
  State<_PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<_PreviewPage> {
  double _zoom = 1;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.task.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _TaskBody(task: widget.task, zoom: _zoom),
          ),
          Slider(
            value: _zoom,
            min: 1,
            max: 1.8,
            onChanged: (value) => setState(() => _zoom = value),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => _DetailPage(task: widget.task)),
            ),
            child: const Text('查看详情'),
          ),
        ],
      ),
    ),
  );
}

class _DetailPage extends StatelessWidget {
  const _DetailPage({required this.task});
  final TaskItem task;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(task.title),
      backgroundColor: Colors.transparent,
    ),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: _TaskBody(task: task),
    ),
  );
}

class _TaskBody extends StatelessWidget {
  const _TaskBody({required this.task, this.zoom = 1});
  final TaskItem task;
  final double zoom;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: ValueListenableBuilder<String>(
      valueListenable: task.body,
      builder: (_, text, _) => SelectableText(
        text,
        style: TextStyle(fontSize: 17 * zoom, height: 1.6),
      ),
    ),
  );
}
