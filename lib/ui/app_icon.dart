import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';

/// Every icon the app uses. Config files refer to icons by these names.
const appIcons = <String, IconData>{
  'home': LucideIcons.house,
  'map': LucideIcons.map,
  'calendar': LucideIcons.calendar,
  'flag': LucideIcons.flag,
  'bell': LucideIcons.bell,
  'truck': LucideIcons.truck,
  'leaf': LucideIcons.leaf,
  'lightbulb': LucideIcons.lightbulb,
  'trash': LucideIcons.trash2,
  'pin': LucideIcons.mapPin,
  'alert': LucideIcons.triangleAlert,
  'message': LucideIcons.messageSquare,
  'package': LucideIcons.package,
  'clock': LucideIcons.clock,
  'checkCircle': LucideIcons.circleCheck,
  'circleX': LucideIcons.circleX,
  'ban': LucideIcons.ban,
  'bin': LucideIcons.trash,
  'droplets': LucideIcons.droplets,
  'messageMore': LucideIcons.messageCircleMore,
  'send': LucideIcons.send,
  'users': LucideIcons.users,
  'route': LucideIcons.route,
  'moon': LucideIcons.moon,
  'phone': LucideIcons.smartphone,
  'back': LucideIcons.chevronLeft,
  'forward': LucideIcons.chevronRight,
  'down': LucideIcons.chevronDown,
  'close': LucideIcons.x,
  'drop': LucideIcons.droplet,
  'lock': LucideIcons.lock,
  'eye': LucideIcons.eye,
  'eyeOff': LucideIcons.eyeOff,
  'info': LucideIcons.info,
  'locate': LucideIcons.locateFixed,
  'north': LucideIcons.navigation2,
  'minus': LucideIcons.minus,
  'autoCamera': LucideIcons.video,
  'camera': LucideIcons.camera,
  'volume': LucideIcons.volume2,
  'stop': LucideIcons.circleStop,
  'verified': LucideIcons.badgeCheck,
  'signOut': LucideIcons.logOut,
  'offline': LucideIcons.wifiOff,
  'check': LucideIcons.check,
  'pencil': LucideIcons.pencil,
  'sliders': LucideIcons.slidersHorizontal,
  'navigate': LucideIcons.navigation,
  'search': LucideIcons.search,
  'image': LucideIcons.image,
  'bug': LucideIcons.bug,
  'refresh': LucideIcons.refreshCw,
  'user': LucideIcons.user,
  'globe': LucideIcons.globe,
  'mapPinned': LucideIcons.mapPinned,
  'expand': LucideIcons.maximize2,
  'play': LucideIcons.circlePlay,
  'sunMoon': LucideIcons.sunMoon,
  'sun': LucideIcons.sun,
  'palette': LucideIcons.palette,
  'contrast': LucideIcons.contrast,
  'layers': LucideIcons.layers,
  'accessibility': LucideIcons.accessibility,
  'database': LucideIcons.database,
  'mail': LucideIcons.mail,
  'call': LucideIcons.phone,
  'bold': LucideIcons.bold,
  'letterText': LucideIcons.letterText,
  'type': LucideIcons.type,
  'wind': LucideIcons.wind,
  'panelBottom': LucideIcons.panelBottom,
  'bellRing': LucideIcons.bellRing,
  'bellOff': LucideIcons.bellOff,
  'vibrate': LucideIcons.vibrate,
  'briefcase': LucideIcons.briefcase,
  'plus': LucideIcons.plus,
  'more': LucideIcons.ellipsisVertical,
  'shield': LucideIcons.shieldCheck,
  'help': LucideIcons.lifeBuoy,
  'grid': LucideIcons.layoutGrid,
  'clipboard': LucideIcons.clipboardList,
};

class AppIcon extends StatelessWidget {
  /// 20 px by default; 18 in dense rows, 22 in the navigation bar, 24 alone.
  const AppIcon(this.name, {super.key, this.size = AppSize.icon, this.color, this.label});
  final String name;
  final double size;
  final Color? color; // ink when not given
  final String? label; // accessibility label; null = decorative

  @override
  Widget build(BuildContext context) {
    assert(appIcons.containsKey(name), 'Unknown icon "$name"');
    return Icon(appIcons[name], size: size, color: color ?? AppColors.ink, semanticLabel: label);
  }
}

/// An icon on a disc: 44 px on `chip` at the head of a card, 40 px on `glass` in a setting row.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = AppSize.iconCircle, this.iconSize = AppSize.icon, this.bg, this.fg})
    : _row = false;

  const IconTile.row(this.icon, {super.key, this.bg, this.fg})
    : size = AppSize.rowIcon,
      iconSize = AppSize.icon,
      _row = true;

  final String icon;
  final double size, iconSize;
  final Color? bg, fg; // chip (glass in a row) and ink when not given
  final bool _row;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.base,
    curve: AppMotion.curve,
    width: size,
    height: size,
    decoration: BoxDecoration(color: bg ?? (_row ? AppColors.glass : AppColors.chip), shape: BoxShape.circle),
    alignment: Alignment.center,
    child: AppIcon(icon, size: iconSize, color: fg ?? AppColors.ink),
  );
}
