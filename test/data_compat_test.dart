import 'dart:convert';
import 'dart:typed_data';

import 'package:arvore_genealogica/data/backup.dart';
import 'package:arvore_genealogica/data/tree_repository.dart';
import 'package:arvore_genealogica/models/family_tree.dart';
import 'package:arvore_genealogica/models/person.dart';
import 'package:arvore_genealogica/state/family_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Um registro exatamente como a versão 1.0.0+1 (o primeiro APK instalado)
/// grava no Hive. Toda versão nova do app precisa continuar lendo isto, senão
/// a atualização perde a árvore que já está no celular.
/// NÃO altere este texto: se o formato mudar, adicione um teste novo.
const v1StoredTree = '''
{"id":"t1","name":"Família Silva","rootId":"p1","updatedAt":"2026-12-09T20:15:00.000",
"people":[
 {"id":"p1","name":"João Silva","gender":"male","birth":"12/03/1950","death":"",
  "birthPlace":"Recife","notes":"avô","photo":"iVBORw0KGgo=","parentIds":[],"spouseIds":["p2"]},
 {"id":"p2","name":"Maria Souza","gender":"female","birth":"1952","death":"2020",
  "birthPlace":"","notes":"","parentIds":[],"spouseIds":["p1"]},
 {"id":"p3","name":"Ana Silva","gender":"female","birth":"","death":"",
  "birthPlace":"","notes":"","parentIds":["p1","p2"],"spouseIds":[]}
]}''';

void expectV1Tree(FamilyTree t) {
  expect(t.id, 't1');
  expect(t.name, 'Família Silva');
  expect(t.rootId, 'p1');
  expect(t.updatedAt, DateTime(2026, 12, 9, 20, 15));
  expect(t.people.keys, ['p1', 'p2', 'p3']);
  final joao = t['p1']!;
  expect(joao.gender, Gender.male);
  expect(joao.birth, '12/03/1950');
  expect(joao.birthPlace, 'Recife');
  expect(joao.notes, 'avô');
  expect(joao.photo, base64Decode('iVBORw0KGgo='));
  expect(joao.spouseIds, ['p2']);
  expect(t['p2']!.lifeSpan, '1952 – 2020');
  expect(t['p3']!.parentIds, ['p1', 'p2']);
}

void main() {
  group('dados da versão 1.0.0+1', () {
    test('a árvore gravada no aparelho continua abrindo', () async {
      final repo = InMemoryTreeRepository()..data['t1'] = v1StoredTree;
      final store = FamilyStore(repo);
      await store.load();
      expectV1Tree(store.tree('t1')!);
    });

    test('continua editável e é gravada sem perder nada', () async {
      final repo = InMemoryTreeRepository()..data['t1'] = v1StoredTree;
      final store = FamilyStore(repo);
      await store.load();
      store.addChild('t1', 'p1',
          Person(id: 'p4', name: 'Pedro Silva'), otherParentId: 'p2');

      final reloaded = FamilyStore(repo);
      await reloaded.load();
      final t = reloaded.tree('t1')!;
      expect(t.people.length, 4);
      expect(t['p4']!.parentIds, ['p1', 'p2']);
      expect(t['p1']!.photo, base64Decode('iVBORw0KGgo='));
    });
  });

  group('backup', () {
    FamilyTree sample() => FamilyTree(
          id: 'a',
          name: 'Árvore A',
          rootId: 'x',
          updatedAt: DateTime(2026, 1, 2, 3, 4),
          people: {
            'x': Person(
              id: 'x',
              name: 'Xavier',
              gender: Gender.male,
              photo: Uint8List.fromList([1, 2, 3]),
              spouseIds: ['y'],
            ),
            'y': Person(id: 'y', name: 'Yara', gender: Gender.female, spouseIds: ['x']),
          },
        );

    test('exportar e importar devolve os mesmos dados, com foto', () {
      final text = TreeBackup.encode([sample()]);
      final trees = TreeBackup.decode(text);
      expect(trees, hasLength(1));
      expect(jsonEncode(trees.single.toJson()), jsonEncode(sample().toJson()));
    });

    test('importa um backup que contém a árvore da versão 1.0.0+1', () {
      final backup = '{"app":"arvore_genealogica","format":1,'
          '"exportedAt":"2026-12-10T10:00:00.000","trees":[$v1StoredTree]}';
      expectV1Tree(TreeBackup.decode(backup).single);
    });

    test('aceita o JSON de uma árvore sozinha', () {
      expectV1Tree(TreeBackup.decode(v1StoredTree).single);
    });

    test('recusa arquivos que não são backup', () {
      for (final text in ['', 'olá', '[1,2]', '{"foo":1}', '{"app":"outro","trees":[]}']) {
        expect(() => TreeBackup.decode(text), throwsFormatException, reason: text);
      }
    });

    test('recusa backup de uma versão mais nova do formato', () {
      final text = '{"app":"arvore_genealogica","format":${TreeBackup.format + 1},"trees":[]}';
      expect(
        () => TreeBackup.decode(text),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('versão mais nova'))),
      );
    });

    test('importar substitui a árvore de mesmo id e mantém as outras', () async {
      final repo = InMemoryTreeRepository();
      final store = FamilyStore(repo);
      final other = store.createTree('Outra');
      await store.importTrees([sample()]);
      final edited = sample()..name = 'Árvore A editada';
      await store.importTrees(TreeBackup.decode(TreeBackup.encode([edited])));

      expect(store.trees.map((t) => t.name), containsAll(['Outra', 'Árvore A editada']));
      expect(store.trees, hasLength(2));
      final reloaded = FamilyStore(repo);
      await reloaded.load();
      expect(reloaded.tree('a')!.name, 'Árvore A editada');
      expect(reloaded.tree(other.id), isNotNull);
    });

    test('nome do arquivo', () {
      expect(TreeBackup.fileName(DateTime(2026, 3, 7)), 'arvores_backup_2026-03-07.json');
    });
  });
}
