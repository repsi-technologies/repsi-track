import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Icon + text status chip. Colour is never the only signal.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: dense ? 8 : 10,
      vertical: dense ? 4 : 6,
    ),
    decoration: BoxDecoration(
      color: AppColors.soft(color),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null)
          Icon(icon, size: dense ? 12 : 14, color: color)
        else
          _Dot(color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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

/// GPS fix quality buckets shown in the status strip.
enum GpsQuality {
  strong('GPS strong', AppColors.success),
  fair('GPS fair', AppColors.warning),
  weak('GPS weak', AppColors.danger),
  none('No GPS', AppColors.textMuted);

  const GpsQuality(this.label, this.color);
  final String label;
  final Color color;

  static GpsQuality fromAccuracy(double? metres) {
    if (metres == null) return none;
    if (metres <= 10) return strong;
    if (metres <= 25) return fair;
    return weak;
  }
}
