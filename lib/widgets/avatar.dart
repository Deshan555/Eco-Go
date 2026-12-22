import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../lib_util/name_gender.dart';
import '../theme/tokens.dart';
import '../ui/app_icon.dart';

/// How many built-in avatars there are.
const avatarCount = 25;

String avatarId(int i) => 'avatar:$i';

/// The built-in avatars by how they look: short hair, bald or a moustache; long, tied or bobbed hair;
/// and the curly ones, which suit anyone.
const maleAvatars = [0, 1, 7, 9, 10, 16, 18, 19, 24];
const femaleAvatars = [4, 5, 11, 12, 13, 21, 22, 23];
const neutralAvatars = [6, 15];

/// The first avatar of a new account, from the citizen's name ([guessGender]); a neutral one when the
/// name does not tell. The same name always gets the same avatar. They can change it in Profile.
String avatarForName({required String firstName, required String lastName}) {
  final from = switch (guessGender(firstName)) {
    NameGender.male => maleAvatars,
    NameGender.female => femaleAvatars,
    NameGender.unknown => neutralAvatars,
  };
  final sum = '$firstName $lastName'.toLowerCase().runes.fold(0, (h, c) => (h * 31 + c) & 0xFFFFFF);
  return avatarId(from[sum % from.length]);
}

/// The profile picture: a built-in avatar, a photo kept by the app, or a user icon when none is set.
class ProfilePicture extends StatelessWidget {
  const ProfilePicture({super.key, required this.picture, required this.size});
  final String? picture;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = picture;
    final Widget child;
    if (p == null) {
      child = ColoredBox(
        color: AppColors.chip,
        child: Center(child: AppIcon('user', size: size * 0.42)),
      );
    } else if (p.startsWith('avatar:')) {
      child = Avatar(int.tryParse(p.substring(7)) ?? 0);
    } else {
      child = Image.file(
        File(p),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => ColoredBox(
          color: AppColors.chip,
          child: Center(child: AppIcon('user', size: size * 0.42)),
        ),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(child: child),
    );
  }
}

/// One of the 25 built-in avatars: a flat head-and-shoulders person on a pastel circle.
class Avatar extends StatelessWidget {
  const Avatar(this.index, {super.key});
  final int index;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _AvatarPainter(index % avatarCount));
}

enum _Hair { short, side, long, bob, bun, ponytail, curly, bald, scarf }

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.i);
  final int i;

  static const _skins = [Color(0xFFF6D3B3), Color(0xFFE8B98F), Color(0xFFC98E62), Color(0xFFA06A43), Color(0xFF74482B)];
  static const _hairs = [Color(0xFF26201D), Color(0xFF4A3426), Color(0xFF7A5237), Color(0xFF9A9CA0), Color(0xFF1B1C1E)];
  static const _tops = [Color(0xFF3F6FB5), Color(0xFF5F8F12), Color(0xFFD9774A), Color(0xFF7A5AC2), Color(0xFF2F8F8A)];
  static const _scarves = [Color(0xFF7A5AC2), Color(0xFF2F8F8A), Color(0xFFD9774A)];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, c = Offset(s / 2, s / 2);
    final skin = _skins[(i * 3 + i ~/ 5) % _skins.length];
    final hair = _hairs[(i * 2 + i ~/ 7) % _hairs.length];
    final style = _Hair.values[i % _Hair.values.length];
    final glasses = i % 4 == 1, beard = i % 6 == 2, moustache = i % 7 == 3;
    final fill = Paint()..isAntiAlias = true;

    canvas.drawRect(Offset.zero & size, fill..color = AppColors.avatars[i % AppColors.avatars.length]);

    final head = Offset(c.dx, s * 0.43);
    final r = s * 0.2;

    // Hair behind the head.
    fill.color = style == _Hair.scarf ? _scarves[i % _scarves.length] : hair;
    switch (style) {
      case _Hair.long:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(head.dx - r * 1.2, head.dy - r * 1.1, head.dx + r * 1.2, s * 0.86),
            Radius.circular(r),
          ),
          fill,
        );
      case _Hair.bob:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(head.dx - r * 1.22, head.dy - r * 1.12, head.dx + r * 1.22, head.dy + r * 1.05),
            Radius.circular(r * 0.9),
          ),
          fill,
        );
      case _Hair.bun:
        canvas.drawCircle(Offset(head.dx, head.dy - r * 1.3), r * 0.42, fill);
      case _Hair.ponytail:
        canvas.drawOval(
          Rect.fromCenter(center: Offset(head.dx + r * 1.15, head.dy + r * 0.2), width: r * 0.6, height: r * 1.6),
          fill,
        );
      case _Hair.curly:
        for (var k = 0; k < 9; k++) {
          final a = math.pi + k * math.pi / 8;
          canvas.drawCircle(head + Offset(math.cos(a), math.sin(a)) * r * 1.02, r * 0.36, fill);
        }
      case _Hair.scarf:
        canvas.drawOval(Rect.fromCenter(center: head + Offset(0, r * 0.15), width: r * 2.7, height: r * 3.0), fill);
      case _Hair.short || _Hair.side || _Hair.bald:
        break;
    }

    // Shoulders and neck.
    fill.color = _tops[(i + i ~/ 3) % _tops.length];
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(s * 0.16, s * 0.72, s * 0.84, s * 1.1),
        topLeft: Radius.circular(s * 0.26),
        topRight: Radius.circular(s * 0.26),
      ),
      fill,
    );
    fill.color = Color.lerp(skin, const Color(0xFF000000), 0.08)!;
    canvas.drawRect(Rect.fromLTRB(c.dx - r * 0.36, head.dy + r * 0.6, c.dx + r * 0.36, s * 0.76), fill);
    if (style == _Hair.scarf) {
      fill.color = _scarves[i % _scarves.length];
      canvas.drawOval(Rect.fromCenter(center: Offset(c.dx, s * 0.76), width: r * 2.2, height: r * 0.9), fill);
    }

    // Head.
    fill.color = skin;
    canvas.drawCircle(head, r, fill);

    // Hair on top of the head.
    fill.color = hair;
    final cap = Path()..addArc(Rect.fromCircle(center: head, radius: r * 1.04), math.pi, math.pi);
    switch (style) {
      case _Hair.short || _Hair.bun || _Hair.ponytail || _Hair.long || _Hair.bob:
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(0, 0, s, head.dy - r * 0.38));
        canvas.drawPath(cap, fill);
        canvas.restore();
      case _Hair.side:
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(0, 0, s, head.dy - r * 0.2));
        canvas.drawCircle(head + Offset(-r * 0.25, -r * 0.25), r * 0.98, fill);
        canvas.restore();
      case _Hair.curly:
        for (var k = 1; k < 8; k++) {
          final a = math.pi + k * math.pi / 8;
          canvas.drawCircle(head + Offset(math.cos(a), math.sin(a)) * r * 0.72, r * 0.32, fill);
        }
      case _Hair.scarf:
        fill.color = _scarves[i % _scarves.length];
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(0, 0, s, head.dy - r * 0.45));
        canvas.drawPath(cap, fill);
        canvas.restore();
      case _Hair.bald:
        break;
    }

    // Face.
    final dark = Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF26201D);
    if (beard) {
      fill.color = hair;
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, head.dy + r * 0.25, s, s));
      canvas.drawCircle(head, r * 1.03, fill);
      canvas.restore();
      fill.color = skin;
      canvas.drawOval(Rect.fromCenter(center: head + Offset(0, r * 0.38), width: r * 0.7, height: r * 0.3), fill);
    }
    canvas.drawCircle(head + Offset(-r * 0.38, r * 0.02), r * 0.085, dark);
    canvas.drawCircle(head + Offset(r * 0.38, r * 0.02), r * 0.085, dark);
    final line = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.016
      ..color = const Color(0xFF26201D);
    canvas.drawArc(
      Rect.fromCenter(center: head + Offset(0, r * 0.36), width: r * 0.6, height: r * 0.4),
      0.3,
      math.pi - 0.6,
      false,
      line,
    );
    if (moustache) {
      canvas.drawLine(
        head + Offset(-r * 0.3, r * 0.3),
        head + Offset(r * 0.3, r * 0.3),
        line
          ..color = hair
          ..strokeWidth = s * 0.03,
      );
    }
    if (glasses) {
      final g = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.016
        ..color = const Color(0xFF26201D);
      canvas.drawCircle(head + Offset(-r * 0.4, r * 0.02), r * 0.27, g);
      canvas.drawCircle(head + Offset(r * 0.4, r * 0.02), r * 0.27, g);
      canvas.drawLine(head + Offset(-r * 0.13, r * 0.02), head + Offset(r * 0.13, r * 0.02), g);
    }
  }

  @override
  bool shouldRepaint(_AvatarPainter old) => old.i != i;
}
