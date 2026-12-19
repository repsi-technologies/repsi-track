import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Icon + text status tag. The words are always white; only the mark in
/// front carries a colour, and only when something needs attention or is live.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.color = AppColors.text,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surfaceRaised,
      borderRadius: BorderRadius.circular(AppSpacing.radius),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Pulsing dot for "live" indicators.
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.color = AppColors.flame, this.size = 10});
  final Color color;
  final double size;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size * 2.2,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: widget.size * (1 + _c.value * 1.2),
            height: widget.size * (1 + _c.value * 1.2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: 0.4 * (1 - _c.value)),
            ),
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Signal strength as bars, like the phone's own status bar.
class SignalBars extends StatelessWidget {
  const SignalBars({super.key, required this.quality, this.height = 14});
  final GpsQuality quality;
  final double height;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (var i = 1; i <= 3; i++) ...[
        if (i > 1) const SizedBox(width: 2),
        ColoredBox(
          color: i <= quality.bars ? quality.color : AppColors.borderStrong,
          child: SizedBox(width: 4, height: height * (0.25 + 0.25 * i)),
        ),
      ],
    ],
  );
}

/// GPS fix quality buckets shown in the status strip.
enum GpsQuality {
  strong('GPS strong', AppColors.text, 3),
  fair('GPS fair', AppColors.warning, 2),
  weak('GPS weak', AppColors.danger, 1),
  none('No GPS', AppColors.textMuted, 0);

  const GpsQuality(this.label, this.color, this.bars);
  final String label;
  final Color color;
  final int bars;

  static GpsQuality fromAccuracy(double? metres) {
    if (metres == null) return none;
    if (metres <= 10) return strong;
    if (metres <= 25) return fair;
    return weak;
  }
}
