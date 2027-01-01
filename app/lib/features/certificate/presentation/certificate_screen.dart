import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../application/certificate_providers.dart';
import '../domain/ride_certificate.dart';
import 'qr_view.dart';

/// Makes, shows and withdraws the certificate of a ride (ADR-038).
class CertificateScreen extends ConsumerStatefulWidget {
  const CertificateScreen({super.key, required this.rideId});
  final String rideId;

  @override
  ConsumerState<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends ConsumerState<CertificateScreen> {
  final _card = GlobalKey();
  bool _showRoute = false;
  bool _busy = false;

  Future<void> _do(Future<void> Function() action) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on CertificateException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('That didn\'t work. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  CertificateController get _controller =>
      ref.read(certificateProvider(widget.rideId).notifier);

  Future<void> _share(RideCertificate c) async {
    final box = _card.currentContext!.findRenderObject()!;
    final picture = await (box as RenderRepaintBoundary).toImage(pixelRatio: 3);
    final png = await picture.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    final name = 'repsi-certificate-${c.code}.png';
    await SharePlus.instance.share(
      ShareParams(
        text: 'Check my ride: ${c.url}',
        files: [
          XFile.fromData(
            png!.buffer.asUint8List(),
            name: name,
            mimeType: 'image/png',
          ),
        ],
        fileNameOverrides: [name],
      ),
    );
  }

  Future<void> _withdraw() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Withdraw the certificate?'),
        content: const Text(
          'Its code and QR code stop working for everyone. A new certificate for this ride gets a new code.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Withdraw',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await _do(_controller.withdraw);
  }

  @override
  Widget build(BuildContext context) {
    final cert = ref.watch(certificateProvider(widget.rideId));
    return Scaffold(
      appBar: AppBar(title: const Text('Certificate')),
      body: SafeArea(
        child: cert.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(
            message: 'Couldn\'t look for a certificate. It needs internet.',
            onRetry: () => ref.invalidate(certificateProvider(widget.rideId)),
          ),
          data: (c) => ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: c == null ? _offer(context) : _made(context, c),
          ),
        ),
      ),
    );
  }

  List<Widget> _offer(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return [
      Text(
        'Proof of this ride that anyone can check by scanning a QR code.',
        style: t.bodyLarge,
      ),
      const SizedBox(height: AppSpacing.lg),
      Text(
        'Our server works out the distance and times from your recorded points, and says how many of them it received while you were riding. People who check it see your name, the date and these numbers.',
        style: t.bodyMedium,
      ),
      const SizedBox(height: AppSpacing.lg),
      SwitchListTile(
        value: _showRoute,
        onChanged: (v) => setState(() => _showRoute = v),
        title: const Text('Show the route'),
        subtitle: const Text(
          'Without your hidden zone at the start and finish.',
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      const InfoRow(
        icon: Icons.info_outline_rounded,
        text: 'It makes a false claim much harder, but it can\'t prove who was on the bike. For an official record, ask the organisation what it accepts.',
      ),
      const SizedBox(height: AppSpacing.xxl),
      PrimaryButton(
        label: 'Make certificate',
        loading: _busy,
        onPressed: () => _do(() => _controller.issue(showRoute: _showRoute)),
      ),
    ];
  }

  List<Widget> _made(BuildContext context, RideCertificate c) => [
    RepaintBoundary(
      key: _card,
      child: CertificateCard(certificate: c),
    ),
    const SizedBox(height: AppSpacing.xxl),
    PrimaryButton(
      label: 'Share',
      loading: _busy,
      onPressed: () => _do(() => _share(c)),
    ),
    const SizedBox(height: AppSpacing.md),
    Row(
      children: [
        Expanded(
          child: SecondaryButton(
            label: 'Copy link',
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: c.url));
              messenger.showSnackBar(
                const SnackBar(content: Text('Link copied')),
              );
            },
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: SecondaryButton(
            label: 'Open it',
            onPressed: () => launchUrl(
              Uri.parse(c.url),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: AppSpacing.sm),
    TextButton(
      onPressed: _busy ? null : _withdraw,
      child: const Text('Withdraw', style: TextStyle(color: AppColors.danger)),
    ),
  ];
}

/// The certificate as it looks in the app and in the shared picture.
class CertificateCard extends StatelessWidget {
  const CertificateCard({super.key, required this.certificate});
  final RideCertificate certificate;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = certificate;
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.bodySmall),
          Text(value, style: t.titleSmall),
        ],
      ),
    );
    String at(DateTime d) =>
        '${Fmt.date(d)} ${d.toLocal().year}, ${Fmt.time(d)}';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.ink,
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset(
            'assets/brand/repsi_logo_white.png',
            height: 22,
            alignment: Alignment.centerLeft,
            semanticLabel: 'REPSI',
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('RIDE CERTIFICATE', style: t.titleMedium),
          Text(c.riderName, style: t.headlineMedium),
          if (c.title != null) Text(c.title!, style: t.bodyMedium),
          const SizedBox(height: AppSpacing.lg),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('${Fmt.km(c.distanceM)} km', style: t.displayLarge),
          ),
          line('Start to finish', Fmt.duration(c.elapsed)),
          line('Started', at(c.startedAt)),
          line('Finished', at(c.endedAt)),
          const SizedBox(height: AppSpacing.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              QrView(data: c.url, size: 132),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Scan to check', style: t.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text('track.repsi.app/c', style: t.bodySmall),
                    const SizedBox(height: AppSpacing.xs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        c.prettyCode,
                        style: t.titleSmall?.copyWith(
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
