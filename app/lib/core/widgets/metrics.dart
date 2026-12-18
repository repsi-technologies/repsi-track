import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum MetricSize { small, medium, large }

/// A number with its unit, and its name underneath.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.size = MetricSize.medium,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? unit;
  final MetricSize size;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = switch (size) {
      MetricSize.small => AppTypography.metricM,
      MetricSize.medium => AppTypography.metricL,
      MetricSize.large => AppTypography.metricXL,
    }.copyWith(color: valueColor);
    final unitSize = switch (size) {
      MetricSize.small => 20.0,
      MetricSize.medium => 26.0,
      MetricSize.large => 36.0,
    };
    return Semantics(
      label: '$label $value ${unit ?? ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: style),
                if (unit != null) ...[
                  SizedBox(width: size == MetricSize.large ? 10 : 4),
                  Text(
                    unit!,
                    style: AppTypography.metricM.copyWith(
                      fontSize: unitSize,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: size == MetricSize.large ? AppSpacing.md : 4),
          Text(
            label,
            style: AppTypography.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Evenly spaced metrics on one line.
class MetricRow extends StatelessWidget {
  const MetricRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpacing.lg),
        Expanded(child: children[i]),
      ],
    ],
  );
}

/// Distances per day or month. The current one is flame.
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
    final small = Theme.of(context).textTheme.labelSmall;
    return Semantics(
      label: [
        for (var i = 0; i < values.length; i++)
          '${labels[i]} ${values[i].toStringAsFixed(1)} km',
      ].join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: FractionallySizedBox(
                        alignment: Alignment.bottomCenter,
                        // A day without a ride still shows a thin base line.
                        heightFactor: max == 0
                            ? 0.02
                            : (values[i] / max).clamp(0.02, 1.0),
                        child: ColoredBox(
                          color: i == highlightIndex
                              ? AppColors.flame
                              : AppColors.surfaceHigh,
                          child: const SizedBox(width: double.infinity),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      labels[i],
                      style: i == highlightIndex
                          ? small?.copyWith(
                              color: AppColors.text,
                              fontWeight: FontWeight.w600,
                            )
                          : small,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
