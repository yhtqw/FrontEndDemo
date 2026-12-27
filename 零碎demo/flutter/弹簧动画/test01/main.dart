import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(
  const MaterialApp(debugShowCheckedModeBanner: false, home: SpringLab()),
);

class SpringLab extends StatefulWidget {
  const SpringLab({super.key});

  @override
  State<SpringLab> createState() => _SpringLabState();
}

class _SpringLabState extends State<SpringLab> with TickerProviderStateMixin {
  late final curve = AnimationController(vsync: this);
  late final reset = AnimationController.unbounded(vsync: this);
  late final carry = AnimationController.unbounded(vsync: this);
  late final scale = AnimationController.unbounded(vsync: this, value: 1);
  final press = WidgetStatesController();
  bool expanded = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    press.addListener(onPress);
  }

  void move(
    AnimationController c,
    double target,
    SpringDescription spring, {
    bool keepVelocity = true,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) {
      c.value = target;
      return;
    }
    // 在替换旧动画之前取出这一帧的位置和速度。
    final v = keepVelocity ? c.velocity : 0.0;
    c.animateWith(
      SpringSimulation(spring, c.value, target, v, snapToEnd: true),
    );
  }

  void onPress() {
    final down = press.value.contains(WidgetState.pressed);
    move(scale, down ? 0.94 : 1.0, Springs.expressiveFastSpatial);
  }

  void showCards(bool open) {
    timer?.cancel();
    setState(() => expanded = open);
    final target = open ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      curve.value = target;
    } else {
      curve.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
    const spring = Springs.expressiveDefaultSpatial;
    move(reset, target, spring, keepVelocity: false);
    move(carry, target, spring);
  }

  void replay() {
    // 只在重放实验时统一起点，手动切换不重置。
    curve.value = reset.value = carry.value = 0;
    showCards(true);
    timer = Timer(const Duration(milliseconds: 80), () => showCards(false));
  }

  @override
  void dispose() {
    timer?.cancel();
    press.dispose();
    for (final c in [curve, reset, carry, scale]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget card(
    String name,
    Animation<double> progress,
    Color color,
    IconData icon,
  ) {
    return Expanded(
      child: Column(
        children: [
          Text(name),
          const SizedBox(height: 12),
          AnimatedBuilder(
            animation: progress,
            child: Icon(icon, color: Colors.white, size: 32),
            builder: (context, child) => Container(
              key: ValueKey(name),
              height: 100 + 200 * progress.value,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(22),
              ),
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.only(bottom: 28),
              child: child,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff5f6fa),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
          children: [
            const Text(
              '卡片折返',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: ScaleTransition(
                    scale: scale,
                    child: FilledButton(
                      statesController: press,
                      onPressed: () => showCards(!expanded),
                      child: Text(expanded ? '收起' : '展开'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: replay,
                    child: const Text('中途折返'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                card('缓动曲线', curve, const Color(0xff566381), Icons.waves),
                const SizedBox(width: 10),
                card('速度清零', reset, const Color(0xffbc5029), Icons.pause),
                const SizedBox(width: 10),
                card('保留速度', carry, const Color(0xff00766c), Icons.air),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
