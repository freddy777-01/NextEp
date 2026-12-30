import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Smooth diagonal Misty Seafoam & Pebble Gray shimmer box for loading states.
class NextEpShimmerBox extends StatefulWidget {
  const NextEpShimmerBox({
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    super.key,
  });

  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  @override
  State<NextEpShimmerBox> createState() => _NextEpShimmerBoxState();
}

class _NextEpShimmerBoxState extends State<NextEpShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disable) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? AppColors.darkSurfaceHigh
        : AppColors.lightPrimaryContainer.withValues(alpha: 0.72);
    final highlightColor = isDark
        ? AppColors.darkPrimary.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.82);

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final slide = _controller.value * 2.6 - 1.3;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(slide - 0.8, -0.35),
                end: Alignment(slide + 0.8, 0.35),
                colors: [
                  baseColor,
                  highlightColor,
                  baseColor,
                ],
                stops: const [0.15, 0.5, 0.85],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Network image that shows a Misty Seafoam shimmer while loading and enters
/// with a playful elastic bounce + fade-in once ready.
class NextEpBouncingImage extends StatefulWidget {
  const NextEpBouncingImage({
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth,
    this.borderRadius = BorderRadius.zero,
    this.bounceWhenCached = true,
    this.initialDelay = Duration.zero,
    this.fallbackIcon = Icons.movie_outlined,
    super.key,
  });

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final BorderRadius borderRadius;

  /// When true (ideal for Detail hero/poster/cast), plays a snappy bounce pop
  /// even when the image hits Flutter's in-memory cache immediately.
  final bool bounceWhenCached;
  final Duration initialDelay;
  final IconData fallbackIcon;

  @override
  State<NextEpBouncingImage> createState() => _NextEpBouncingImageState();
}

class _NextEpBouncingImageState extends State<NextEpBouncingImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _revealController;
  Timer? _delayTimer;
  bool _hasRevealed = false;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant NextEpBouncingImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _delayTimer?.cancel();
      _hasRevealed = false;
      _revealController.reset();
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _revealController.dispose();
    super.dispose();
  }

  void _triggerReveal({required bool wasSync}) {
    if (_hasRevealed) return;
    _hasRevealed = true;

    final disable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disable || (wasSync && !widget.bounceWhenCached)) {
      _revealController.value = 1.0;
      return;
    }

    _revealController.duration = wasSync
        ? const Duration(milliseconds: 340)
        : const Duration(milliseconds: 440);

    if (widget.initialDelay > Duration.zero) {
      _delayTimer = Timer(widget.initialDelay, () {
        if (mounted) {
          unawaited(_revealController.forward(from: 0.0));
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_revealController.forward(from: 0.0));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Image.network(
          widget.url,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          cacheWidth: widget.cacheWidth,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            final ready = wasSynchronouslyLoaded || frame != null;
            if (!ready) {
              return NextEpShimmerBox(
                width: widget.width ?? double.infinity,
                height: widget.height ?? double.infinity,
                borderRadius: widget.borderRadius,
              );
            }

            _triggerReveal(wasSync: wasSynchronouslyLoaded);

            return Stack(
              fit: StackFit.passthrough,
              children: [
                AnimatedBuilder(
                  animation: _revealController,
                  builder: (context, _) {
                    if (_revealController.value >= 0.99) {
                      return const SizedBox.shrink();
                    }
                    return Positioned.fill(
                      child: Opacity(
                        opacity: (1.0 - _revealController.value).clamp(0.0, 1.0),
                        child: NextEpShimmerBox(
                          borderRadius: widget.borderRadius,
                        ),
                      ),
                    );
                  },
                ),
                AnimatedBuilder(
                  animation: _revealController,
                  builder: (context, imageChild) {
                    final t = _revealController.value;
                    final scale = 0.89 + Curves.easeOutBack.transform(t) * 0.11;
                    final opacity =
                        Curves.easeOutCubic.transform((t * 1.45).clamp(0.0, 1.0));
                    return Opacity(
                      opacity: opacity,
                      child: Transform.scale(
                        scale: scale,
                        child: imageChild,
                      ),
                    );
                  },
                  child: child,
                ),
              ],
            );
          },
          errorBuilder: (_, _, _) => ColoredBox(
            color: colors.primaryContainer.withValues(alpha: 0.45),
            child: Center(
              child: Icon(
                widget.fallbackIcon,
                color: colors.onSurfaceVariant,
                size: 30,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-page shimmer skeleton mirroring [MediaDetailScreen]'s exact layout
/// while metadata is loading.
class MediaDetailShimmerSkeleton extends StatelessWidget {
  const MediaDetailShimmerSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 36),
      children: const [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: NextEpShimmerBox(borderRadius: BorderRadius.zero),
        ),
        Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NextEpShimmerBox(
                    width: 96,
                    height: 144,
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  NextEpShimmerBox(height: 24, width: 170),
                                  SizedBox(height: 8),
                                  NextEpShimmerBox(height: 16, width: 120),
                                ],
                              ),
                            ),
                            SizedBox(width: 10),
                            NextEpShimmerBox(
                              width: 40,
                              height: 40,
                              borderRadius:
                                  BorderRadius.all(Radius.circular(20)),
                            ),
                          ],
                        ),
                        SizedBox(height: 14),
                        NextEpShimmerBox(
                          height: 28,
                          width: 136,
                          borderRadius: BorderRadius.all(Radius.circular(999)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16),
              Row(
                children: [
                  NextEpShimmerBox(height: 30, width: 76),
                  SizedBox(width: 8),
                  NextEpShimmerBox(height: 30, width: 88),
                  SizedBox(width: 8),
                  NextEpShimmerBox(height: 30, width: 72),
                ],
              ),
              SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: NextEpShimmerBox(height: 42)),
                  SizedBox(width: 10),
                  Expanded(child: NextEpShimmerBox(height: 42)),
                ],
              ),
              SizedBox(height: 22),
              NextEpShimmerBox(height: 18, width: 92),
              SizedBox(height: 10),
              NextEpShimmerBox(height: 14, width: double.infinity),
              SizedBox(height: 8),
              NextEpShimmerBox(height: 14, width: double.infinity),
              SizedBox(height: 8),
              NextEpShimmerBox(height: 14, width: 220),
              SizedBox(height: 24),
              NextEpShimmerBox(height: 18, width: 76),
              SizedBox(height: 10),
              NextEpShimmerBox(
                height: 132,
                width: double.infinity,
                borderRadius: BorderRadius.all(Radius.circular(16)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Compact shimmer rows used inside expanded TV seasons while episodes load.
class SeasonEpisodesShimmerSkeleton extends StatelessWidget {
  const SeasonEpisodesShimmerSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            const Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NextEpShimmerBox(height: 14, width: 190),
                      SizedBox(height: 6),
                      NextEpShimmerBox(height: 11, width: 90),
                    ],
                  ),
                ),
                SizedBox(width: 12),
                NextEpShimmerBox(
                  width: 22,
                  height: 22,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
