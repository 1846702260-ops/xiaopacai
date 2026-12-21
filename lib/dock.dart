import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'scene.dart';

const sections = ['聊天', '动态', '点子', '目标', '资源库'];
const symbols = [
  Icons.chat_bubble_outline_rounded,
  Icons.feed_outlined,
  Icons.lightbulb_outline_rounded,
  Icons.check_box_outlined,
  Icons.widgets_outlined,
];
const _tabs = [0, 1, 2, 3, 4];

class PacaiDock extends StatefulWidget {
  final int section;
  final bool motion, badge;
  final ValueChanged<int> jump;
  const PacaiDock(this.section, this.motion, this.badge, this.jump);
  @override
  State<PacaiDock> createState() => PacaiDockState();
}

class PacaiDockState extends State<PacaiDock> {
  @override
  void didUpdateWidget(PacaiDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.section != widget.section) {
      drag = null;
      if (pointer != null) interrupted = true;
    }
  }

  double? drag;
  int? pointer;
  bool interrupted = false;
  @override
  Widget build(BuildContext context) {
    final selected = widget.section;
    final preview = drag?.round() ?? selected;
    final animate = widget.motion && !MediaQuery.disableAnimationsOf(context);
    return Center(
      child: SizedBox(
        width: math.min(430, MediaQuery.sizeOf(context).width - 36),
        height: 52,
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth / _tabs.length;
            void move(Offset p) {
              if (!mounted || interrupted) return;
              final next = (p.dx / width - .5).clamp(0.0, 4.0);
              setState(() => drag = next);
            }

            void reset() {
              if (mounted && drag != null) setState(() => drag = null);
            }

            // Accepted Flutter drags can report an end for a system cancellation.
            // Only the primary finger actually lifting commits a selection.
            return Listener(
              onPointerDown: (e) {
                if (pointer != null) {
                  interrupted = true;
                  reset();
                  return;
                }
                pointer = e.pointer;
                interrupted = false;
              },
              onPointerCancel: (e) {
                if (e.pointer == pointer) {
                  interrupted = true;
                  pointer = null;
                  reset();
                }
              },
              onPointerUp: (e) {
                if (!mounted || e.pointer != pointer) return;
                pointer = null;
                final target = (e.localPosition.dx / width).floor().clamp(0, 4);
                final commit =
                    !interrupted && drag != null && target != selected;
                reset();
                if (commit) widget.jump(target);
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) => move(d.localPosition),
                onHorizontalDragUpdate: (d) => move(d.localPosition),
                onHorizontalDragEnd: (_) => reset(),
                onHorizontalDragCancel: reset,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TweenAnimationBuilder<double>(
                      duration: Duration(
                        milliseconds: !animate
                            ? 0
                            : drag != null
                            ? 55
                            : 290,
                      ),
                      curve: Curves.easeOutCubic,
                      tween: Tween(end: drag ?? selected.toDouble()),
                      builder: (_, x, child) {
                        final stretch = animate
                            ? math.sin(x * math.pi).abs() * .19
                            : 0;
                        return Align(
                          alignment: Alignment(x / 2 - 1, 0),
                          child: Transform.scale(
                            scaleX: 1.0 + stretch,
                            scaleY: 1 - stretch * .43,
                            child: child,
                          ),
                        );
                      },
                      child: SizedBox(
                        width: width,
                        child: Center(
                          child: Container(
                            width: width * .81,
                            height: 45,
                            decoration: BoxDecoration(
                              color: const Color(0x22b5b5bc),
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final (index, id) in _tabs.indexed)
                          Expanded(
                            child: Semantics(
                              selected: selected == index,
                              button: true,
                              child: Tooltip(
                                message: sections[id],
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => widget.jump(id),
                                  child: Center(
                                    child: AnimatedScale(
                                      scale: preview == index ? 1.07 : .92,
                                      curve: Curves.easeOutBack,
                                      duration: Duration(
                                        milliseconds: animate ? 285 : 0,
                                      ),
                                      child: Badge(
                                        isLabelVisible:
                                            index == 3 && widget.badge,
                                        backgroundColor: lime,
                                        child: index == 0 || index == 4
                                            ? CustomPaint(
                                                size: const Size.square(24),
                                                painter: _TabGlyph(
                                                  index,
                                                  preview == index,
                                                ),
                                              )
                                            : Icon(
                                                preview == index
                                                    ? [
                                                        Icons.chat,
                                                        Icons.feed_rounded,
                                                        Icons.lightbulb_rounded,
                                                        Icons.check_box_rounded,
                                                        Icons.widgets,
                                                      ][index]
                                                    : symbols[index],
                                                size: 24,
                                                color: preview == index
                                                    ? foregroundInk
                                                    : muted,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TabGlyph extends CustomPainter {
  final int index;
  final bool active;
  final bool light = daylight;
  _TabGlyph(this.index, this.active);
  @override
  void paint(Canvas c, Size size) {
    final paint = Paint()
      ..color = active ? foregroundInk : muted
      ..style = active ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.85;
    if (index == 0) {
      final path = Path()
        ..moveTo(7, 4)
        ..quadraticBezierTo(11, -1, 16, 3)
        ..quadraticBezierTo(22, 3, 21, 10)
        ..quadraticBezierTo(25, 15, 19, 18)
        ..quadraticBezierTo(17, 24, 11, 21)
        ..quadraticBezierTo(4, 23, 4, 16)
        ..quadraticBezierTo(-1, 12, 3, 8)
        ..quadraticBezierTo(3, 5, 7, 4)
        ..close();
      if (active) c.saveLayer(Offset.zero & size, Paint());
      c.drawPath(path, paint);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      if (active) paint.blendMode = BlendMode.clear;
      for (final x in [7.0, 13.0]) {
        c.drawPath(
          Path()
            ..moveTo(x, 12)
            ..quadraticBezierTo(x + 1.6, 9.4, x + 3.3, 11.5),
          paint,
        );
      }
      if (active) c.restore();
    } else {
      for (final x in [6.8, 17.2]) {
        for (final y in [6.8, 17.2]) {
          c.drawCircle(Offset(x, y), active ? 4.1 : 3.6, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_TabGlyph old) =>
      old.light != light || old.active != active || old.index != index;
}
