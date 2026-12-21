import 'dart:math' as math;
import 'package:flutter/material.dart';

final appearance = ValueNotifier<int>(0);
bool daylight = false;
Color get ink => daylight ? const Color(0xfff5f7fa) : const Color(0xff090e10);
Color get foregroundInk => daylight ? const Color(0xff192328) : Colors.white;
Color get muted => daylight ? const Color(0xff50606b) : const Color(0xffa2acae);
Color get panel => daylight ? Colors.white : const Color(0xff161d20);
Color get rim => daylight ? const Color(0x20002030) : const Color(0x1cffffff);
final accent = ValueNotifier<Color>(const Color(0xffd8fc88));
Color get lime {
  if (!daylight) return accent.value;
  final h = HSLColor.fromColor(accent.value);
  return h.withLightness(.27).withSaturation(.57).toColor();
}

double glassOpacity = 1;
const art = 'assets/aurora.png';
const gap = SizedBox(height: 16);
TextStyle style(
  double size, [
  Color? color,
  FontWeight weight = FontWeight.w400,
]) => TextStyle(
  fontSize: size,
  color: color ?? foregroundInk,
  fontWeight: weight,
  height: 1.36,
  letterSpacing: .2,
);
BoxDecoration glass({Color? color, double radius = 24}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  color: color ?? panel,
  border: Border.all(color: rim),
);
Widget round(
  IconData icon,
  VoidCallback tap, {
  bool bright = false,
  double size = 44,
  String? label,
}) => Container(
  width: size,
  height: size,
  decoration: glass(
    color: bright
        ? lime
        : daylight
        ? const Color(0xcaffffff)
        : const Color(0x99202929),
    radius: size,
  ),
  child: IconButton(
    tooltip: label,
    onPressed: tap,
    padding: EdgeInsets.zero,
    icon: Icon(icon, color: bright ? ink : foregroundInk, size: size * .51),
  ),
);

class RenderBudget extends InheritedWidget {
  final bool reduced;
  const RenderBudget({super.key, required this.reduced, required super.child});
  static bool saving(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RenderBudget>()?.reduced ??
      false;
  @override
  bool updateShouldNotify(RenderBudget oldWidget) =>
      reduced != oldWidget.reduced;
}

class Aurora extends StatefulWidget {
  const Aurora({super.key});
  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> with SingleTickerProviderStateMixin {
  late final anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.of(context) ||
        RenderBudget.saving(context)) {
      anim.stop();
    } else if (!anim.isAnimating && anim.value < .2) {
      anim.animateTo(.2, curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          art,
          fit: BoxFit.cover,
          alignment: MediaQuery.sizeOf(context).height < 740
              ? const Alignment(0, -.55)
              : const Alignment(0, -.36),
        ),
        RepaintBoundary(child: CustomPaint(painter: Fireflies(anim))),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xbb02070a),
                Colors.transparent,
                Colors.transparent,
                ink,
              ],
              stops: [0, .29, .66, 1],
            ),
          ),
        ),
      ],
    ),
  );
}

class Fireflies extends CustomPainter {
  final Animation<double> phase;
  Fireflies(this.phase) : super(repaint: phase);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    for (int i = 0; i < 40; i++) {
      final t = phase.value * math.pi * 2 + i * 7.3;
      final x = (i * 67 % 101) / 101 * s.width + math.sin(t) * 10;
      final y = (i * 37 % 89) / 89 * s.height + math.cos(t) * 15;
      if ((x - s.width / 2).abs() < s.width * .24 && y > s.height * .32)
        continue;
      final alpha = .36 + .35 * math.sin(2 * t);
      p.color = lime.withValues(alpha: alpha);
      c.drawCircle(Offset(x, y), i % 3 == 0 ? 1.4 : .75, p);
    }
  }

  @override
  bool shouldRepaint(Fireflies old) => phase != old.phase;
}

class Mood extends StatelessWidget {
  final String title, sub;
  final int n;
  final VoidCallback tap;
  const Mood(this.title, this.sub, this.n, this.tap, {super.key});
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 740;
    final tint = [
      lime,
      const Color(0xffc4b8ff),
      const Color(0xffffcd97),
      const Color(0xff89e6e3),
    ][n % 4];
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: tap,
        child: Container(
          height: compact ? 85 : 123,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            border: Border.all(color: rim),
            borderRadius: BorderRadius.circular(23),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(tint.withValues(alpha: .15), ink),
                panel,
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: Silk(n, tint)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 15, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          [
                            n == 4
                                ? Icons.cloud_outlined
                                : Icons.graphic_eq_rounded,
                            Icons.nightlight_round,
                            Icons.auto_awesome,
                            Icons.calendar_today_outlined,
                          ][n % 4],
                          color: tint,
                          size: 22,
                        ),
                        const Icon(
                          Icons.north_east_rounded,
                          size: 17,
                          color: Colors.white54,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      style: style(16, foregroundInk, FontWeight.w600),
                    ),
                    if (!compact) Text(sub, style: style(12, muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Silk extends CustomPainter {
  final int index;
  final Color color;
  Silk(this.index, this.color);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .62;
    for (var i = 0; i < 21; i++) {
      p.color = color.withValues(alpha: .09 + i * .014);
      final path = Path()
        ..moveTo(-5, s.height - 8 + i * 1.2)
        ..cubicTo(
          s.width * .42,
          s.height - 35 + i * 1.6,
          s.width * .65,
          s.height + 42 - i * 1.4,
          s.width + 5,
          s.height - (index.isEven ? 50 : 24) + i * 1.7,
        );
      c.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(Silk old) => index != old.index;
}

class VoicePulse extends StatefulWidget {
  const VoicePulse({super.key});
  @override
  State<VoicePulse> createState() => _VoicePulseState();
}

class _VoicePulseState extends State<VoicePulse>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.of(context) ||
        MediaQuery.disableAnimationsOf(context) ||
        RenderBudget.saving(context)) {
      pulse.stop();
    } else if (!pulse.isAnimating) {
      pulse.repeat();
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: AnimatedBuilder(
      animation: pulse,
      builder: (context, _) {
        final phase = MediaQuery.disableAnimationsOf(context)
            ? 0
            : pulse.value * math.pi * 2;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(21, (i) {
            final a = math.sin(math.pi * i / 20);
            return Container(
              width: 3,
              margin: const EdgeInsets.symmetric(horizontal: 1.7),
              height: 4 + 22 * a * (.58 + .42 * math.sin(phase + i * .82)),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: lime.withValues(alpha: .32 + .68 * a),
              ),
            );
          }),
        );
      },
    ),
  );
}
