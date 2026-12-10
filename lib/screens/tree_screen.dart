import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../export/exporter.dart';
import '../layout/tree_layout.dart';
import '../models/family_tree.dart';
import '../models/person.dart';
import '../state/family_store.dart';
import '../widgets/dialogs.dart';
import '../widgets/person_card.dart';
import '../widgets/tree_canvas.dart';
import 'person_form.dart';

class TreeScreen extends StatefulWidget {
  const TreeScreen({super.key, required this.treeId});

  final String treeId;

  @override
  State<TreeScreen> createState() => _TreeScreenState();
}

class _TreeScreenState extends State<TreeScreen> {
  final _transform = TransformationController();
  final _boundaryKey = GlobalKey();
  Size _viewport = Size.zero;
  String? _selectedId;
  bool _fitted = false;
  bool _exporting = false;

  TreeLayout? _layout;
  DateTime? _layoutStamp;
  int _layoutCount = -1;

  FamilyStore get _store => context.read<FamilyStore>();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  TreeLayout _layoutFor(FamilyTree tree) {
    if (_layout == null ||
        _layoutStamp != tree.updatedAt ||
        _layoutCount != tree.people.length) {
      _layout = computeLayout(tree);
      _layoutStamp = tree.updatedAt;
      _layoutCount = tree.people.length;
    }
    return _layout!;
  }

  // ---------- Zoom ----------

  void _fit() {
    final layout = _layout;
    if (layout == null || _viewport.isEmpty) return;
    final size = layout.size;
    final scale = math
        .min(_viewport.width / size.width, _viewport.height / size.height)
        .clamp(0.15, 1.0);
    final dx = (_viewport.width - size.width * scale) / 2;
    final dy = math.max(0.0, (_viewport.height - size.height * scale) / 2);
    _transform.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(dx, dy, 0);
  }

  /// Traz uma pessoa para o centro da tela mantendo o zoom atual.
  void _focus(String personId) {
    final layout = _layout;
    if (layout == null || !layout.positions.containsKey(personId)) return;
    final scale = _transform.value.getMaxScaleOnAxis();
    final center = layout.cardRect(personId).center;
    _transform.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(
        _viewport.width / 2 - center.dx * scale,
        _viewport.height / 2 - center.dy * scale,
        0,
      );
  }

  void _focusAfterBuild(String personId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus(personId);
    });
  }

  // ---------- Ações ----------

  void _showError(Object e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
  }

  Future<void> _addStandalone(FamilyTree tree) async {
    final p = await PersonFormScreen.open(
      context,
      title: tree.people.isEmpty ? 'Primeira pessoa' : 'Nova pessoa',
      subtitle: tree.people.isEmpty
          ? 'Comece por você ou por qualquer parente. Depois é só tocar no cartão para adicionar pais, filhos e cônjuges.'
          : 'Pessoa sem vínculo. Para ligar a alguém, toque no cartão dessa pessoa.',
    );
    if (p == null || !mounted) return;
    _store.addPerson(tree.id, p);
    if (tree.people.length == 1) {
      _fitted = false;
    } else {
      _focusAfterBuild(p.id);
    }
  }

  Future<void> _edit(FamilyTree tree, Person person) async {
    final edited = await PersonFormScreen.open(context, title: 'Editar', initial: person);
    if (edited == null || !mounted) return;
    _store.updatePerson(tree.id, edited);
  }

  Gender _opposite(Gender g) => switch (g) {
        Gender.male => Gender.female,
        Gender.female => Gender.male,
        Gender.other => Gender.other,
      };

  Future<void> _addParent(FamilyTree tree, Person child) async {
    final existing = child.parentIds.map((id) => tree[id]).whereType<Person>();
    final suggested =
        existing.isEmpty ? Gender.male : _opposite(existing.first.gender);
    final p = await PersonFormScreen.open(
      context,
      title: 'Adicionar pai/mãe',
      subtitle: existing.isEmpty
          ? 'Pai ou mãe de ${child.name}'
          : 'Pai ou mãe de ${child.name}. A pessoa ficará ligada como cônjuge de ${existing.first.name}.',
      suggestedGender: suggested,
    );
    if (p == null || !mounted) return;
    try {
      _store.addParent(tree.id, child.id, p);
      _focusAfterBuild(p.id);
    } on RelationError catch (e) {
      _showError(e);
    }
  }

  Future<void> _addChild(FamilyTree tree, Person parent) async {
    final spouses = parent.spouseIds.map((id) => tree[id]).whereType<Person>().toList();
    String? otherId;
    if (spouses.length == 1) {
      otherId = spouses.first.id;
    } else if (spouses.length > 1) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text('Filho(a) de ${parent.name} com:'),
          children: [
            for (final s in spouses)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, s.id),
                child: Row(children: [
                  PersonAvatar(person: s, radius: 16),
                  const SizedBox(width: 12),
                  Expanded(child: Text(s.name)),
                ]),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Outra pessoa / não informado'),
              ),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      otherId = choice.isEmpty ? null : choice;
    }
    final other = otherId == null ? null : tree[otherId];
    final p = await PersonFormScreen.open(
      context,
      title: 'Adicionar filho(a)',
      subtitle: other == null
          ? 'Filho(a) de ${parent.name}'
          : 'Filho(a) de ${parent.name} e ${other.name}',
    );
    if (p == null || !mounted) return;
    try {
      _store.addChild(tree.id, parent.id, p, otherParentId: otherId);
      _focusAfterBuild(p.id);
    } on RelationError catch (e) {
      _showError(e);
    }
  }

  Future<void> _addSpouse(FamilyTree tree, Person person) async {
    final p = await PersonFormScreen.open(
      context,
      title: 'Adicionar cônjuge',
      subtitle: 'Cônjuge ou companheiro(a) de ${person.name}',
      suggestedGender: _opposite(person.gender),
    );
    if (p == null || !mounted) return;
    try {
      _store.addSpouse(tree.id, person.id, p);
      _focusAfterBuild(p.id);
    } on RelationError catch (e) {
      _showError(e);
    }
  }

  Future<void> _delete(FamilyTree tree, Person person) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Excluir ${person.name}?',
      message:
          'A pessoa e os vínculos dela serão removidos. Os parentes continuam na árvore.',
    );
    if (ok && mounted) _store.deletePerson(tree.id, person.id);
  }

  Future<void> _personMenu(FamilyTree tree, String personId) async {
    final person = tree[personId];
    if (person == null) return;
    setState(() => _selectedId = personId);
    final canAddParent = person.parentIds.length < 2;
    final isRoot = tree.effectiveRootId == personId;

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: PersonAvatar(person: person),
                title: Text(person.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text([
                  if (person.lifeSpan.isNotEmpty) person.lifeSpan,
                  if (person.birthPlace.isNotEmpty) person.birthPlace,
                ].join(' · ')),
              ),
              if (person.notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(person.notes,
                        maxLines: 4, overflow: TextOverflow.ellipsis),
                  ),
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Editar dados'),
                onTap: () => Navigator.pop(ctx, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.north),
                title: const Text('Adicionar pai/mãe'),
                subtitle: canAddParent ? null : const Text('Já tem pai e mãe cadastrados'),
                enabled: canAddParent,
                onTap: () => Navigator.pop(ctx, 'parent'),
              ),
              ListTile(
                leading: const Icon(Icons.favorite_outline),
                title: const Text('Adicionar cônjuge'),
                onTap: () => Navigator.pop(ctx, 'spouse'),
              ),
              ListTile(
                leading: const Icon(Icons.south),
                title: const Text('Adicionar filho(a)'),
                onTap: () => Navigator.pop(ctx, 'child'),
              ),
              if (!isRoot)
                ListTile(
                  leading: const Icon(Icons.star_outline),
                  title: const Text('Organizar a árvore a partir desta pessoa'),
                  onTap: () => Navigator.pop(ctx, 'root'),
                ),
              ListTile(
                leading: Icon(Icons.delete_outline,
                    color: Theme.of(ctx).colorScheme.error),
                title: Text('Excluir',
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _selectedId = null);
    switch (action) {
      case 'edit':
        await _edit(tree, person);
      case 'parent':
        await _addParent(tree, person);
      case 'spouse':
        await _addSpouse(tree, person);
      case 'child':
        await _addChild(tree, person);
      case 'root':
        _store.setRoot(tree.id, person.id);
        _fitted = false;
      case 'delete':
        await _delete(tree, person);
    }
  }

  Future<void> _renameTree(FamilyTree tree) async {
    final name = await showNameDialog(context, title: 'Renomear árvore', initial: tree.name);
    if (name != null && mounted) _store.renameTree(tree.id, name);
  }

  Future<void> _export(FamilyTree tree, {required bool pdf}) async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _selectedId = null;
    });
    try {
      for (final p in tree.people.values) {
        if (p.photo != null) await precacheImage(MemoryImage(p.photo!), context);
      }
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final png = await TreeExporter.capturePng(boundary);
      if (pdf) {
        await TreeExporter.sharePdf(png, tree.name);
      } else {
        await TreeExporter.sharePng(png, tree.name);
      }
    } catch (e) {
      if (mounted) _showError('Não foi possível exportar: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  // ---------- Tela ----------

  @override
  Widget build(BuildContext context) {
    final tree = context.watch<FamilyStore>().tree(widget.treeId);
    if (tree == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Árvore não encontrada.')),
      );
    }
    final layout = _layoutFor(tree);
    final empty = tree.people.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(tree.name),
        actions: [
          if (!empty)
            IconButton(
              tooltip: 'Ver árvore inteira',
              icon: const Icon(Icons.fit_screen_outlined),
              onPressed: _fit,
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'png':
                  _export(tree, pdf: false);
                case 'pdf':
                  _export(tree, pdf: true);
                case 'rename':
                  _renameTree(tree);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'png',
                enabled: !empty,
                child: const ListTile(
                  leading: Icon(Icons.image_outlined),
                  title: Text('Exportar imagem'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !empty,
                child: const ListTile(
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Exportar PDF'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'rename',
                child: ListTile(
                  leading: Icon(Icons.drive_file_rename_outline),
                  title: Text('Renomear árvore'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: empty
          ? null
          : FloatingActionButton(
              tooltip: 'Adicionar pessoa sem vínculo',
              onPressed: () => _addStandalone(tree),
              child: const Icon(Icons.person_add_alt_1),
            ),
      body: empty
          ? _EmptyTree(onAdd: () => _addStandalone(tree))
          : Stack(
              children: [
                LayoutBuilder(builder: (context, constraints) {
                  _viewport = constraints.biggest;
                  if (!_fitted) {
                    _fitted = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _fit();
                    });
                  }
                  return ColoredBox(
                    color: const Color(0xFFECEAE4),
                    child: InteractiveViewer(
                      transformationController: _transform,
                      constrained: false,
                      boundaryMargin: const EdgeInsets.all(double.infinity),
                      minScale: 0.1,
                      maxScale: 3,
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: TreeCanvas(
                          tree: tree,
                          layout: layout,
                          selectedId: _selectedId,
                          onTapPerson: (id) => _personMenu(tree, id),
                        ),
                      ),
                    ),
                  );
                }),
                if (_exporting)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0x55000000),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _EmptyTree extends StatelessWidget {
  const _EmptyTree({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_add_alt_1_outlined, size: 72, color: scheme.primary),
            const SizedBox(height: 16),
            Text('Árvore vazia', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Adicione a primeira pessoa. Depois toque no cartão dela para incluir pais, cônjuge e filhos.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar primeira pessoa'),
            ),
          ],
        ),
      ),
    );
  }
}
