import 'package:flutter/material.dart';

/// Dear Diary vintage palette: paper, ink, leather.
abstract final class AppColors {
  // -- Light theme: "Classic Paper" ---------------------------------
  static const Color paper = Color(0xFFF7F1E5); // page background
  static const Color paperRaised = Color(0xFFFFFAF0); // cards / sheets
  static const Color ink = Color(0xFF3A2E2A); // main text (dark brown ink)
  static const Color inkSoft = Color(0xFF7A6A5F); // secondary text
  static const Color inkFaint = Color(0xFFA99A8C); // hints
  static const Color line = Color(0xFFDCD0BC); // notebook lines / dividers
  static const Color leather = Color(0xFF7D5A44); // primary accent
  static const Color leatherDark = Color(0xFF5E4132);
  static const Color wax = Color(0xFF9C4A3C); // seal red

  // -- Dark theme: "Dark Paper" -------------------------------------
  static const Color darkPaper = Color(0xFF1E1B17);
  static const Color darkPaperRaised = Color(0xFF292521);
  static const Color darkInk = Color(0xFFE9DFCC);
  static const Color darkInkSoft = Color(0xFFB4A793);
  static const Color darkLine = Color(0xFF3A352E);
  static const Color parchment = Color(0xFFC9A47E); // dark-mode accent
  static const Color waxBright = Color(0xFFC86B5B);

  // -- Semantic ------------------------------------------------------
  static const Color success = Color(0xFF61784E);
  static const Color error = Color(0xFF9C4A3C);
  static const Color warning = Color(0xFFB08A3E);

  // -- UI Semantic Aliases -------------------------------------------
  static const Color surface = paperRaised;
  static const Color darkSurface = darkPaperRaised;
  static const Color border = line;
  static const Color darkBorder = darkLine;
  static const Color textPrimary = ink;
  static const Color darkTextPrimary = darkInk;
  static const Color textSecondary = inkSoft;
  static const Color darkTextSecondary = darkInkSoft;
}

