import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'buttons.dart';
import 'photos.dart';

/// Centered spinner with optional caption.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(strokeWidth: 2.6),
        ),
        if (message != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(message!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}

/// Empty state: what this place is for, and the next thing to do.
///
/// On its own page it fills the space, with the [photo] edge to edge above
/// the text. Set [compact] inside a list that already has its own content.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.photo,
    this.compact = false,
  });

  /// Cycling photo, see [RidePhotos].
  final String? photo;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: compact ? t.headlineSmall : t.displaySmall),
        const SizedBox(height: AppSpacing.md),
        Text(message, style: t.bodyMedium),
        if (actionLabel != null) ...[
          const SizedBox(height: AppSpacing.xxl),
          PrimaryButton(label: actionLabel!, onPressed: onAction),
        ],
      ],
    );
    if (compact) return words;
    return LayoutBuilder(
      builder: (context, c) {
        final photoH = photo == null ? 0.0 : c.maxHeight * 0.55;
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: photo == null
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (photoH > 0)
                  SizedBox(
                    height: photoH,
                    child: PhotoBackdrop(asset: photo!),
                  ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.page),
                      child: SizedBox(width: double.infinity, child: words),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Error with retry.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.page),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Check your connection, then try again.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: AppSpacing.xl),
            SecondaryButton(label: 'Try again', onPressed: onRetry),
          ],
        ],
      ),
    ),
  );
}

/// Marks screens that show sample data in dev builds.
class PreviewBanner extends StatelessWidget {
  const PreviewBanner({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surfaceRaised,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Text(message, style: Theme.of(context).textTheme.labelSmall),
    ),
  );
}
