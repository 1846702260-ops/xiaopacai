import 'dart:math' as math;
import 'scene.dart' show RenderBudget;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum PetMood { neutral, joyful, gentle, confused }

PetMood classifyMood(String text) {
  if (RegExp('难过|辛苦|抱抱|遗憾|别担心|陪着你').hasMatch(text)) return PetMood.gentle;
  if (RegExp('完成|成功|恭喜|太棒|开心|🎉').hasMatch(text)) return PetMood.joyful;
  return PetMood.neutral;
}

/// Each moving part has its own pivot, including the headset and both leaves.
class Sprout extends StatefulWidget {
  final double size;
  final int skin;
  final PetMood mood;
  final ImageProvider? portrait;
  final bool motion, haptics, listening, speaking, thinking;
  final VoidCallback onPlay, onHold;
  const Sprout({
    super.key,
    required this.size,
    this.skin = 0,
    this.mood = PetMood.neutral,
    this.portrait,
    required this.motion,
    required this.haptics,
    required this.onPlay,
    required this.onHold,
    this.listening = false,
    this.speaking = false,
    this.thinking = false,
  });
  @override
  State<Sprout> createState() => _SproutState();
}

class _SproutState extends State<Sprout> with TickerProviderStateMixin {
  late final time = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  late final bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
    value: 1,
  );
  Offset gaze = Offset.zero;
  bool looping = false;
  void sync() {
    final allowed =
        widget.motion &&
        TickerMode.of(context) &&
        !MediaQuery.disableAnimationsOf(context) &&
        !RenderBudget.saving(context);
    final active = widget.listening || widget.speaking;
    if (!allowed) {
      time.stop();
      looping = false;
    } else if (active && !looping) {
      looping = true;
      time.repeat();
    } else if (!active && looping) {
      looping = false;
      time.stop();
      time.value = 0;
    } else if (!active && !time.isAnimating && time.value < .22) {
      time.animateTo(.22, curve: Curves.easeOut);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(Sprout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.motion &&
        widget.mood == PetMood.joyful &&
        (oldWidget.thinking && !widget.thinking ||
            oldWidget.mood != widget.mood) &&
        !MediaQuery.disableAnimationsOf(context) &&
        !RenderBudget.saving(context))
      bounce.forward(from: 0);
    sync();
  }

  @override
  void dispose() {
    time.dispose();
    bounce.dispose();
    super.dispose();
  }

  void play() {
    if (widget.haptics) HapticFeedback.lightImpact();
    if (!MediaQuery.disableAnimationsOf(context)) bounce.forward(from: 0);
    widget.onPlay();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: '小趴菜宠物，轻点玩耍，长按互动',
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: play,
      onLongPress: widget.onHold,
      onPanUpdate: (e) => setState(
        () => gaze =
            (e.localPosition - Offset(widget.size / 2, widget.size / 2)) /
            (widget.size * .5),
      ),
      onPanCancel: () => setState(() => gaze = Offset.zero),
      onPanEnd: (_) {
        setState(() => gaze = Offset.zero);
        play();
      },
      child: RepaintBoundary(
        child: widget.portrait != null
            ? AnimatedBuilder(
                animation: Listenable.merge([time, bounce]),
                builder: (_, child) => Transform.translate(
                  offset: Offset(
                    gaze.dx * 3,
                    math.sin(time.value * math.pi * 8) * 2 -
                        math.sin(bounce.value * math.pi) * 7,
                  ),
                  child: child,
                ),
                child: CircleAvatar(
                  radius: widget.size / 2,
                  backgroundImage: widget.portrait,
                ),
              )
            : CustomPaint(
                size: Size.square(widget.size),
                painter: BuddyPaint(time, bounce, gaze, widget),
              ),
      ),
    ),
  );
}

class BuddyPaint extends CustomPainter {
  final Animation<double> time, jump;
  final Offset gaze;
  final Sprout mode;
  BuddyPaint(this.time, this.jump, this.gaze, this.mode)
    : super(repaint: Listenable.merge([time, jump]));
  @override
  bool shouldRepaint(BuddyPaint old) =>
      old.gaze != gaze ||
      old.mode.skin != mode.skin ||
      old.mode.mood != mode.mood ||
      old.mode.listening != mode.listening ||
      old.mode.speaking != mode.speaking ||
      old.mode.thinking != mode.thinking ||
      old.time != time ||
      old.jump != jump;
  @override
  void paint(Canvas c, Size s) {
    const pi = math.pi;
    final t = time.value * 2 * pi, j = jump.value;
    final hop = math.sin(pi * j) * math.sin(pi * j) * 32;
    final squash = math.sin(j * 5 * pi) * (1 - j) * .16;
    final f = math.sin(t * 4);
    c.scale(s.width / 240);
    c.translate(120, 133);
    Paint solid(int v) => Paint()..color = Color(v);
    Paint radial(
      Rect r,
      List<int> colors, [
      Alignment origin = const Alignment(-.28, -.46),
    ]) => Paint()
      ..shader = RadialGradient(
        center: origin,
        radius: .78,
        colors: colors.map(Color.new).toList(),
      ).createShader(r);
    Paint gold(Rect r) => Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xfffff9da),
          Color(0xffb87d31),
          Color(0xffffdf87),
          Color(0xff8d5920),
          Color(0xfffed178),
        ],
      ).createShader(r);
    Rect oval(double x, double y, double w, double h) =>
        Rect.fromCenter(center: Offset(x, y), width: w, height: h);
    void line(Path p, Paint paint, double width) => c.drawPath(
      p,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    final glow = oval(0, 3, 212, 193);
    c.drawOval(
      glow,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x88dfff55), Color(0x00caff49)],
        ).createShader(glow),
    );
    if (j < 1) {
      for (int i = 0; i < 10; i++) {
        final a = i * pi * .2, r = 72 + 64 * Curves.easeOut.transform(j);
        c.drawCircle(
          Offset(math.cos(a) * r, math.sin(a) * r - hop),
          5 * (1 - j),
          solid(i.isEven ? 0xffffef99 : 0xffffb1cb),
        );
      }
    }
    c.translate(
      gaze.dx.clamp(-1, 1) * 18,
      -hop + f * 6 + gaze.dy.clamp(-1, 1) * 13,
    );
    c.scale(1 + squash, 1 - squash);

    c.rotate(
      .04 * math.sin(2 * t) +
          .16 * math.sin(j * 4 * pi) * (1 - j) +
          (mode.listening ? .13 : 0) +
          gaze.dx.clamp(-1, 1) * .12,
    );
    final leaf = [
      [0xffffffaf, 0xffc4ee36, 0xff72a017, 0xffedff7c],
      [0xffffffff, 0xffe1dcff, 0xffb6a0e8, 0xffffecff],
      [0xfffff5c4, 0xffffbe68, 0xffd17730, 0xffffdb8f],
    ][mode.skin];
    if (mode.skin != 0) {
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side, 1);
        c.translate(44, -55);
        c.rotate(.18 + f * .12 + squash);
        if (mode.skin == 1) {
          final ear = oval(0, -29, 41, 91);
          c.drawOval(ear, radial(ear, leaf));
          c.drawOval(oval(0, -30, 19, 65), solid(0xffffa6ce));
        } else {
          final ear = Path()
            ..moveTo(-24, -8)
            ..quadraticBezierTo(25, -72, 31, -43)
            ..lineTo(36, 40)
            ..close();
          c.drawPath(ear, radial(oval(8, -10, 60, 92), leaf));
          c.drawPath(
            Path()
              ..moveTo(-10, -5)
              ..lineTo(23, -39)
              ..lineTo(23, 10)
              ..close(),
            solid(0xffff9793),
          );
        }
        c.restore();
      }
    }
    for (final a in [-1.0, 1.0]) {
      final foot = oval(a * 37, 72 + a * math.sin(8 * t) * 3, 34, 30);
      c.drawOval(foot, radial(foot, leaf));
    }
    final band = Path()
      ..moveTo(-92, 0)
      ..cubicTo(-92, -124, 92, -124, 92, 0);
    if (mode.skin == 0) line(band, gold(oval(0, -43, 180, 100)), 15);
    if (mode.skin == 0) line(band, solid(0xff29291e), 8);
    final body = oval(0, 3, 172, 156);
    c.drawOval(
      body,
      radial(
        body,
        mode.skin != 0
            ? leaf
            : [0xfff6ff9c, 0xffd8f546, 0xffbedb32, 0xff95b322, 0xfff2ff73],
      ),
    );
    c.drawOval(
      body,
      Paint()
        ..color = const Color(0xb4f3ffa2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    if (mode.skin == 2) {
      for (final a in [-1.0, 0.0, 1.0])
        c.drawOval(oval(a * 21, -57, 11, 30 - a.abs() * 9), solid(0xffc87939));
      for (final a in [-1.0, 1.0])
        c.drawOval(oval(a * 9, 9, 27, 24), solid(0xffffefce));
    }
    if (mode.skin == 0) {
      c.save();
      c.translate(0, -73);
      c.rotate(.12 * math.sin(t * 5) + .27 * math.sin(j * 6 * pi) * (1 - j));
      line(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(0, -18, -6, -23),
        solid(0xff9ac923),
        5,
      );
      for (final a in [-1.0, 1.0]) {
        c.save();
        c.translate(0, -15);
        c.scale(a, 1);
        c.rotate((a < 0 ? .28 : -.07) + math.cos(t * 4) * .12);
        final l = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(5, -32, 45, -25)
          ..quadraticBezierTo(41, 2, 0, 0);
        c.drawPath(l, radial(oval(23, -13, 47, 30), leaf));
        line(l, solid(0xb8f8ffb8), 1);
        line(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(13, -13, 31, -19),
          solid(0x80ffffcd),
          1.4,
        );
        c.restore();
      }
      c.restore();
    }
    final blink = math.pow(math.cos(2 * t + 1), 160).toDouble();
    final dx =
        5 * gaze.dx.clamp(-1, 1) +
        (mode.thinking ? 5 * math.sin(t * 8) : math.sin(t * 3) * 2);
    for (final a in [-1.0, 1.0]) {
      c.save();
      c.scale(a, 1);
      c.translate(86, 0);
      c.rotate(-.15);
      final pad = oval(-4, 0, 36, 78);
      c.drawOval(pad, radial(pad, [0xff665d45, 0xff151411, 0xff483822]));
      final ear = oval(12, -1, 30, 70);
      c.drawOval(ear, gold(ear));
      c.drawOval(oval(17, 0, 17, 54), gold(oval(22, -2, 18, 54)));
      c.drawOval(oval(16, -8, 5, 32), solid(0x70fff9e1));
      c.restore();
      final blush = oval(48 * a, 15, 36, 19);
      c.drawOval(
        blush,
        radial(blush, [0xcaff875d, 0x00ff875d], Alignment.center),
      );
      c.save();
      c.translate(33 * a + dx, -6 + gaze.dy.clamp(-1, 1) * 6);
      if (j < .68 && j > .12) {
        line(
          Path()
            ..moveTo(-7, 1)
            ..quadraticBezierTo(0, -9, 7, 1),
          solid(0xff281808),
          4,
        );
      } else {
        c.scale(
          1,
          (mode.mood == PetMood.gentle ? 0.54 : 1.0) * (1 - blink * .92),
        );
        final eye = oval(0, 0, 17, 21);
        c.drawOval(eye, radial(eye, [0xff52412d, 0xff0c0b09, 0xff261811]));
        c.drawCircle(const Offset(-2.6, -4), 3.1, solid(0xfffffffa));
        c.drawCircle(const Offset(3, 2), 1.3, solid(0xffc1a879));
      }
      c.restore();
    }
    c.translate(dx * .65, 0);
    if (mode.speaking || hop > 9) {
      final h = mode.speaking ? 9 + 6 * math.sin(t * 38) : 13.0;
      c.drawOval(oval(0, 9, 17, h), solid(0xff391d16));
      c.drawOval(oval(0, 9 + h * .27, 10, h * .32), solid(0xfffd9583));
    } else {
      line(
        Path()
          ..moveTo(-8, 5)
          ..quadraticBezierTo(
            0,
            mode.mood == PetMood.confused
                ? -4
                : mode.mood == PetMood.joyful
                ? 20
                : 13,
            8,
            5,
          ),
        solid(0xff30210c),
        3.6,
      );
    }
    if (j < 1) {
      for (final a in [-1.0, 1.0]) {
        c.save();
        c.translate(a * (62 + 30 * j), -48 - j * 53);
        c.scale(1 - j * .5);
        final heart = Path()
          ..moveTo(0, 9)
          ..cubicTo(-28, -9, -6, -17, 0, -7)
          ..cubicTo(6, -17, 28, -9, 0, 9);
        c.drawPath(
          heart,
          Paint()..color = const Color(0xffff8f9d).withValues(alpha: 1 - j),
        );
        c.restore();
      }
    }
  }
}
