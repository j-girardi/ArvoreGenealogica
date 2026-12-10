import 'package:arvore_genealogica/data/tree_repository.dart';
import 'package:arvore_genealogica/export/exporter.dart';
import 'package:arvore_genealogica/layout/tree_layout.dart';
import 'package:arvore_genealogica/models/person.dart';
import 'package:arvore_genealogica/state/family_store.dart';
import 'package:arvore_genealogica/widgets/tree_canvas.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('gera PNG da árvore inteira e um PDF', (tester) async {
    final store = FamilyStore(InMemoryTreeRepository());
    final tree = store.createTree('Família Teste');
    final a = store.addPerson(
        tree.id, Person(id: 'a', name: 'Ana', gender: Gender.female));
    final b = store.addSpouse(
        tree.id, a.id, Person(id: 'b', name: 'Beto', gender: Gender.male));
    for (var i = 0; i < 4; i++) {
      store.addChild(tree.id, a.id, Person(id: 'c$i', name: 'Filho $i'),
          otherParentId: b.id);
    }
    final layout = computeLayout(tree);
    final key = GlobalKey();

    // Tela pequena com zoom: a imagem tem que sair no tamanho da árvore toda.
    tester.view.physicalSize = const Size(300, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: InteractiveViewer(
        constrained: false,
        transformationController: TransformationController(
            Matrix4.diagonal3Values(2, 2, 1)),
        child: RepaintBoundary(
          key: key,
          child: TreeCanvas(tree: tree, layout: layout),
        ),
      ),
    ));

    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final png = (await tester.runAsync(() => TreeExporter.capturePng(boundary)))!;
    expect(png.sublist(1, 4), 'PNG'.codeUnits);

    final pdf = (await tester.runAsync(() => TreeExporter.buildPdf(png, tree.name)))!;
    expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');

    // Apóstrofo curvo, travessão e emoji vêm do teclado do celular e não
    // existem na fonte padrão do PDF: não podem fazer a exportação falhar.
    const fancy = 'Família D’Ávila – “ramo” 🌳';
    final pdf2 = (await tester.runAsync(() => TreeExporter.buildPdf(png, fancy)))!;
    expect(String.fromCharCodes(pdf2.sublist(0, 5)), '%PDF-');
    expect(TreeExporter.pdfSafeText(fancy), 'Família D\'Ávila - "ramo"');

    expect(TreeExporter.fileName('Família Silva!', 'png'), 'Família_Silva.png');
  });
}
