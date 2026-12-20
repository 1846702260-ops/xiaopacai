import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/pet.dart';

void main() {
  testWidgets(
    'Render the shared native portraits using the actual Flutter painter',
    (t) async {
      for (var i = 0; i < 3; i++) {
        final record = ui.PictureRecorder();
        final painter = BuddyPaint(
          const AlwaysStoppedAnimation(0),
          const AlwaysStoppedAnimation(1),
          Offset.zero,
          Sprout(
            size: 320,
            skin: i,
            motion: false,
            haptics: false,
            onPlay: () {},
            onHold: () {},
          ),
        );
        painter.paint(Canvas(record), const Size.square(320));
        final pic = record.endRecording();
        await t.runAsync(() async {
          final img = await pic.toImage(320, 320);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          File(
            'full/PacaiPet$i.png',
          ).writeAsBytesSync(data!.buffer.asUint8List());
          img.dispose();
        });
        pic.dispose();
      }
    },
  );
}
