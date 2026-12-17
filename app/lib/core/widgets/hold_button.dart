import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Press-and-hold to confirm (SOS, finish ride). Prevents accidental taps
/// from a bumpy handlebar mount. Progress ring fills while held.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.icon = Icons.sos_rounded,
    this.color = AppColors.danger,
    this.size = 140,
    this.holdDuration = const Duration(seconds: 2),
    this.caption = 'Hold for 2 seconds',
  });

  final String label;
  final VoidCallback onConfirmed;
  final IconData icon;
  final Color color;
  final double size;
  final Duration holdDuration;
  final String caption;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.holdDuration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) {
            HapticFeedback.heavyImpact();
            widget.onConfirmed();
            _c.reset();
          }
        });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _start() {
    HapticFeedback.selectionClick();
    _c.forward();
  }

  void _cancel() {
    if (_c.status != AnimationStatus.completed) _c.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: '${widget.label}. ${widget.caption}',
          onTap: widget.onConfirmed, // screen-reader users activate directly
          excludeSemantics: true,
          child: GestureDetector(
            onTapDown: (_) => _start(),
            onTapUp: (_) => _cancel(),
            onTapCancel: _cancel,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => SizedBox.square(
                dimension: widget.size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.soft(widget.color),
                      ),
                    ),
                    SizedBox.square(
                      dimension: widget.size - 6,
                      child: CircularProgressIndicator(
                        value: _c.value,
                        strokeWidth: 5,
                        color: widget.color,
                        backgroundColor: Colors.transparent,
                      ),
                    ),
                    Transform.scale(
                      scale: 1 - _c.value * 0.06,
                      child: Container(
                        width: widget.size * 0.72,
                        height: widget.size * 0.72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.color,
                          boxShadow: [
                            BoxShadow(
                              color: widget.color.withValues(alpha: 0.4),
                              blurRadius: 24,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              widget.icon,
                              color: Colors.white,
                              size: widget.size * 0.24,
                            ),
                            Text(
                              widget.label,
                              style: const TextStyle(
                                fontFamily: AppTypography.family,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(widget.caption, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
