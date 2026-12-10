import 'package:arvore_genealogica/data/tree_repository.dart';
import 'package:arvore_genealogica/models/person.dart';
import 'package:arvore_genealogica/state/family_store.dart';
import 'package:flutter_test/flutter_test.dart';

Person p(String name, [Gender g = Gender.other]) =>
    Person(id: FamilyStore.newId(), name: name, gender: g);

void main() {
  late InMemoryTreeRepository repo;
  late FamilyStore store;

  setUp(() {
    repo = InMemoryTreeRepository();
    store = FamilyStore(repo);
  });

  test('a primeira pessoa vira a raiz', () {
    final t = store.createTree('Teste');
    final a = store.addPerson(t.id, p('Ana'));
    expect(t.rootId, a.id);
  });

  test('o segundo pai/mãe vira cônjuge do primeiro', () {
    final t = store.createTree('Teste');
    final child = store.addPerson(t.id, p('Filho'));
    final dad = store.addParent(t.id, child.id, p('Pai', Gender.male));
    final mom = store.addParent(t.id, child.id, p('Mãe', Gender.female));
    expect(child.parentIds, [dad.id, mom.id]);
    expect(dad.spouseIds, [mom.id]);
    expect(mom.spouseIds, [dad.id]);
    expect(store.canAddParent(t.id, child.id), isFalse);
    expect(
      () => store.addParent(t.id, child.id, p('Terceiro')),
      throwsA(isA<RelationError>()),
    );
  });

  test('filho com o cônjuge escolhido', () {
    final t = store.createTree('Teste');
    final a = store.addPerson(t.id, p('A'));
    final b = store.addSpouse(t.id, a.id, p('B'));
    final c = store.addChild(t.id, a.id, p('C'), otherParentId: b.id);
    expect(c.parentIds, [a.id, b.id]);
  });

  test('excluir remove os vínculos e troca a raiz', () {
    final t = store.createTree('Teste');
    final a = store.addPerson(t.id, p('A'));
    final b = store.addSpouse(t.id, a.id, p('B'));
    final c = store.addChild(t.id, a.id, p('C'), otherParentId: b.id);
    store.deletePerson(t.id, a.id);
    expect(t.people.containsKey(a.id), isFalse);
    expect(b.spouseIds, isEmpty);
    expect(c.parentIds, [b.id]);
    expect(t.rootId, isNot(a.id));
    expect(t.people.containsKey(t.rootId), isTrue);
  });

  test('editar mantém os vínculos', () {
    final t = store.createTree('Teste');
    final a = store.addPerson(t.id, p('A'));
    final b = store.addSpouse(t.id, a.id, p('B'));
    store.updatePerson(
      t.id,
      Person(id: a.id, name: 'Alice', gender: Gender.female, birth: '1950'),
    );
    expect(a.name, 'Alice');
    expect(a.birthYear, '1950');
    expect(a.spouseIds, [b.id]);
  });

  test('salva e carrega do repositório', () async {
    final t = store.createTree('Família');
    final a = store.addPerson(t.id, p('Ana', Gender.female)..birth = '03/04/1960');
    store.addChild(t.id, a.id, p('Bia'));
    await Future<void>.delayed(Duration.zero);

    final reloaded = FamilyStore(repo);
    await reloaded.load();
    final t2 = reloaded.tree(t.id)!;
    expect(t2.name, 'Família');
    expect(t2.people.length, 2);
    expect(t2.people[a.id]!.gender, Gender.female);
    expect(t2.people[a.id]!.lifeSpan, 'n. 1960');
    expect(t2.childrenOf(a.id).single.name, 'Bia');
  });

  test('lifeSpan e iniciais', () {
    final x = Person(id: '1', name: 'maria da silva', birth: '1920', death: 'c. 1990');
    expect(x.lifeSpan, '1920 – 1990');
    expect(x.initials, 'MS');
  });
}
