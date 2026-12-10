import 'package:arvore_genealogica/data/tree_repository.dart';
import 'package:arvore_genealogica/main.dart';
import 'package:arvore_genealogica/state/family_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('cria uma árvore, adiciona a primeira pessoa e um filho',
      (tester) async {
    final store = FamilyStore(InMemoryTreeRepository());
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: store, child: const ArvoreApp()),
    );

    expect(find.text('Nenhuma árvore ainda'), findsOneWidget);

    await tester.tap(find.text('Nova árvore'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Família Teste');
    await tester.tap(find.text('Criar'));
    await tester.pumpAndSettle();

    expect(find.text('Árvore vazia'), findsOneWidget);

    await tester.tap(find.text('Adicionar primeira pessoa'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Ana Souza');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Ana Souza'), findsOneWidget);

    await tester.tap(find.text('Ana Souza'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar filho(a)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Bruno Souza');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Bruno Souza'), findsOneWidget);
    final tree = store.trees.single;
    expect(tree.people.length, 2);
    final bruno = tree.people.values.firstWhere((p) => p.name == 'Bruno Souza');
    final ana = tree.people.values.firstWhere((p) => p.name == 'Ana Souza');
    expect(bruno.parentIds, [ana.id]);
  });
}
