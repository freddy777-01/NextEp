import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../celebrations/celebration_sound_service.dart';
import '../theme/app_colors.dart';

/// Displays a playful TV Time-inspired burst of stars, wavy streamers, diamonds,
/// confetti bars, and dots floating across the screen without blocking touches.
abstract final class CelebrationOverlay {
  static void show(
    BuildContext context, {
    CelebrationIntensity intensity = CelebrationIntensity.standard,
  }) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return;
    }

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ConfettiBurstWidget(
        intensity: intensity,
        onComplete: () {
          if (entry.mounted) {
            entry.remove();
          }
        },
      ),
    );
    overlay.insert(entry);
  }
}

enum _ParticleShape { star, ribbon, diamond, rect, dot }

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.shape,
    required this.color,
    required this.originXFrac,
    required this.originYFrac,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.size,
    required this.rotation,
    required this.spinSpeed,
    required this.flipSpeed,
    required this.wigglePhase,
    required this.delay,
  });

  final _ParticleShape shape;
  final Color color;
  final double originXFrac;
  final double originYFrac;
  final double vx;
  final double vy;
  final double gravity;
  final double size;
  final double rotation;
  final double spinSpeed;
  final double flipSpeed;
  final double wigglePhase;
  final double delay;
}

class _ConfettiBurstWidget extends StatefulWidget {
  const _ConfettiBurstWidget({
    required this.intensity,
    required this.onComplete,
  });

  final CelebrationIntensity intensity;
  final VoidCallback onComplete;

  @override
  State<_ConfettiBurstWidget> createState() => _ConfettiBurstWidgetState();
}

class _ConfettiBurstWidgetState extends State<_ConfettiBurstWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<_ConfettiParticle> _particles;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    final duration = widget.intensity == CelebrationIntensity.grand
        ? const Duration(milliseconds: 2150)
        : const Duration(milliseconds: 1700);
    _controller = AnimationController(vsync: this, duration: duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      _particles = _generateParticles(widget.intensity, isDark: isDark);
      unawaited(_controller.forward());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static List<_ConfettiParticle> _generateParticles(
    CelebrationIntensity intensity, {
    required bool isDark,
  }) {
    final rng = math.Random();
    final isGrand = intensity == CelebrationIntensity.grand;
    final count = isGrand ? 76 : 48;

    // Festive TV Time-inspired tangerine/gold/peach pops harmonized with Misty Seafoam.
    final palette = <Color>[
      const Color(0xFFF27438), // warm tangerine
      const Color(0xFFFF5A36), // bright coral ribbon
      const Color(0xFFF5B762), // celebratory amber gold
      const Color(0xFFF9C9A9), // soft peach
      AppColors.darkPrimary, // Misty Seafoam
      AppColors.lightPrimary, // Deep Seafoam
      isDark ? const Color(0xFFEEF5F5) : const Color(0xFF3A261E), // contrast pop
    ];

    final particles = <_ConfettiParticle>[];
    for (var i = 0; i < count; i++) {
      // Weighted distribution matching stars, wavy ribbons, diamonds, bars, and dots
      final roll = rng.nextDouble();
      final _ParticleShape shape;
      if (roll < 0.24) {
        shape = _ParticleShape.star;
      } else if (roll < 0.40) {
        shape = _ParticleShape.ribbon;
      } else if (roll < 0.58) {
        shape = _ParticleShape.diamond;
      } else if (roll < 0.78) {
        shape = _ParticleShape.rect;
      } else {
        shape = _ParticleShape.dot;
      }

      // Grand burst fires from dual origins + center; standard bursts from upper-middle
      final double originX;
      final double originY;
      if (isGrand && i % 3 == 0) {
        originX = 0.22 + rng.nextDouble() * 0.1;
        originY = 0.42 + rng.nextDouble() * 0.08;
      } else if (isGrand && i % 3 == 1) {
        originX = 0.68 + rng.nextDouble() * 0.1;
        originY = 0.42 + rng.nextDouble() * 0.08;
      } else {
        originX = 0.44 + rng.nextDouble() * 0.12;
        originY = 0.38 + rng.nextDouble() * 0.10;
      }

      // Radial explosive angle biased upward & outward
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 1.45;
      final speed = (isGrand ? 280.0 : 230.0) + rng.nextDouble() * 340.0;
      final vx = math.cos(angle) * speed;
      final vy = math.sin(angle) * speed - (isGrand ? 95.0 : 65.0);

      particles.add(
        _ConfettiParticle(
          shape: shape,
          color: palette[rng.nextInt(palette.length)],
          originXFrac: originX,
          originYFrac: originY,
          vx: vx,
          vy: vy,
          gravity: 460.0 + rng.nextDouble() * 240.0,
          size: shape == _ParticleShape.ribbon
              ? 24.0 + rng.nextDouble() * 22.0
              : 5.5 + rng.nextDouble() * 7.5,
          rotation: rng.nextDouble() * math.pi * 2,
          spinSpeed: (rng.nextDouble() - 0.5) * 9.0,
          flipSpeed: 3.5 + rng.nextDouble() * 5.0,
          wigglePhase: rng.nextDouble() * math.pi * 2,
          delay: isGrand ? rng.nextDouble() * 0.14 : rng.nextDouble() * 0.06,
        ),
      );
    }

    return particles;
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              size: Size.infinite,
              painter: _ConfettiPainter(
                particles: _particles,
                progress: _controller.value,
                durationSec:
                    _controller.duration!.inMilliseconds / 1000.0,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.particles,
    required this.progress,
    required this.durationSec,
  });

  final List<_ConfettiParticle> particles;
  final double progress;
  final double durationSec;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final rawT = ((progress - p.delay) / (1.0 - p.delay)).clamp(0.0, 1.0);
      if (rawT <= 0.0) continue;

      final tSec = rawT * durationSec;
      // Exponential air drag so the burst explodes fast then drifts gracefully
      const drag = 1.65;
      final dragFactor = (1.0 - math.exp(-drag * tSec)) / drag;

      final x = p.originXFrac * size.width +
          p.vx * dragFactor +
          math.sin(tSec * 4.5 + p.wigglePhase) * 8.0 * rawT;
      final y = p.originYFrac * size.height +
          p.vy * dragFactor +
          0.5 * p.gravity * tSec * tSec * 0.55;

      // Smooth fade in briefly and gentle fade out during final 30%
      final fadeIn = (rawT / 0.07).clamp(0.0, 1.0);
      final fadeOut = rawT > 0.68
          ? (1.0 - (rawT - 0.68) / 0.32).clamp(0.0, 1.0)
          : 1.0;
      final alpha = (fadeIn * fadeOut).clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;

      final paint = Paint()
        ..color = p.color.withValues(alpha: alpha)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotation + p.spinSpeed * tSec);

      switch (p.shape) {
        case _ParticleShape.star:
          final scaleX = 0.55 + 0.45 * math.cos(tSec * p.flipSpeed).abs();
          canvas.scale(scaleX, 1.0);
          _drawFivePointStar(canvas, p.size * 0.85, paint);

        case _ParticleShape.ribbon:
          final strokePaint = Paint()
            ..color = p.color.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round
            ..isAntiAlias = true;
          _drawWavyRibbon(
            canvas,
            length: p.size,
            phase: p.wigglePhase + tSec * 8.0,
            paint: strokePaint,
          );

        case _ParticleShape.diamond:
          final flip = math.cos(tSec * p.flipSpeed);
          canvas.scale(1.0, flip.abs().clamp(0.25, 1.0));
          final r = p.size * 0.65;
          final path = Path()
            ..moveTo(0, -r)
            ..lineTo(r * 0.85, 0)
            ..lineTo(0, r)
            ..lineTo(-r * 0.85, 0)
            ..close();
          canvas.drawPath(path, paint);

        case _ParticleShape.rect:
          final flip = math.cos(tSec * p.flipSpeed);
          canvas.scale(1.0, flip.abs().clamp(0.22, 1.0));
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 0.55,
                height: p.size * 1.15,
              ),
              const Radius.circular(1.5),
            ),
            paint,
          );

        case _ParticleShape.dot:
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 0.82,
              height: p.size * 0.64,
            ),
            paint,
          );
      }

      canvas.restore();
    }
  }

  void _drawFivePointStar(Canvas canvas, double outerRadius, Paint paint) {
    final innerRadius = outerRadius * 0.44;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? outerRadius : innerRadius;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final px = math.cos(angle) * radius;
      final py = math.sin(angle) * radius;
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawWavyRibbon(
    Canvas canvas, {
    required double length,
    required double phase,
    required Paint paint,
  }) {
    final path = Path();
    const steps = 10;
    final half = length / 2;
    for (var i = 0; i <= steps; i++) {
      final frac = i / steps;
      final y = -half + frac * length;
      final x = math.sin(frac * math.pi * 2.4 + phase) * 5.2;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
