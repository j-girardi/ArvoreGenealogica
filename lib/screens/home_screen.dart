import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/backup.dart';
import '../models/family_tree.dart';
import '../state/family_store.dart';
import '../widgets/dialogs.dart';
import 'tree_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final name = await showNameDialog(context, title: 'Nova árvore', confirmLabel: 'Criar');
    if (name == null || !context.mounted) return;
    final tree = context.read<FamilyStore>().createTree(name);
    _open(context, tree);
  }

  void _open(BuildContext context, FamilyTree tree) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TreeScreen(treeId: tree.id)),
    );
  }

  Future<void> _rename(BuildContext context, FamilyTree tree) async {
    final name = await showNameDialog(context, title: 'Renomear árvore', initial: tree.name);
    if (name == null || !context.mounted) return;
    context.read<FamilyStore>().renameTree(tree.id, name);
  }

  Future<void> _delete(BuildContext context, FamilyTree tree) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Excluir árvore?',
      message:
          '"${tree.name}" e as ${tree.people.length} pessoas dela serão apagadas deste aparelho. Isso não pode ser desfeito.',
    );
    if (ok && context.mounted) context.read<FamilyStore>().deleteTree(tree.id);
  }

  Future<void> _exportBackup(BuildContext context) async {
    final trees = context.read<FamilyStore>().trees;
    if (trees.isEmpty) {
      _message(context, 'Ainda não há árvores para salvar.');
      return;
    }
    final name = TreeBackup.fileName(DateTime.now());
    final bytes = utf8.encode(TreeBackup.encode(trees));
    try {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/json', name: name)],
        fileNameOverrides: [name],
        subject: 'Backup das árvores genealógicas',
      ));
    } catch (e) {
      if (context.mounted) _message(context, 'Não foi possível exportar: $e');
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final store = context.read<FamilyStore>();
    final List<FamilyTree> imported;
    try {
      final file = await FilePicker.pickFile(dialogTitle: 'Escolha o arquivo de backup');
      if (file == null) return;
      imported = TreeBackup.decode(utf8.decode(await file.readAsBytes(), allowMalformed: true));
    } on FormatException catch (e) {
      if (context.mounted) _message(context, e.message);
      return;
    } catch (e) {
      if (context.mounted) _message(context, 'Não foi possível ler o arquivo: $e');
      return;
    }
    if (!context.mounted) return;
    if (imported.isEmpty) {
      _message(context, 'O backup não tem nenhuma árvore.');
      return;
    }

    final replaced = imported.where((t) => store.tree(t.id) != null).toList();
    final people = imported.fold<int>(0, (n, t) => n + t.people.length);
    final buffer = StringBuffer(
        '${imported.length} ${imported.length == 1 ? 'árvore' : 'árvores'} com $people ${people == 1 ? 'pessoa' : 'pessoas'}.');
    if (replaced.isNotEmpty) {
      buffer.write('\n\nSerão substituídas pela versão do backup, perdendo o que mudou depois dele: ');
      buffer.write(replaced.map((t) => '"${store.tree(t.id)!.name}"').join(', '));
      buffer.write('.');
    }
    final ok = await showConfirmDialog(
      context,
      title: 'Importar backup?',
      message: buffer.toString(),
      confirmLabel: 'Importar',
      destructive: replaced.isNotEmpty,
    );
    if (!ok || !context.mounted) return;
    await store.importTrees(imported);
    if (context.mounted) _message(context, 'Backup importado.');
  }

  static void _message(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final trees = context.watch<FamilyStore>().trees;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minhas árvores'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Backup',
            onSelected: (v) =>
                v == 'export' ? _exportBackup(context) : _importBackup(context),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'export',
                child: ListTile(
                  leading: Icon(Icons.upload_file),
                  title: Text('Exportar backup'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'import',
                child: ListTile(
                  leading: Icon(Icons.download),
                  title: Text('Importar backup'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: const Text('Nova árvore'),
      ),
      body: trees.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.account_tree_outlined, size: 80, color: scheme.primary),
                    const SizedBox(height: 16),
                    Text('Nenhuma árvore ainda',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      'Crie uma árvore e comece cadastrando você ou um parente.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
              itemCount: trees.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final t = trees[i];
                final count = t.people.length;
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                    leading: CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      child: Icon(Icons.account_tree, color: scheme.onPrimaryContainer),
                    ),
                    title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '$count ${count == 1 ? 'pessoa' : 'pessoas'} · atualizada em ${_date(t.updatedAt)}',
                    ),
                    onTap: () => _open(context, t),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => v == 'rename' ? _rename(context, t) : _delete(context, t),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Renomear')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir')),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
