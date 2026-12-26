import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const TripApp());

const paper = Color(0xfffaf8f3);
const titles = ['等一场海上日落', '去山里吹吹风', '月光下的渡口'];
const paragraphs = [
  '出门前把地图放大了好几次，最后还是决定沿着水边走。路只有一条，走错了也能看见风景。',
  '拐过老街，路边有家小店，门口只摆了两张木凳。买一杯冰柠茶坐下来，刚好能看见对岸。',
  '再往前是一截石阶。走到最下面，远处的小船就像从山脚下钻出来一样。拍照的话，记得把旁边那棵树也留一点在画面里。',
  '风停了几分钟，水面上慢慢铺开一条细细的光。等船经过，光又碎成了好多片。',
  '回去走了另一条小路，穿过一片老房子，尽头就是车站。天已经暗了，街边的面馆刚刚开灯。',
];

class TripApp extends StatelessWidget {
  const TripApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(scaffoldBackgroundColor: paper),
    home: Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              '周末出逃',
              style: TextStyle(fontSize: 33, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            const Text('沿着水边，慢慢走。', style: TextStyle(color: Color(0xff756d60))),
            for (var i = 0; i < titles.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: TripCard(i),
              ),
          ],
        ),
      ),
    ),
  );
}

class TripCard extends StatefulWidget {
  const TripCard(this.index, {super.key});
  final int index;
  @override
  State<TripCard> createState() => _TripCardState();
}

class _TripCardState extends State<TripCard> {
  bool hidden = false;

  Rect? bounds(RenderBox overlay) {
    if (!mounted || !overlay.attached) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    // 起点和终点都用同一个 Overlay 的坐标。
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(overlay),
      Offset.zero & box.size,
    );
    return rect.isFinite && rect.overlaps(Offset.zero & overlay.size)
        ? rect
        : null;
  }

  Future<void> open() async {
    if (hidden) return;
    final nav = Navigator.of(context);
    final overlay = nav.overlay!.context.findRenderObject()! as RenderBox;
    final start = bounds(overlay);
    if (start == null) return;
    final route = TripRoute(
      widget.index,
      start,
      () => bounds(overlay),
      MediaQuery.disableAnimationsOf(context),
    );
    setState(() => hidden = true);
    nav.push(route);
    void restore() {
      if (mounted && hidden) setState(() => hidden = false);
    }

    // 退场的最后一帧就补回原卡片，避免空一帧。
    route.animation!.addStatusListener((status) {
      if (status == AnimationStatus.dismissed) restore();
    });
    await route.completed;
    restore();
  }

  @override
  Widget build(BuildContext context) => Visibility(
    visible: !hidden,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: Semantics(
      button: true,
      child: GestureDetector(
        onTap: open,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Cover(widget.index),
        ),
      ),
    ),
  );
}

class TripRoute extends PageRouteBuilder<void> {
  TripRoute(int index, this.origin, this.measure, bool reduced)
    : super(
        opaque: false,
        transitionDuration: reduced
            ? Duration.zero
            : const Duration(milliseconds: 420),
        reverseTransitionDuration: reduced
            ? Duration.zero
            : const Duration(milliseconds: 340),
        pageBuilder: (_, animation, _) => Reader(index, animation),
      );

  Rect? origin;
  final Rect? Function() measure;

  @override
  bool didPop(void result) {
    origin = measure();
    return super.didPop(result);
  }
}

bool shouldClose(double distance, double velocity, double height) {
  if (distance <= 0 || velocity <= -700) return false;
  return velocity >= 700 || distance >= height * .20;
}

// 正数表示手指向下，返回列表和卡片各自分到的位移。
({double list, double card}) splitDrag(double dy, double room, double pulled) {
  final list = dy > 0 ? math.min(dy, room) : math.min(0.0, dy + pulled);
  return (list: list, card: dy - list);
}

class PullController extends ScrollController {
  PullController(this.pull, this.release);
  final AnimationController pull;
  final void Function(double?) release;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => PullPosition(
    this,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class PullPosition extends ScrollPositionWithSingleContext {
  PullPosition(
    this.owner, {
    required super.physics,
    required super.context,
    super.oldPosition,
  }) : super(keepScrollOffset: false);
  final PullController owner;

  @override
  void applyUserOffset(double delta) {
    final room = math.max(0.0, pixels - minScrollExtent);
    final part = splitDrag(delta, room, owner.pull.value);
    if (part.list != 0) super.applyUserOffset(part.list);
    if (part.card != 0) {
      owner.pull.value = math.max(0.0, owner.pull.value + part.card);
    }
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    owner.pull.value = math.max(0.0, owner.pull.value);
    return PullDrag(super.drag(details, dragCancelCallback), owner);
  }
}

class PullDrag implements Drag {
  PullDrag(this.inner, this.owner);
  final Drag inner;
  final PullController owner;

  @override
  void update(DragUpdateDetails details) => inner.update(details);

  @override
  void end(DragEndDetails details) {
    if (owner.pull.value == 0) {
      inner.end(details);
      return;
    }
    // 列表已经到顶，不再给它一次惯性滚动。
    inner.cancel();
    owner.release(details.primaryVelocity ?? 0);
  }

  @override
  void cancel() {
    inner.cancel();
    if (owner.pull.value > 0) owner.release(null);
  }
}

class Reader extends StatefulWidget {
  const Reader(this.index, this.animation, {super.key});
  final int index;
  final Animation<double> animation;

  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> with SingleTickerProviderStateMixin {
  late final pull = AnimationController.unbounded(vsync: this);
  late final scroll = PullController(pull, release);
  late final changes = Listenable.merge([widget.animation, pull]);
  late TripRoute route;
  bool cancelled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    route = ModalRoute.of(context)! as TripRoute;
  }

  @override
  void dispose() {
    scroll.dispose();
    pull.dispose();
    super.dispose();
  }

  Future<void> release(double? velocity) async {
    if (!route.isCurrent) return;
    if (cancelled) velocity = null;
    final height = context.size!.height;
    if (velocity != null && shouldClose(pull.value, velocity, height)) {
      await Navigator.maybePop(context);
      if (!mounted || !route.isCurrent) return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      pull.value = 0;
      return;
    }
    final spring = SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: 260,
      ratio: 1,
    );
    pull.animateWith(
      SpringSimulation(spring, pull.value, 0, velocity ?? 0, snapToEnd: true),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      return AnimatedBuilder(
        animation: changes,
        child: Listener(
          // 识别器赢了以后，系统取消也可能走到 Drag.end。
          onPointerDown: (_) => cancelled = false,
          onPointerCancel: (_) => cancelled = true,
          child: RepaintBoundary(child: Article(widget.index, scroll)),
        ),
        builder: (context, child) {
          final p = Curves.easeInOutCubic.transform(widget.animation.value);
          final d = math.max(0.0, pull.value);
          final q = (d / (size.height * .35)).clamp(0.0, 1.0);
          final scale = 1 - .12 * q;
          final target = Rect.fromLTWH(
            size.width * (1 - scale) / 2,
            d,
            size.width * scale,
            size.height * scale,
          );
          final start = route.origin;
          final rect = RectTween(
            begin: start ?? target,
            end: target,
          ).transform(p)!;
          final radius = 24 * (1 - p + p * q);
          final fade = const Interval(.35, .85).transform(p);
          final surface = SizedBox.fromSize(
            size: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(opacity: fade, child: child),
                if (fade < 1)
                  Align(
                    alignment: Alignment.topCenter,
                    child: Opacity(
                      opacity: scroll.hasClients && scroll.offset > 0
                          ? 1 - fade
                          : 1,
                      child: Cover(widget.index),
                    ),
                  ),
              ],
            ),
          );
          return IgnorePointer(
            ignoring: !widget.animation.isCompleted,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: .42 * p * (1 - q)),
                  ),
                ),
                Positioned.fromRect(
                  rect: rect,
                  child: Opacity(
                    opacity: start == null ? p : 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: ColoredBox(
                        color: paper,
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          child: surface,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class Article extends StatelessWidget {
  const Article(this.index, this.scroll, {super.key});
  final int index;
  final ScrollController scroll;
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Material(
      color: paper,
      child: Stack(
        children: [
          ListView.builder(
            controller: scroll,
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 32,
            ),
            itemCount: paragraphs.length + 2,
            itemBuilder: (_, i) {
              if (i == 0) return Cover(index);
              if (i == 2) {
                return SizedBox(
                  height: 136,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    scrollDirection: Axis.horizontal,
                    itemCount: titles.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, j) => ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: math.min(230, width * .58),
                        child: CustomPaint(painter: Lake(j)),
                      ),
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Text(
                  paragraphs[i == 1 ? 0 : i - 2],
                  style: const TextStyle(fontSize: 18, height: 1.85),
                ),
              );
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: IconButton.filledTonal(
                  tooltip: '关闭',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Cover extends StatelessWidget {
  const Cover(this.index, {super.key});
  final int index;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.3,
    child: FittedBox(
      child: SizedBox(
        width: 364,
        height: 280,
        child: CustomPaint(
          painter: Lake(index),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  titles[index],
                  style: const TextStyle(
                    inherit: false,
                    fontFamily: 'Roboto',
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class Lake extends CustomPainter {
  Lake(this.index);
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    const palettes = [
      [0xffe76e56, 0xffffd291, 0xffc36b50, 0xff733f44, 0xff392d3a],
      [0xff509da0, 0xffffe5ac, 0xff659584, 0xff28645f, 0xff133b40],
      [0xff393977, 0xfff2abaa, 0xff8a6e99, 0xff564b7b, 0xff242747],
    ];
    final colors = palettes[index].map(Color.new).toList();
    canvas.scale(size.width / 360, size.height / 270);
    final paint = Paint();
    void wash(double top, double bottom, Color a, Color b) {
      final box = Rect.fromLTRB(0, top, 360, bottom);
      canvas.drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [a, b],
          ).createShader(box),
      );
    }

    wash(0, 270, colors[0], colors[1]);
    final x = [244.0, 112.0, 202.0][index];
    canvas.drawCircle(
      Offset(x, 88),
      35,
      paint..color = const Color(0xfffff2c8),
    );
    for (var j = 0; j < 2; j++) {
      final ridge = Path()..moveTo(0, 160);
      for (var i = 0; i <= 360; i += 4) {
        final y =
            94 +
            j * 28 +
            19 * math.sin(i / 46 + index + j * 3) +
            6 * math.cos(i / 14);
        ridge.lineTo(i.toDouble(), y);
      }
      canvas.drawPath(
        ridge
          ..lineTo(360, 160)
          ..close(),
        paint..color = colors[j + 2],
      );
    }
    wash(150, 270, colors[1], colors[3]);
    final random = math.Random(index);
    for (var i = 0; i < 60; i++) {
      final y = random.nextDouble() * 76;
      final left = x + (random.nextDouble() - .5) * (y + 32);
      canvas.drawLine(
        Offset(left, 150 + y),
        Offset(left + 14, 150 + y),
        paint
          ..color = const Color(0x99fff4c4)
          ..strokeWidth = 1.5,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(0, 185)
        ..quadraticBezierTo(160, 260, 360, 186)
        ..lineTo(360, 270)
        ..lineTo(0, 270)
        ..close(),
      paint..color = colors[4],
    );
  }

  @override
  bool shouldRepaint(Lake oldDelegate) => oldDelegate.index != index;
}
