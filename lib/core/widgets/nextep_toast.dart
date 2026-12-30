import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Displays animated, auto-dismissing Misty Seafoam floating toast notifications
/// with smooth slide/fade/scale enter & exit transitions and optional Undo action.
abstract final class NextEpToast {
  static OverlayEntry? _activeEntry;
  static VoidCallback? _activeDismiss;

  static void show(
    BuildContext context, {
    required String message,
    IconData icon = Icons.check_circle_rounded,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),
    double bottomOffset = 92,
  }) {
    // Immediately replace any existing toast without stacking.
    _activeEntry?.remove();
    _activeEntry = null;
    _activeDismiss = null;

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _AnimatedToastOverlay(
        message: message,
        icon: icon,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
        bottomOffset: bottomOffset,
        onRegisterDismiss: (dismissFn) {
          if (_activeEntry == entry) {
            _activeDismiss = dismissFn;
          }
        },
        onRemoved: () {
          if (_activeEntry == entry) {
            _activeEntry = null;
            _activeDismiss = null;
          }
          if (entry.mounted) {
            entry.remove();
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }

  /// Smoothly dismisses the currently visible toast, if any.
  static void dismiss() {
    _activeDismiss?.call();
  }
}

class _AnimatedToastOverlay extends StatefulWidget {
  const _AnimatedToastOverlay({
    required this.message,
    required this.icon,
    required this.duration,
    required this.bottomOffset,
    required this.onRegisterDismiss,
    required this.onRemoved,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final double bottomOffset;
  final ValueChanged<VoidCallback> onRegisterDismiss;
  final VoidCallback onRemoved;

  @override
  State<_AnimatedToastOverlay> createState() => _AnimatedToastOverlayState();
}

class _AnimatedToastOverlayState extends State<_AnimatedToastOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _visibilityController;
  late final AnimationController _progressController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _scaleAnimation;

  Timer? _autoDismissTimer;
  bool _isDismissing = false;
  bool _actionTriggered = false;

  @override
  void initState() {
    super.initState();
    _visibilityController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 220),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _visibilityController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.45),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _visibilityController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _scaleAnimation = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _visibilityController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );

    widget.onRegisterDismiss(_dismiss);

    unawaited(_visibilityController.forward());
    unawaited(_progressController.reverse());
    _autoDismissTimer = Timer(widget.duration, _dismiss);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _visibilityController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;
    _autoDismissTimer?.cancel();
    await _visibilityController.reverse();
    widget.onRemoved();
  }

  void _handleAction() {
    if (_actionTriggered) return;
    _actionTriggered = true;
    widget.onAction?.call();
    unawaited(_dismiss());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bgColor =
        isDark ? AppColors.darkPrimaryContainer : AppColors.lightText;
    final borderColor =
        isDark ? AppColors.darkOutline : const Color(0xFF2D3C3A);

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottomInset + widget.bottomOffset,
      child: SafeArea(
        top: false,
        bottom: false,
        child: SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Dismissible(
                key: ValueKey('${widget.message}_${widget.hashCode}'),
                direction: DismissDirection.down,
                onDismissed: (_) {
                  _autoDismissTimer?.cancel();
                  widget.onRemoved();
                },
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x3D0B1110),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                          child: Row(
                            children: [
                              Icon(
                                widget.icon,
                                size: 20,
                                color: AppColors.darkPrimary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  widget.message,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: AppColors.darkText,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (widget.actionLabel != null &&
                                  widget.onAction != null) ...[
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: _handleAction,
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.darkPrimary,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(0, 32),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    widget.actionLabel!,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _progressController,
                          builder: (context, _) {
                            return LinearProgressIndicator(
                              value: _progressController.value,
                              minHeight: 2.5,
                              backgroundColor: Colors.transparent,
                              valueColor: const AlwaysStoppedAnimation(
                                AppColors.darkPrimary,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
