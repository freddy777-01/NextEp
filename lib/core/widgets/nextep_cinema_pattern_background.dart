import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// Paints NextEp's signature Misty Seafoam architectural micro-dot grid and
/// delicate minimalist cinema line-art motifs edge-to-edge behind screens and
/// behind the frosted blurred bottom navigation bar.
///
/// Wrapped in a [RepaintBoundary] so the static vector canvas is rasterized
/// once and stays silky-smooth during scrolling.
class NextEpCinemaPatternBackground extends StatelessWidget {
  const NextEpCinemaPatternBackground({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final baseColor =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardGlassColor = (isDark
            ? AppColors.darkSurface
            : AppColors.lightSurface)
        .withValues(alpha: isDark ? 0.80 : 0.82);
    final overlayStyle = isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: ColoredBox(
        color: baseColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _CinemaDotPatternPainter(isDark: isDark),
                  ),
                ),
              ),
            ),
            Theme(
              data: theme.copyWith(
                scaffoldBackgroundColor: Colors.transparent,
                appBarTheme: theme.appBarTheme.copyWith(
                  backgroundColor: Colors.transparent,
                  systemOverlayStyle: overlayStyle,
                ),
                cardTheme: theme.cardTheme.copyWith(
                  color: cardGlassColor,
                ),
              ),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

enum _CinemaMotifKind {
  filmStrip,
  clapperboard,
  ticket,
  playFrame,
  retroTv,
  sparkleLarge,
  sparkleSmall,
}

class _MotifPlacement {
  const _MotifPlacement(
    this.kind,
    this.xFactor,
    this.yFactor,
    this.angleRad,
    this.scale,
  );

  final _CinemaMotifKind kind;
  final double xFactor;
  final double yFactor;
  final double angleRad;
  final double scale;
}

/// Thoughtfully spaced cinema motifs spanning the full canvas from the upper
/// header all the way to the very bottom edge so the frosted-glass nav bar
/// visibly blurs cinema silhouettes & dots underneath on every page.
const List<_MotifPlacement> _kMotifPlacements = [
  // Top header & tab band
  _MotifPlacement(_CinemaMotifKind.sparkleSmall, 0.17, 0.07, 0.0, 0.92),
  _MotifPlacement(_CinemaMotifKind.filmStrip, 0.36, 0.08, -0.14, 0.94),
  _MotifPlacement(_CinemaMotifKind.sparkleLarge, 0.56, 0.06, 0.0, 0.95),
  _MotifPlacement(_CinemaMotifKind.clapperboard, 0.76, 0.09, 0.12, 0.90),
  _MotifPlacement(_CinemaMotifKind.ticket, 0.22, 0.14, 0.14, 0.92),
  _MotifPlacement(_CinemaMotifKind.playFrame, 0.64, 0.14, -0.10, 0.90),
  _MotifPlacement(_CinemaMotifKind.sparkleSmall, 0.89, 0.15, 0.0, 0.92),

  // Upper-body band
  _MotifPlacement(_CinemaMotifKind.clapperboard, 0.10, 0.23, -0.15, 0.96),
  _MotifPlacement(_CinemaMotifKind.sparkleSmall, 0.38, 0.22, 0.0, 0.92),
  _MotifPlacement(_CinemaMotifKind.filmStrip, 0.68, 0.24, 0.12, 0.94),
  _MotifPlacement(_CinemaMotifKind.sparkleLarge, 0.90, 0.25, 0.0, 0.95),

  // Upper-mid band
  _MotifPlacement(_CinemaMotifKind.sparkleLarge, 0.20, 0.35, 0.0, 0.92),
  _MotifPlacement(_CinemaMotifKind.retroTv, 0.49, 0.36, -0.08, 0.96),
  _MotifPlacement(_CinemaMotifKind.playFrame, 0.85, 0.36, 0.14, 0.96),

  // Mid-body band
  _MotifPlacement(_CinemaMotifKind.ticket, 0.09, 0.48, 0.14, 0.98),
  _MotifPlacement(_CinemaMotifKind.sparkleSmall, 0.36, 0.50, 0.0, 0.95),
  _MotifPlacement(_CinemaMotifKind.clapperboard, 0.68, 0.49, -0.14, 0.96),
  _MotifPlacement(_CinemaMotifKind.filmStrip, 0.91, 0.53, 0.16, 0.96),

  // Lower-mid band
  _MotifPlacement(_CinemaMotifKind.playFrame, 0.22, 0.63, -0.11, 0.96),
  _MotifPlacement(_CinemaMotifKind.sparkleLarge, 0.52, 0.65, 0.0, 1.0),
  _MotifPlacement(_CinemaMotifKind.ticket, 0.83, 0.66, -0.12, 0.96),

  // Lower page band
  _MotifPlacement(_CinemaMotifKind.filmStrip, 0.13, 0.78, -0.17, 1.04),
  _MotifPlacement(_CinemaMotifKind.sparkleSmall, 0.36, 0.80, 0.0, 1.0),
  _MotifPlacement(_CinemaMotifKind.retroTv, 0.59, 0.79, 0.10, 0.98),
  _MotifPlacement(_CinemaMotifKind.clapperboard, 0.86, 0.79, -0.15, 1.04),

  // Bottom nav band (extends right to the bottom edge behind the frosted nav)
  _MotifPlacement(_CinemaMotifKind.ticket, 0.09, 0.92, 0.14, 1.06),
  _MotifPlacement(_CinemaMotifKind.sparkleLarge, 0.24, 0.95, 0.0, 1.10),
  _MotifPlacement(_CinemaMotifKind.playFrame, 0.41, 0.92, -0.10, 1.06),
  _MotifPlacement(_CinemaMotifKind.clapperboard, 0.59, 0.95, 0.12, 1.06),
  _MotifPlacement(_CinemaMotifKind.filmStrip, 0.77, 0.92, -0.14, 1.06),
  _MotifPlacement(_CinemaMotifKind.retroTv, 0.92, 0.95, 0.10, 1.02),
];

class _CinemaDotPatternPainter extends CustomPainter {
  const _CinemaDotPatternPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    // 1. Delicate architectural micro-dot grid edge-to-edge (including under nav)
    final dotPaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.11 : 0.15)
      ..style = PaintingStyle.fill;
    final bottomDotPaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.34 : 0.38)
      ..style = PaintingStyle.fill;

    const spacing = 24.0;
    const dotRadius = 1.08;
    const bottomDotRadius = 1.55;
    final bottomBandStart = size.height * 0.87;
    for (double y = spacing * 0.5; y < size.height; y += spacing) {
      final isBottom = y >= bottomBandStart;
      final paint = isBottom ? bottomDotPaint : dotPaint;
      final radius = isBottom ? bottomDotRadius : dotRadius;
      for (double x = spacing * 0.5; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }

    // 2. Minimalist cinema line-art motifs
    final strokePaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.16 : 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final sparklePaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.18 : 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    // Slightly bolder stroke in the bottom nav band so the frosted-glass blur
    // softens them into clearly visible dreamy cinema silhouettes instead of
    // washing thin 1px hairlines away.
    final bottomStrokePaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.38 : 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bottomSparklePaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.40 : 0.44)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    for (final placement in _kMotifPlacements) {
      final isBottomNavBand = placement.yFactor >= 0.87;
      final activeStroke = isBottomNavBand ? bottomStrokePaint : strokePaint;
      final activeSparkle = isBottomNavBand ? bottomSparklePaint : sparklePaint;

      final center = Offset(
        size.width * placement.xFactor,
        size.height * placement.yFactor,
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      if (placement.angleRad != 0) {
        canvas.rotate(placement.angleRad);
      }
      if (placement.scale != 1.0) {
        canvas.scale(placement.scale);
      }

      switch (placement.kind) {
        case _CinemaMotifKind.filmStrip:
          _drawFilmStrip(canvas, activeStroke);
        case _CinemaMotifKind.clapperboard:
          _drawClapperboard(canvas, activeStroke);
        case _CinemaMotifKind.ticket:
          _drawTicket(canvas, activeStroke);
        case _CinemaMotifKind.playFrame:
          _drawPlayFrame(canvas, activeStroke);
        case _CinemaMotifKind.retroTv:
          _drawRetroTv(canvas, activeStroke);
        case _CinemaMotifKind.sparkleLarge:
          _drawSparkle(canvas, activeSparkle, 8.5);
        case _CinemaMotifKind.sparkleSmall:
          _drawSparkle(canvas, activeSparkle, 5.2);
      }
      canvas.restore();
    }
  }

  void _drawFilmStrip(Canvas canvas, Paint paint) {
    const rect = Rect.fromLTWH(-17, -11, 34, 22);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3.5)),
      paint,
    );
    canvas.drawLine(const Offset(-17, -6), const Offset(17, -6), paint);
    canvas.drawLine(const Offset(-17, 6), const Offset(17, 6), paint);
    canvas.drawLine(const Offset(0, -6), const Offset(0, 6), paint);
    for (final x in const [-11.0, -4.0, 4.0, 11.0]) {
      canvas.drawLine(Offset(x, -11), Offset(x, -6), paint);
      canvas.drawLine(Offset(x, 6), Offset(x, 11), paint);
    }
  }

  void _drawClapperboard(Canvas canvas, Paint paint) {
    const body = Rect.fromLTWH(-15, -5, 30, 19);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(3.5)),
      paint,
    );
    canvas.drawLine(const Offset(-10, 2), const Offset(10, 2), paint);
    canvas.drawLine(const Offset(-10, 8), const Offset(2, 8), paint);
    canvas.save();
    canvas.translate(-15, -5);
    canvas.rotate(-0.18);
    const arm = Rect.fromLTWH(0, -6.5, 30, 6.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(arm, const Radius.circular(2.5)),
      paint,
    );
    for (final x in const [7.0, 15.0, 23.0]) {
      canvas.drawLine(Offset(x, -6.5), Offset(x - 3, 0), paint);
    }
    canvas.restore();
  }

  void _drawTicket(Canvas canvas, Paint paint) {
    const w = 16.0;
    const h = 10.5;
    const r = 3.0;
    const nr = 3.2;
    final path = Path()
      ..moveTo(-w + r, -h)
      ..lineTo(w - r, -h)
      ..quadraticBezierTo(w, -h, w, -h + r)
      ..lineTo(w, -nr)
      ..arcToPoint(
        const Offset(w, nr),
        radius: const Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(-w + r, h)
      ..quadraticBezierTo(-w, h, -w, h - r)
      ..lineTo(-w, nr)
      ..arcToPoint(
        const Offset(-w, -nr),
        radius: const Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(-w, -h + r)
      ..quadraticBezierTo(-w, -h, -w + r, -h)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawLine(const Offset(5, -7), const Offset(5, -3), paint);
    canvas.drawLine(const Offset(5, 1), const Offset(5, 5), paint);
    _drawSparkle(canvas, paint, 3.8, center: const Offset(-4.5, 0));
  }

  void _drawPlayFrame(Canvas canvas, Paint paint) {
    const rect = Rect.fromLTWH(-15, -10.5, 30, 21);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      paint,
    );
    final triangle = Path()
      ..moveTo(-3.5, -5.2)
      ..lineTo(6.2, 0)
      ..lineTo(-3.5, 5.2)
      ..close();
    canvas.drawPath(triangle, paint);
  }

  void _drawRetroTv(Canvas canvas, Paint paint) {
    const body = Rect.fromLTWH(-14, -7, 28, 19);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(4.5)),
      paint,
    );
    const screen = Rect.fromLTWH(-10.5, -3.5, 15.5, 12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(screen, const Radius.circular(2)),
      paint,
    );
    canvas.drawCircle(const Offset(9.5, -0.5), 1.6, paint);
    canvas.drawCircle(const Offset(9.5, 5.0), 1.6, paint);
    canvas.drawLine(const Offset(-2, -7), const Offset(-7, -13), paint);
    canvas.drawLine(const Offset(2, -7), const Offset(7, -13), paint);
  }

  void _drawSparkle(
    Canvas canvas,
    Paint paint,
    double radius, {
    Offset center = Offset.zero,
  }) {
    final cx = center.dx;
    final cy = center.dy;
    final path = Path()
      ..moveTo(cx, cy - radius)
      ..quadraticBezierTo(cx, cy, cx + radius, cy)
      ..quadraticBezierTo(cx, cy, cx, cy + radius)
      ..quadraticBezierTo(cx, cy, cx - radius, cy)
      ..quadraticBezierTo(cx, cy, cx, cy - radius)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CinemaDotPatternPainter oldDelegate) {
    return oldDelegate.isDark != isDark;
  }
}

/// Keeps `math` cleanly referenced if we extend motif animations later.
double cinemaPatternAngleDeg(double degrees) => degrees * math.pi / 180.0;
