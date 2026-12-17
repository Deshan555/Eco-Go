import 'package:flutter/widgets.dart';

enum CategoryId { org, rec, res }

CategoryId? categoryFromJson(Object? v) => switch (v) {
  'org' => CategoryId.org,
  'rec' => CategoryId.rec,
  'res' => CategoryId.res,
  _ => null,
};

class WasteCategory {
  const WasteCategory({
    required this.labelKey,
    required this.whatKey,
    required this.dot,
    required this.bg,
    required this.fg,
  });
  final String labelKey, whatKey;
  final Color dot, bg, fg;
}

// Dot colours are collection marks, not design-system tokens; the tints behind them are.
const categories = <CategoryId, WasteCategory>{
  CategoryId.org: WasteCategory(
    labelKey: 'cat.org',
    whatKey: 'cat.org.what',
    dot: Color(0xFF5F8F12),
    bg: Color(0xFFDDF1D6),
    fg: Color(0xFF292A2C),
  ),
  CategoryId.rec: WasteCategory(
    labelKey: 'cat.rec',
    whatKey: 'cat.rec.what',
    dot: Color(0xFF3E78C9),
    bg: Color(0xFFD8E8FB),
    fg: Color(0xFF292A2C),
  ),
  CategoryId.res: WasteCategory(
    labelKey: 'cat.res',
    whatKey: 'cat.res.what',
    dot: Color(0xFF6C6D70),
    bg: Color(0xFFEDE5D6),
    fg: Color(0xFF292A2C),
  ),
};
