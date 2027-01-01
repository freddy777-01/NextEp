import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/updates/whats_new_catalog.dart';

/// Displays the playful, animated cinema-ticket "What's New" modal for
/// [release].
///
/// Works cleanly in both Light and Dark themes and respects
/// `MediaQuery.disableAnimations`.
Future<void> showWhatsNewModal(
  BuildContext context, {
  required WhatsNewRelease release,
  String? installedVersion,
}) {
  final displayVersion =
      (installedVersion != null && installedVersion.trim().isNotEmpty)
          ? normalizeWhatsNewVersion(installedVersion)
          : normalizeWhatsNewVersion(release.version);

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss What\'s New',
    barrierColor: Colors.black.withValues(alpha: 0.62),
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: WhatsNewModalCard(
              release: release,
              displayVersion: displayVersion,
              onClose: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final reducedMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reducedMotion) {
        return FadeTransition(opacity: animation, child: child);
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.86, end: 1.0).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Playful cinema-ticket shaped card with sculpted side notches, wavy Misty
/// Seafoam hero header, floating animated emoji badge, and staggered feature
/// highlights.
class WhatsNewModalCard extends StatefulWidget {
  const WhatsNewModalCard({
    required this.release,
    required this.displayVersion,
    required this.onClose,
    super.key,
  });

  final WhatsNewRelease release;
  final String displayVersion;
  final VoidCallback onClose;

  @override
  State<WhatsNewModalCard> createState() => _WhatsNewModalCardState();
}

class _WhatsNewModalCardState extends State<WhatsNewModalCard>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _staggerController;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reducedMotion) {
      _ambientController.stop();
      _staggerController.value = 1.0;
    } else {
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
      if (!_staggerController.isAnimating && _staggerController.value == 0) {
        _staggerController.forward();
      }
    }
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _staggerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    final cardSurface = isDark
        ? colors.surfaceContainer
        : colors.surfaceContainerLowest;
    const notchY = 148.0;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          // Main cinema-ticket silhouette with sculpted side notches
          Padding(
            padding: const EdgeInsets.only(top: 34),
            child: PhysicalShape(
              clipper: const _TicketCardClipper(
                cornerRadius: 28,
                notchRadius: 13,
                notchY: notchY,
              ),
              color: cardSurface,
              elevation: isDark ? 10 : 14,
              shadowColor: colors.primary.withValues(alpha: isDark ? 0.28 : 0.22),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.78,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Wavy Misty Seafoam playful header
                    SizedBox(
                      height: notchY,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AnimatedBuilder(
                            animation: _ambientController,
                            builder: (context, _) => CustomPaint(
                              painter: _SeafoamWaveHeaderPainter(
                                progress: reducedMotion
                                    ? 0.25
                                    : _ambientController.value,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          // Close button tucked cleanly top-right
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                              tooltip: 'Close',
                              onPressed: widget.onClose,
                              style: IconButton.styleFrom(
                                backgroundColor:
                                    Colors.black.withValues(alpha: 0.14),
                                foregroundColor: isDark
                                    ? const Color(0xFFEEF5F5)
                                    : const Color(0xFF142A27),
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ),
                          // Header title + playful tilted version sticker
                          Padding(
                            padding: const EdgeInsets.fromLTRB(22, 46, 22, 14),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Transform.rotate(
                                  angle: -0.045,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF172726)
                                          : Colors.white.withValues(alpha: 0.92),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: colors.primary
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Text(
                                      'WHAT\'S NEW • v${widget.displayVersion}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.lightPrimary,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.release.headline,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? const Color(0xFFF3FAFA)
                                        : const Color(0xFF132624),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.release.subtitle,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: isDark
                                        ? const Color(0xFFC5DCDA)
                                        : const Color(0xFF2B4B47),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Dashed cinema-ticket perforation divider across notches
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: CustomPaint(
                        size: const Size(double.infinity, 1),
                        painter: _DashedLinePainter(
                          color: colors.outlineVariant.withValues(alpha: 0.7),
                        ),
                      ),
                    ),

                    // Scrollable staggered feature highlights
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                        child: Column(
                          children: [
                            for (var i = 0;
                                i < widget.release.items.length;
                                i++)
                              _AnimatedHighlightTile(
                                item: widget.release.items[i],
                                index: i,
                                total: widget.release.items.length,
                                controller: _staggerController,
                                reducedMotion: reducedMotion,
                              ),
                          ],
                        ),
                      ),
                    ),

                    // Playful pill CTA button
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            widget.onClose();
                          },
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Awesome, let\'s explore! 🚀',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Floating animated hero emoji medallion popping out above the card
          Positioned(
            top: 0,
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (context, child) {
                final wave = reducedMotion
                    ? 0.0
                    : math.sin(_ambientController.value * 2 * math.pi);
                final tilt = reducedMotion ? 0.0 : wave * 0.07;
                final bob = reducedMotion ? 0.0 : wave * 3.5;
                return Transform.translate(
                  offset: Offset(0, bob),
                  child: Transform.rotate(angle: tilt, child: child),
                );
              },
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [AppColors.darkPrimary, Color(0xFF4F8E87)]
                        : const [AppColors.lightPrimary, Color(0xFF5FA69E)],
                  ),
                  border: Border.all(
                    color: cardSurface,
                    width: 4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  widget.release.heroEmoji,
                  style: const TextStyle(fontSize: 32),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedHighlightTile extends StatelessWidget {
  const _AnimatedHighlightTile({
    required this.item,
    required this.index,
    required this.total,
    required this.controller,
    required this.reducedMotion,
  });

  final WhatsNewItem item;
  final int index;
  final int total;
  final AnimationController controller;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final start = (index * 0.14).clamp(0.0, 0.6);
    final end = (start + 0.45).clamp(0.0, 1.0);
    final animation = CurvedAnimation(
      parent: controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    final badgeBg = isDark
        ? colors.primaryContainer.withValues(alpha: 0.55)
        : colors.primaryContainer.withValues(alpha: 0.72);

    final tile = Padding(
      padding: EdgeInsets.only(bottom: index == total - 1 ? 6 : 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.38 : 0.45,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                item.emoji,
                style: const TextStyle(fontSize: 21),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (reducedMotion) return tile;

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 14),
            child: child,
          ),
        );
      },
      child: tile,
    );
  }
}

/// Sculpted cinema-ticket silhouette with smooth rounded corners and playful
/// semicircular cutouts on the left and right edges.
class _TicketCardClipper extends CustomClipper<Path> {
  const _TicketCardClipper({
    required this.cornerRadius,
    required this.notchRadius,
    required this.notchY,
  });

  final double cornerRadius;
  final double notchRadius;
  final double notchY;

  @override
  Path getClip(Size size) {
    final r = math.min(cornerRadius, size.shortestSide / 2);
    final nr = notchRadius;
    final minY = r + nr + 4;
    final maxY = size.height - r - nr - 4;
    if (maxY <= minY) {
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r)),
        );
    }
    final ny = notchY.clamp(minY, maxY);

    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, ny - nr)
      ..arcToPoint(
        Offset(size.width, ny + nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(size.width, size.height - r)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width - r,
        size.height,
      )
      ..lineTo(r, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - r)
      ..lineTo(0, ny + nr)
      ..arcToPoint(
        Offset(0, ny - nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();

    return path;
  }

  @override
  bool shouldReclip(covariant _TicketCardClipper oldClipper) {
    return oldClipper.cornerRadius != cornerRadius ||
        oldClipper.notchRadius != notchRadius ||
        oldClipper.notchY != notchY;
  }
}

/// Paints a playful Misty Seafoam gradient header with animated floating
/// bubbles, gentle waves, and twinkling 4-point sparkles.
class _SeafoamWaveHeaderPainter extends CustomPainter {
  const _SeafoamWaveHeaderPainter({
    required this.progress,
    required this.isDark,
  });

  final double progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF1E3C39), Color(0xFF2B5651), Color(0xFF1B2E2C)]
            : const [Color(0xFFCDE9E5), Color(0xFF9ED5CE), Color(0xFFDFF1EE)],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Soft organic seafoam wave along bottom of header
    final phase = progress * 2 * math.pi;
    final wavePath = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 12) {
      final y = size.height -
          16 +
          math.sin((x / size.width) * 2 * math.pi + phase) * 5;
      wavePath.lineTo(x, y);
    }
    wavePath
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = (isDark ? AppColors.darkPrimary : Colors.white)
            .withValues(alpha: isDark ? 0.14 : 0.35),
    );

    // Floating translucent bubbles
    final bubblePaint = Paint()
      ..color = (isDark ? AppColors.darkPrimary : Colors.white)
          .withValues(alpha: isDark ? 0.14 : 0.32);
    final bob1 = math.sin(phase) * 5;
    final bob2 = math.cos(phase) * 4;
    canvas.drawCircle(Offset(size.width * 0.14, 34 + bob1), 22, bubblePaint);
    canvas.drawCircle(Offset(size.width * 0.86, 44 + bob2), 28, bubblePaint);
    canvas.drawCircle(
      Offset(size.width * 0.28, size.height - 26 - bob2),
      12,
      bubblePaint,
    );

    // Twinkling 4-point sparkles
    final sparkleColor = isDark
        ? const Color(0xFFBCE8E2)
        : const Color(0xFF2F6F67);
    _drawSparkle(
      canvas,
      Offset(size.width * 0.18, 66 + bob2 * 0.5),
      7 + math.sin(phase) * 1.6,
      sparkleColor.withValues(alpha: 0.55 + 0.25 * math.sin(phase)),
    );
    _drawSparkle(
      canvas,
      Offset(size.width * 0.81, 78 - bob1 * 0.5),
      6 + math.cos(phase) * 1.4,
      sparkleColor.withValues(alpha: 0.5 + 0.25 * math.cos(phase)),
    );
    _drawSparkle(
      canvas,
      Offset(size.width * 0.69, 28 + bob1 * 0.4),
      5 + math.sin(phase + 1.2) * 1.2,
      sparkleColor.withValues(alpha: 0.45 + 0.25 * math.sin(phase + 1.2)),
    );
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SeafoamWaveHeaderPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.isDark != isDark;
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    const dashWidth = 6.0;
    const dashGap = 5.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + dashWidth, size.width), size.height / 2),
        paint,
      );
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
