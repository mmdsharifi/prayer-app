import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Primitive palette. Raw colour values live ONLY here — widgets should use
/// the semantic roles in [AppColors] instead of reaching for these directly.
abstract final class Palette {
  // Slate (neutrals)
  static const slate50 = Color(0xFFF8FAFC);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
  static const slate800 = Color(0xFF1E293B);
  static const slate900 = Color(0xFF0F172A);
  static const slate950 = Color(0xFF070D1A);

  // Sky (brand accent)
  static const sky50 = Color(0xFFEFF6FF);
  static const sky300 = Color(0xFF7DD3FC);
  static const sky400 = Color(0xFF38BDF8);
  static const sky600 = Color(0xFF0284C7);

  // Emerald (active / success)
  static const emerald300 = Color(0xFF6EE7B7);
  static const emerald400 = Color(0xFF34D399);
  static const emerald500 = Color(0xFF10B981);
  static const emerald600 = Color(0xFF059669);
  static const emerald700 = Color(0xFF047857);

  // Amber (highlight / warning / sun)
  static const amber50 = Color(0xFFFFFBEB);
  static const amber200 = Color(0xFFFDE68A);
  static const amber400 = Color(0xFFFBBF24);
  static const amber500 = Color(0xFFF59E0B);
  static const amber600 = Color(0xFFD97706);
  static const amber700 = Color(0xFFB45309);

  // Misc
  static const rose400 = Color(0xFFFB7185);
  static const orange500 = Color(0xFFF97316);
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
}

/// 4-pt spacing scale.
abstract final class Space {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Gap between dashboard cards, in both directions (stacked and side by side).
  static const double cardGap = 12;

  /// Gap between sibling rows inside a card (list items, chips).
  static const double itemGap = 8;

  /// Space above and below an in-card divider.
  static const double section = 12;

  /// Card padding: content cards and compact single-row cards.
  static const cardPadding = EdgeInsets.all(16);
  static const cardPaddingCompact = EdgeInsets.symmetric(horizontal: 16, vertical: 12);

  /// Padding of inset rows inside a card.
  static const rowPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 10);

  /// Horizontal page gutter and max content width.
  static const double pageGutter = 24;
  static const double contentMaxWidth = 880;

  /// Minimum hit area for icon buttons.
  static const double minTap = 32;
}

/// Corner radii. Nested surfaces step down: card 18 → inset row 12 → badge 8 → chip 6.
abstract final class Radii {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double card = 18;
  static const double xl = 24;
  static const double pill = 999;

  static const BorderRadius cardBr = BorderRadius.all(Radius.circular(card));
  static const BorderRadius xsBr = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius smBr = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdBr = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgBr = BorderRadius.all(Radius.circular(lg));
}

/// Motion tokens. Keep UI motion short; scene motion is slow and ambient.
abstract final class Motion {
  static const Duration press = Duration(milliseconds: 140);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration base = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 500);
  static const Duration scene = Duration(milliseconds: 1400);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeInOutCubic;
}

/// Glass material parameters.
abstract final class Glass {
  static const double blur = 30;
  static const double rimWidthDark = 0.9;
  static const double rimWidthLight = 1.2;
}
