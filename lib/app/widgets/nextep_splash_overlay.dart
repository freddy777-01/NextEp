import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Playful adaptive Light/Dark launch splash featuring Concept A's NextEp logo,
/// `BY FEMAG` badge, and an unhurried Dancing Script handwriting reveal of
/// `"Never miss the next episode"` with a trailing ink sparkle (tap to skip).
class NextEpSplashOverlay extends StatefulWidget {
  const NextEpSplashOverlay({
    required this.child,
    this.enabled = true,
    this.totalDuration = const Duration(milliseconds: 4100),
    this.startDelay = const Duration(milliseconds: 140),
    super.key,
  });

  static const String tagline = 'Never miss the next episode';

  final Widget child;
  final bool enabled;
  final Duration totalDuration;
  final Duration startDelay;

  @override
  State<NextEpSplashOverlay> createState() => _NextEpSplashOverlayState();
}

class _NextEpSplashOverlayState extends State<NextEpSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _startTimer;
  bool _dismissed = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _dismissed = !widget.enabled;
    _controller = AnimationController(
      vsync: this,
      duration: widget.totalDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _dismissed = true);
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_dismissed && !_started) {
      _started = true;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _dismissed = true;
      } else {
        // Wait for first frame so the OS native splash finishes transitioning
        // before our logo bounce & handwriting stroke begin.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _dismissed) return;
          if (widget.startDelay <= Duration.zero) {
            unawaited(_controller.forward());
          } else {
            _startTimer = Timer(widget.startDelay, () {
              if (mounted && !_dismissed) {
                unawaited(_controller.forward());
              }
            });
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _skip() {
    if (_dismissed) return;
    _startTimer?.cancel();
    _controller.stop();
    setState(() => _dismissed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return widget.child;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final accentColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final mutedColor =
        isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final pillColor = isDark
        ? AppColors.darkPrimaryContainer
        : AppColors.lightPrimaryContainer;
    final logoAsset = isDark
        ? 'assets/branding/nextep_logo_play_next.png'
        : 'assets/branding/nextep_logo_play_next_light.png';

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _skip,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;

                // 0.00 -> 0.24 (~980ms): Playful elastic logo bounce + gentle tilt wiggle
                final logoT = (t / 0.24).clamp(0.0, 1.0);
                final logoScale = Curves.elasticOut.transform(logoT);
                final logoOpacity = (t / 0.08).clamp(0.0, 1.0);
                final logoTilt =
                    math.sin(logoT * math.pi * 2.0) * (1.0 - logoT) * 0.13;

                // Dual expanding Misty Seafoam halo ripples
                final ripple1T = ((t - 0.05) / 0.28).clamp(0.0, 1.0);
                final ripple1Scale =
                    0.82 + Curves.easeOutCubic.transform(ripple1T) * 0.78;
                final ripple1Alpha =
                    (1.0 - Curves.easeInQuad.transform(ripple1T)) * 0.32;

                final ripple2T = ((t - 0.13) / 0.28).clamp(0.0, 1.0);
                final ripple2Scale =
                    0.84 + Curves.easeOutCubic.transform(ripple2T) * 0.92;
                final ripple2Alpha =
                    (1.0 - Curves.easeInQuad.transform(ripple2T)) * 0.20;

                // 0.17 -> 0.33 (~660ms): Wordmark & BY FEMAG pill glide in
                final brandT = ((t - 0.17) / 0.16).clamp(0.0, 1.0);
                final brandCurve = Curves.easeOutBack.transform(brandT);
                final brandOpacity = Curves.easeOut.transform(brandT);

                // 0.29 -> 0.73 (~1.80s): Unhurried, smooth Dancing Script handwriting reveal
                final writeT = ((t - 0.29) / 0.44).clamp(0.0, 1.0);
                final writeProgress = Curves.easeInOutSine.transform(writeT);

                // 0.71 -> 0.83 (~490ms): Playful finishing star pop at end of sentence
                final sparkleT = ((t - 0.71) / 0.12).clamp(0.0, 1.0);
                final sparkleScale = sparkleT <= 0.0
                    ? 0.0
                    : Curves.elasticOut.transform(sparkleT);

                // 0.73 -> 0.90 (~700ms): Calm admiring hold before dissolving
                // 0.90 -> 1.00 (~410ms): Smooth exit dissolve with gentle zoom
                final exitT = ((t - 0.90) / 0.10).clamp(0.0, 1.0);
                final exitOpacity = 1.0 - Curves.easeInCubic.transform(exitT);
                final exitScale =
                    1.0 + Curves.easeInCubic.transform(exitT) * 0.04;

                return Opacity(
                  opacity: exitOpacity,
                  child: ColoredBox(
                    color: bgColor,
                    child: Transform.scale(
                      scale: exitScale,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Animated Concept A logo + dual halo ripples
                              SizedBox(
                                width: 160,
                                height: 160,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (ripple1T > 0 && ripple1T < 1)
                                      Transform.scale(
                                        scale: ripple1Scale,
                                        child: Container(
                                          width: 112,
                                          height: 112,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: accentColor.withValues(
                                                alpha: ripple1Alpha,
                                              ),
                                              width: 3,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (ripple2T > 0 && ripple2T < 1)
                                      Transform.scale(
                                        scale: ripple2Scale,
                                        child: Container(
                                          width: 112,
                                          height: 112,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: accentColor.withValues(
                                                alpha: ripple2Alpha,
                                              ),
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    Opacity(
                                      opacity: logoOpacity,
                                      child: Transform.rotate(
                                        angle: logoTilt,
                                        child: Transform.scale(
                                          scale: logoScale,
                                          child: Container(
                                            width: 110,
                                            height: 110,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(28),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: accentColor.withValues(
                                                    alpha: isDark ? 0.25 : 0.22,
                                                  ),
                                                  blurRadius: 28,
                                                  offset: const Offset(0, 12),
                                                ),
                                              ],
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: Image.asset(
                                              logoAsset,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  ColoredBox(
                                                color: pillColor,
                                                child: Icon(
                                                  Icons.play_arrow_rounded,
                                                  size: 56,
                                                  color: accentColor,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              // NextEp wordmark + BY FEMAG badge
                              Opacity(
                                opacity: brandOpacity,
                                child: Transform.translate(
                                  offset: Offset(0, (1.0 - brandCurve) * 16),
                                  child: Column(
                                    children: [
                                      Text(
                                        'NextEp',
                                        style: theme.textTheme.headlineMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.6,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: pillColor,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'BY FEMAG',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: accentColor,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 30),
                              // Smooth Dancing Script handwriting reveal
                              _HandwritingTagline(
                                text: NextEpSplashOverlay.tagline,
                                progress: writeProgress,
                                sparkleScale: sparkleScale,
                                inkColor: textColor,
                                accentColor: accentColor,
                              ),
                              const SizedBox(height: 40),
                              Opacity(
                                opacity: (brandOpacity * 0.65).clamp(0.0, 1.0),
                                child: Text(
                                  'Tap anywhere to continue',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: mutedColor,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _HandwritingTagline extends StatelessWidget {
  const _HandwritingTagline({
    required this.text,
    required this.progress,
    required this.sparkleScale,
    required this.inkColor,
    required this.accentColor,
  });

  final String text;
  final double progress;
  final double sparkleScale;
  final Color inkColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      fontFamily: 'NextEpScript',
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: inkColor,
      letterSpacing: 0.4,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: textStyle),
          textDirection: Directionality.of(context),
          maxLines: 1,
        )..layout(maxWidth: constraints.maxWidth);

        final textWidth = painter.width;
        final textHeight = painter.height;
        final isWriting = progress > 0.01 && progress < 0.99;

        // Animated nib position follows the feathered handwriting ink front
        final nibX = (textWidth * progress).clamp(0.0, textWidth);
        final nibBobY = textHeight * 0.56 +
            math.sin(progress * math.pi * 18.0) * 3.8;

        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: textWidth + 26,
            height: textHeight + 16,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Progressive soft-feathered ink mask across Dancing Script text
                Positioned(
                  left: 0,
                  top: 4,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) {
                      final edge = (progress * 1.08).clamp(0.0, 1.08);
                      final featherStart = (edge - 0.08).clamp(0.0, 1.0);
                      final featherEnd = edge.clamp(0.0, 1.0);
                      return LinearGradient(
                        begin: const Alignment(-1.0, -0.15),
                        end: const Alignment(1.0, 0.15),
                        colors: const [
                          Colors.white,
                          Colors.white,
                          Colors.transparent,
                        ],
                        stops: [
                          0.0,
                          featherStart,
                          featherEnd,
                        ],
                      ).createShader(bounds);
                    },
                    child: Text(
                      text,
                      maxLines: 1,
                      softWrap: false,
                      style: textStyle,
                    ),
                  ),
                ),
                // Flowing ink pen-tip glow gliding along the cursive stroke
                if (isWriting)
                  Positioned(
                    left: nibX - 7,
                    top: nibBobY - 7,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accentColor,
                        boxShadow: [
                          BoxShadow(
                            color: accentColor.withValues(alpha: 0.78),
                            blurRadius: 13,
                            spreadRadius: 2.5,
                          ),
                        ],
                      ),
                    ),
                  ),
                // Subtle playful star pop once the handwriting finishes
                if (sparkleScale > 0.01)
                  Positioned(
                    left: textWidth + 4,
                    top: 2,
                    child: Transform.scale(
                      scale: sparkleScale,
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 22,
                        color: accentColor,
                      ),
                    ),
                  ),
                // Soft hand-drawn flourish underline trailing beneath the script
                if (progress > 0.10)
                  Positioned(
                    left: 6,
                    bottom: 0,
                    child: CustomPaint(
                      size: Size(textWidth - 12, 9),
                      painter: _FlourishUnderlinePainter(
                        progress: ((progress - 0.10) / 0.90).clamp(0.0, 1.0),
                        color: accentColor.withValues(alpha: 0.58),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FlourishUnderlinePainter extends CustomPainter {
  const _FlourishUnderlinePainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || size.width <= 0) return;

    final fullPath = Path()
      ..moveTo(0, size.height * 0.75)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.15,
        size.width * 0.68,
        size.height * 0.55,
      )
      ..quadraticBezierTo(
        size.width * 0.86,
        size.height * 0.78,
        size.width,
        size.height * 0.35,
      );

    final metrics = fullPath.computeMetrics();
    final extracted = Path();
    for (final metric in metrics) {
      extracted.addPath(
        metric.extractPath(0, metric.length * progress),
        Offset.zero,
      );
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawPath(extracted, paint);
  }

  @override
  bool shouldRepaint(covariant _FlourishUnderlinePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
