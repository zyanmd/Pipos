import 'package:flutter/widgets.dart';

/// Single source of truth for the uniform Moko Bubble UI scale.
///
/// Semua kontrol memakai satu skala tinggi, radius, dan ketebalan border
/// yang seragam di seluruh aplikasi agar tampilan rapi, konsisten, dan proporsional.
class AppMetrics {
  AppMetrics._();

 // ── Uniform Sizes ────────────────────────────────────────────────────────
 /// Tinggi standar semua tombol utama, input field, dan search bar.
  static const double controlHeight = 50;

 /// Tinggi seragam untuk chip, "Lihat Semua", filter pill, dan segmented control.
  static const double compactHeight = 40;

 /// Ukuran seragam tombol ikon bulat (back button, action button, header icon).
  static const double iconButtonSize = 44;

 /// Tinggi floating pill bottom navigation bar & companion bubble.
  static const double navBarHeight = 70;

 /// Ukuran ikon standar di dalam kontrol.
  static const double iconSize = 20;

 // ── Uniform Radii (hanya 5 skala di seluruh aplikasi) ────────────────────
 /// Radius elemen kecil: badge, thumbnail kecil, chip gambar.
  static const double smallRadius = 10;

 /// Radius seragam semua kartu, container grup, poster, snackbar, dan input multiline.
  static const double cardRadius = 22;

 /// Radius seragam semua dialog dan bottom sheet.
  static const double sheetRadius = 28;

 /// Radius penuh (kapsul/bulat) untuk semua tombol, input 1 baris, chip, dan nav dock.
  static const double pillRadius = 999;

 /// Radius squircle seragam untuk badge ikon kecil di dalam kartu.
  static const double tileRadius = 14;

 // ── Borders & spacing ────────────────────────────────────────────────────
  static const double borderWidth = 1.0;
  static const double pagePadding = 16;
  static const double itemGap = 12;

  static const EdgeInsets pillPadding =
      EdgeInsets.symmetric(horizontal: 20, vertical: 12);

  static const EdgeInsets cardPadding = EdgeInsets.all(pagePadding);

 // ── Text ─────────────────────────────────────────────────────────────────
  static const double buttonFontSize = 15;
  static const double compactFontSize = 13;
  static const double labelFontSize = 10;

 /// Bayangan lembut seragam untuk permukaan bubble mengambang.
  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0x33000000),
      blurRadius: 8,
      offset: Offset(0, 3),
    ),
  ];

  static const List<BoxShadow> lightSoftShadow = [
    BoxShadow(
      color: Color(0x142A2140),
      blurRadius: 8,
      offset: Offset(0, 3),
    ),
  ];
}
