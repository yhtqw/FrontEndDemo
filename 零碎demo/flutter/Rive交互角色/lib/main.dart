import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart' as rive;

import 'submission.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var riveReady = false;
  try {
    riveReady = await rive.RiveNative.init();
  } catch (error) {
    debugPrint('Rive 初始化失败：$error');
  }
  runApp(SubmissionApp(riveReady: riveReady));
}

class SubmissionApp extends StatelessWidget {
  const SubmissionApp({super.key, required this.riveReady});

  final bool riveReady;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '任务提交',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff245c48)),
      ),
      home: _SubmissionPage(riveReady: riveReady),
    );
  }
}

enum _Scenario {
  retry('失败后重试'),
  instant('立即成功'),
  slow('慢请求');

  const _Scenario(this.label);
  final String label;
}

class _SubmissionPage extends StatefulWidget {
  const _SubmissionPage({required this.riveReady});

  final bool riveReady;

  @override
  State<_SubmissionPage> createState() => _SubmissionPageState();
}

class _SubmissionPageState extends State<_SubmissionPage> {
  final _submission = Submission();
  var _scenario = _Scenario.retry;
  var _failedOnce = false;

  Future<SubmitResult> _send() {
    switch (_scenario) {
      case _Scenario.retry:
        final result = _failedOnce
            ? SubmitResult.accepted
            : SubmitResult.rejected;
        _failedOnce = true;
        return Future.delayed(const Duration(milliseconds: 850), () => result);
      case _Scenario.instant:
        return Future.value(SubmitResult.accepted);
      case _Scenario.slow:
        return Future.delayed(
          const Duration(seconds: 4),
          () => SubmitResult.rejected,
        );
    }
  }

  @override
  void dispose() {
    _submission.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('任务提交')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: ListenableBuilder(
                listenable: _submission,
                builder: (context, _) {
                  final snapshot = _submission.snapshot;
                  final busy = snapshot.phase == Phase.submitting;
                  final reduceMotion =
                      MediaQuery.reduceMotionOf(context) ||
                      MediaQuery.disableAnimationsOf(context);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 208,
                        child: ExcludeSemantics(
                          child: widget.riveReady && !reduceMotion
                              ? _Mascot(snapshot: snapshot)
                              : _StaticMascot(phase: snapshot.phase),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Text(snapshot.label, key: const Key('status')),
                      ),
                      const SizedBox(height: 24),
                      DropdownButton<_Scenario>(
                        value: _scenario,
                        items: [
                          for (final scenario in _Scenario.values)
                            DropdownMenuItem(
                              value: scenario,
                              child: Text(scenario.label),
                            ),
                        ],
                        onChanged: busy
                            ? null
                            : (value) {
                                if (value == null) return;
                                setState(() {
                                  _scenario = value;
                                  _failedOnce = false;
                                });
                              },
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: busy
                              ? null
                              : () => _submission.submit(_send),
                          child: Text(
                            snapshot.phase == Phase.failure ? '重试' : '提交',
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: busy ? _submission.cancel : null,
                        child: const Text('取消'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Mascot extends StatefulWidget {
  const _Mascot({required this.snapshot});

  final SubmissionSnapshot snapshot;

  @override
  State<_Mascot> createState() => _MascotState();
}

class _MascotState extends State<_Mascot> {
  rive.File? _file;
  rive.RiveWidgetController? _controller;
  rive.ViewModelInstance? _model;
  rive.ViewModelInstanceEnum? _phase;
  rive.ViewModelInstanceTrigger? _replay;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    rive.RiveWidgetController? controller;
    try {
      final file = await rive.File.asset(
        'assets/mascot.riv',
        riveFactory: rive.Factory.rive,
      );
      if (file == null) return;
      if (!mounted) {
        // 页面已离开，仍要释放刚完成解码的文件。
        file.dispose();
        return;
      }
      _file = file;
      controller = rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName('Mascot'),
        stateMachineSelector: rive.StateMachineSelector.byName('MascotMachine'),
      );
      final model = _model = controller.dataBind(rive.DataBind.auto());
      final phase = _phase = model.enumerator('phase');
      _replay = model.trigger('replay');
      if (phase == null || _replay == null) {
        throw StateError('缺少角色绑定属性');
      }
      // 加载期间可能已经收到请求结果。
      phase.value = widget.snapshot.phase.name;
      setState(() => _controller = controller);
    } catch (error) {
      debugPrint('Rive 角色加载失败：$error');
      controller?.dispose();
      _release();
    }
  }

  @override
  void didUpdateWidget(covariant _Mascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.snapshot;
    final next = widget.snapshot;
    if (previous.phase != next.phase) {
      _phase?.value = next.phase.name;
    } else if (next.feedbackId != null &&
        previous.feedbackId != next.feedbackId) {
      // 同一个结果姿态收到一条新反馈时重新播放。
      _replay?.trigger();
    }
  }

  void _release() {
    _phase = null;
    _replay = null;
    _controller?.dispose();
    _model?.dispose();
    _file?.dispose();
    _controller = null;
    _model = null;
    _file = null;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return controller == null
        ? _StaticMascot(phase: widget.snapshot.phase)
        : rive.RiveWidget(controller: controller);
  }
}

class _StaticMascot extends StatelessWidget {
  const _StaticMascot({required this.phase});

  final Phase phase;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = switch (phase) {
      Phase.idle => Icons.sentiment_satisfied_outlined,
      Phase.submitting => Icons.hourglass_top_rounded,
      Phase.success => Icons.check_circle_outline_rounded,
      Phase.failure => Icons.error_outline_rounded,
    };
    return Center(
      child: Icon(
        icon,
        size: 92,
        color: phase == Phase.failure ? scheme.error : scheme.primary,
      ),
    );
  }
}
