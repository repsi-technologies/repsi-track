import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Initials avatar with an optional status ring (flame = active).
class RiderAvatar extends StatelessWidget {
  const RiderAvatar({
    super.key,
    required this.name,
    this.size = 44,
    this.ringColor,
    this.badge,
  });

  final String name;
  final double size;
  final Color? ringColor;
  final Widget? badge;

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.characters.take(2).toString().toUpperCase();
    }
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final avatar = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ringColor == null ? 0 : 2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: ringColor == null
            ? null
            : Border.all(color: ringColor!, width: 2),
      ),
      child: CircleAvatar(
        backgroundColor: AppColors.surfaceHigh,
        child: Text(
          _initials,
          style: AppTypography.metricM.copyWith(fontSize: size * 0.46),
        ),
      ),
    );
    if (badge == null) {
      return Semantics(label: name, excludeSemantics: true, child: avatar);
    }
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(right: -2, bottom: -2, child: badge!),
        ],
      ),
    );
  }
}
