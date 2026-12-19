part of 'main.dart';

// Nested clips accumulate blur toward the safe area. Leave the content edge
// transparent so the last line of text never hits a tinted rectangle.
class _EdgeGlass extends StatelessWidget {
  final bool top;
  const _EdgeGlass({this.top = false});
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        for (final (fraction, sigma) in const [
          (.88, .8),
          (.70, 2.3),
          (.53, 8.0),
        ])
          Align(
            alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: fraction,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: const [
                Color(0x99000000),
                Color(0x57000000),
                Color(0x00000000),
              ],
              stops: const [0, .48, 1],
            ),
          ),
        ),
      ],
    ),
  );
}

const _tabs = [1, 0, 4];

class _Dock extends StatefulWidget {
  final int section;
  final bool motion, badge;
  final ValueChanged<int> jump;
  const _Dock(this.section, this.motion, this.badge, this.jump);
  @override
  State<_Dock> createState() => _DockState();
}

class _DockState extends State<_Dock> {
  double? drag;
  @override
  Widget build(BuildContext context) {
    final selected = widget.section == 0
        ? 1
        : widget.section == 1
        ? 0
        : 2;
    final animate = widget.motion && !MediaQuery.disableAnimationsOf(context);
    return Center(
      child: SizedBox(
        width: math.min(258, MediaQuery.sizeOf(context).width * .68),
        height: 52,
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth / 3;
            void move(Offset p) {
              final next = (p.dx / width - .5).clamp(0.0, 2.0);
              final previous = drag?.round() ?? selected;
              setState(() => drag = next);
              if (next.round() != previous) {
                widget.jump(_tabs[next.round()]);
              }
            }

            void release() => setState(() => drag = null);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => move(d.localPosition),
              onHorizontalDragUpdate: (d) => move(d.localPosition),
              onHorizontalDragEnd: (_) => release(),
              onHorizontalDragCancel: release,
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
                        alignment: Alignment(x - 1, 0),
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
                                    scale: selected == index ? 1.07 : .92,
                                    curve: Curves.easeOutBack,
                                    duration: Duration(
                                      milliseconds: animate ? 285 : 0,
                                    ),
                                    child: Badge(
                                      isLabelVisible:
                                          index == 2 && widget.badge,
                                      backgroundColor: lime,
                                      child: CustomPaint(
                                        size: const Size.square(24),
                                        painter: _TabGlyph(
                                          index,
                                          selected == index,
                                        ),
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
  const _TabGlyph(this.index, this.active);
  @override
  void paint(Canvas c, Size size) {
    final paint = Paint()
      ..color = active ? Colors.white : const Color(0xaaffffff)
      ..style = active ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.85;
    if (index == 0) {
      c.drawPath(
        Path()
          ..moveTo(3, 10)
          ..quadraticBezierTo(3, 8, 5, 7)
          ..lineTo(10, 3.2)
          ..quadraticBezierTo(12, 1.8, 14, 3.2)
          ..lineTo(19, 7)
          ..quadraticBezierTo(21, 8, 21, 10)
          ..lineTo(21, 18.5)
          ..quadraticBezierTo(21, 21, 18.5, 21)
          ..lineTo(15, 21)
          ..lineTo(15, 17)
          ..cubicTo(15, 13, 9, 13, 9, 17)
          ..lineTo(9, 21)
          ..lineTo(5.5, 21)
          ..quadraticBezierTo(3, 21, 3, 18.5)
          ..close(),
        paint,
      );
    } else if (index == 1) {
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
      old.active != active || old.index != index;
}
