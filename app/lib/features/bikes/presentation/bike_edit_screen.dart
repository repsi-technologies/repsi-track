import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../application/bikes_providers.dart';
import '../domain/bike.dart';
import 'bike_art.dart';

/// Adds a bike ([bikeId] null) or changes one.
class BikeEditScreen extends ConsumerStatefulWidget {
  const BikeEditScreen({super.key, this.bikeId});
  final String? bikeId;

  @override
  ConsumerState<BikeEditScreen> createState() => _BikeEditScreenState();
}

class _BikeEditScreenState extends ConsumerState<BikeEditScreen> {
  late final Bike? _existing = ref.read(bikeByIdProvider(widget.bikeId));
  late BikeKind _kind = _existing?.type ?? BikeKind.road;
  late final _brand = TextEditingController(text: _existing?.brand);
  late final _model = TextEditingController(text: _existing?.model);
  late final _nickname = TextEditingController(text: _existing?.nickname);
  late bool _isDefault = _existing?.isDefault ?? false;
  Uint8List? _newPhoto;
  bool _removePhoto = false;
  bool _saving = false;

  @override
  void dispose() {
    _brand.dispose();
    _model.dispose();
    _nickname.dispose();
    super.dispose();
  }

  Uint8List? get _photo =>
      _newPhoto ?? (_removePhoto ? null : _existing?.photo);

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      // Small enough for the phone's database and a quick upload.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _newPhoto = bytes;
        _removePhoto = false;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Couldn\'t open the photo.')),
      );
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final c = ref.read(bikeControllerProvider);
    await c.save(
      Bike(
        id: _existing?.id ?? c.newBikeId(),
        type: _kind,
        brand: _brand.text,
        model: _model.text,
        nickname: _nickname.text,
        isDefault: _isDefault,
      ),
      photo: _newPhoto,
      removePhoto: _removePhoto && _newPhoto == null,
    );
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this bike?'),
        content: const Text(
          'Your rides stay. They just no longer say which bike they were on.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Remove',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(bikeControllerProvider).remove(_existing!.id);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final preview = Bike(
      id: '',
      type: _kind,
      brand: _brand.text,
      model: _model.text,
      nickname: _nickname.text,
      photo: _photo,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? 'Add a bike' : 'Edit bike'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Center(child: BikePicture(bike: preview, width: 260)),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.md,
            children: [
              TextButton.icon(
                onPressed: () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(_photo == null ? 'Add your photo' : 'Change photo'),
              ),
              TextButton.icon(
                onPressed: () => _pickPhoto(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Take one'),
              ),
              if (_photo != null)
                TextButton(
                  onPressed: () => setState(() {
                    _newPhoto = null;
                    _removePhoto = true;
                  }),
                  child: const Text('Use the drawing'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'Type'),
          const SizedBox(height: AppSpacing.sm),
          GridView.count(
            crossAxisCount: MediaQuery.sizeOf(context).width > 560 ? 5 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.05,
            children: [
              for (final k in BikeKind.values)
                _KindTile(
                  kind: k,
                  selected: k == _kind,
                  onTap: () => setState(() => _kind = k),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _field(_brand, 'Brand', 'Giant, Trek, Firefox, Btwin…'),
          _field(_model, 'Model', 'TCR Advanced 2'),
          _field(_nickname, 'Nickname (optional)', 'Blackbird'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _isDefault,
            onChanged: (v) => setState(() => _isDefault = v),
            title: const Text('Default bike'),
            subtitle: const Text('Picked for you when you start a ride'),
          ),
          if (_existing != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Service reminders'),
              subtitle: Text(
                ref.watch(bikeDueProvider(_existing.id)) ??
                    'Chain, brakes, tyres: nothing due',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(Routes.bikeService(_existing.id)),
            ),
          const SizedBox(height: AppSpacing.xxl),
          PrimaryButton(label: 'Save bike', loading: _saving, onPressed: _save),
          if (_existing != null) ...[
            const SizedBox(height: AppSpacing.md),
            TextButton(
              onPressed: _delete,
              child: Text(
                'Remove bike',
                style: t.labelLarge?.copyWith(color: AppColors.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label, String hint) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextField(
      controller: c,
      textCapitalization: TextCapitalization.words,
      inputFormatters: [LengthLimitingTextInputFormatter(Bike.maxText)],
      decoration: InputDecoration(labelText: label, hintText: hint),
      onChanged: (_) => setState(() {}),
    ),
  );
}

class _KindTile extends StatelessWidget {
  const _KindTile({
    required this.kind,
    required this.selected,
    required this.onTap,
  });
  final BikeKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? AppColors.text : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(child: BikeArt(kind: kind, width: 100)),
              ),
              const SizedBox(height: 4),
              Text(
                kind.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
