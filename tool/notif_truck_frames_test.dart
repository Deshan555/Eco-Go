// Renders the live trip card's driving truck: the app's TruckPicture while it drives (rocking on its
// springs, exhaust, the road running past), one 1.5 s loop as 15 frames of 200 px, into
// android/app/src/main/res/drawable-nodpi/notif_truck_drive_NN.png. notif_truck_drive.xml plays them
// in the notification (LiveTripNotifications.kt). Run it again after changing TruckPicture:
//   flutter test tool/notif_truck_frames_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dumpster/features/track/markers.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('notification truck frames', (tester) async {
    const size = 72.0, pixels = 200.0, frames = 15, loop = Duration(milliseconds: 1500);
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: const TruckPicture(size: size, moving: true),
          ),
        ),
      ),
    );
    // Let the sprite sheet load and decode.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    final out = Directory('android/app/src/main/res/drawable-nodpi');
    for (var f = 0; f < frames; f++) {
      if (f > 0) await tester.pump(loop ~/ frames);
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: pixels / size);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      File('${out.path}/notif_truck_drive_${f.toString().padLeft(2, '0')}.png').writeAsBytesSync(bytes!);
    }
  });
}
