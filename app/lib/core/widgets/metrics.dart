import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum MetricSize { small, medium, large }

/// Label + value + unit, the basic building block of every ride stat.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.size = MetricSize.medium,
    this.icon,
    this.align = CrossAxisAlignment.start,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? unit;
  final MetricSize size;
  final IconData? icon;
  final CrossAxisAlignment align;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = switch (size) {
      MetricSize.small => AppTypography.metricM,
      MetricSize.medium => AppTypography.metricL,
      MetricSize.large => AppTypography.metricXL,
    }.copyWith(color: valueColor);
    final unitStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
      fontSize: size == MetricSize.large ? 18 : 13,
      color: AppColors.textSecondary,
    );
    return Semantics(
      label: '$label $value ${unit ?? ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: align,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: AppColors.flameBright),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  style: AppTypography.overline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: style),
                if (unit != null) ...[
                  const SizedBox(width: 4),
                  Text(unit!, style: unitStyle),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Evenly spaced metrics separated by hairlines (used in cards and sheets).
class MetricRow extends StatelessWidget {
  const MetricRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const VerticalDivider(width: 24, color: AppColors.border),
          Expanded(child: children[i]),
        ],
      ],
    ),
  );
}

/// Simple bar chart for weekly/monthly distances. Highlight bar in flame.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    this.highlightIndex,
    this.height = 140,
  });
  final List<double> values;
  final List<String> labels;
  final int? highlightIndex;
  final double height;

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: max == 0 ? 0 : values[i] / max,
                        ),
                        duration: Duration(milliseconds: 500 + i * 60),
                        curve: Curves.easeOutCubic,
                        builder: (context, f, _) => FractionallySizedBox(
                          heightFactor: f.clamp(0.02, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              gradient: i == highlightIndex
                                  ? const LinearGradient(
                                      colors: AppColors.energyGradient,
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                    )
                                  : null,
                              color: i == highlightIndex
                                  ? null
                                  : AppColors.surfaceHigh,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      labels[i],
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
