import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Rows split by thin lines. Lists sit straight on the page, without a box.
class DividedColumn extends StatelessWidget {
  const DividedColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const Divider(),
        children[i],
      ],
    ],
  );
}

/// Section title with an optional trailing action ("See all").
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.only(left: AppSpacing.md),
            ),
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
      ],
    ),
  );
}

/// A short explanation next to an icon, with an optional action.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.text,
    this.color,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String text;
  final Color? color;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 22, color: color ?? AppColors.textSecondary),
      const SizedBox(width: AppSpacing.lg),
      Expanded(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
        ),
      ),
      if (actionLabel != null)
        TextButton(onPressed: onAction, child: Text(actionLabel!)),
    ],
  );
}

/// A row inside settings-style lists.
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.text;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, size: 24, color: color),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
      ),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing:
          trailing ??
          (onTap != null
              ? const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                )
              : null),
    );
  }
}

/// Something that isn't built yet: shown, clearly off, and impossible to
/// mistake for a working row.
class ComingLaterTile extends StatelessWidget {
  const ComingLaterTile({super.key, required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: false,
    leading: Icon(icon, size: 24, color: AppColors.textDisabled),
    title: Text(title),
    subtitle: const Text('Not available yet'),
  );
}

/// A titled list of [SettingsTile]s.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children, this.title});
  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null) SectionHeader(title: title!),
      DividedColumn(children: children),
    ],
  );
}
