import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../models/person.dart';
import '../state/family_store.dart';
import '../widgets/person_card.dart';

/// Formulário de cadastro ou edição. Devolve uma [Person] com os dados (sem
/// vínculos) via Navigator.pop, ou null se a pessoa cancelar.
class PersonFormScreen extends StatefulWidget {
  const PersonFormScreen({
    super.key,
    required this.title,
    this.initial,
    this.suggestedGender = Gender.other,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Person? initial;
  final Gender suggestedGender;

  static Future<Person?> open(
    BuildContext context, {
    required String title,
    String? subtitle,
    Person? initial,
    Gender suggestedGender = Gender.other,
  }) =>
      Navigator.of(context).push<Person>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PersonFormScreen(
          title: title,
          subtitle: subtitle,
          initial: initial,
          suggestedGender: suggestedGender,
        ),
      ));

  @override
  State<PersonFormScreen> createState() => _PersonFormScreenState();
}

class _PersonFormScreenState extends State<PersonFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _birth;
  late final TextEditingController _death;
  late final TextEditingController _birthPlace;
  late final TextEditingController _notes;
  late Gender _gender;
  Uint8List? _photo;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    _name = TextEditingController(text: p?.name ?? '');
    _birth = TextEditingController(text: p?.birth ?? '');
    _death = TextEditingController(text: p?.death ?? '');
    _birthPlace = TextEditingController(text: p?.birthPlace ?? '');
    _notes = TextEditingController(text: p?.notes ?? '');
    _gender = p?.gender ?? widget.suggestedGender;
    _photo = p?.photo;
  }

  @override
  void dispose() {
    for (final c in [_name, _birth, _death, _birthPlace, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Person get _draft => Person(
        id: widget.initial?.id ?? FamilyStore.newId(),
        name: _name.text.trim(),
        gender: _gender,
        birth: _birth.text.trim(),
        death: _death.text.trim(),
        birthPlace: _birthPlace.text.trim(),
        notes: _notes.text.trim(),
        photo: _photo,
      );

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() => _photo = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir a foto: $e')),
      );
    }
  }

  void _photoMenu() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Escolher da galeria'),
              onTap: () {
                Navigator.pop(ctx);
                _pickPhoto(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tirar foto'),
              onTap: () {
                Navigator.pop(ctx);
                _pickPhoto(ImageSource.camera);
              },
            ),
            if (_photo != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remover foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _photo = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_draft);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(onPressed: _save, child: const Text('Salvar')),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            if (widget.subtitle != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  widget.subtitle!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            Center(
              child: GestureDetector(
                onTap: _photoMenu,
                child: Stack(
                  children: [
                    ListenableBuilder(
                      listenable: _name,
                      builder: (_, _) => PersonAvatar(person: _draft, radius: 48),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        child: Icon(
                          Icons.camera_alt,
                          size: 16,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              autofocus: widget.initial == null,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nome completo',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
            ),
            const SizedBox(height: 16),
            SegmentedButton<Gender>(
              showSelectedIcon: false,
              segments: [
                for (final g in Gender.values)
                  ButtonSegment(value: g, label: Text(g.label)),
              ],
              selected: {_gender},
              onSelectionChanged: (s) => setState(() => _gender = s.first),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _birth,
                    decoration: const InputDecoration(
                      labelText: 'Nascimento',
                      hintText: 'ex.: 1950',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _death,
                    decoration: const InputDecoration(
                      labelText: 'Falecimento',
                      hintText: 'ex.: 12/03/2010',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _birthPlace,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Local de nascimento',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Observações',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
