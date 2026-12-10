
import 'package:arvore_genealogica/data/tree_repository.dart';
import 'package:arvore_genealogica/layout/tree_layout.dart';
import 'package:arvore_genealogica/models/family_tree.dart';
import 'package:arvore_genealogica/models/person.dart';
import 'package:arvore_genealogica/state/family_store.dart';
import 'package:flutter_test/flutter_test.dart';

class Builder {
  Builder() {
    tree = store.createTree('t');
  }
  final store = FamilyStore(InMemoryTreeRepository());
  late final FamilyTree tree;
  int _n = 0;

  Person _p(String name, Gender g) =>
      Person(id: 'p${_n++}_$name', name: name, gender: g);

  Person person(String name, [Gender g = Gender.other]) =>
      store.addPerson(tree.id, _p(name, g));
  Person spouse(Person of, String name, [Gender g = Gender.other]) =>
      store.addSpouse(tree.id, of.id, _p(name, g));
  Person child(Person of, String name, {Person? with_}) =>
      store.addChild(tree.id, of.id, _p(name, Gender.other), otherParentId: with_?.id);
  Person parent(Person of, String name, [Gender g = Gender.other]) =>
      store.addParent(tree.id, of.id, _p(name, g));
}

void expectNoOverlap(TreeLayout layout) {
  final ids = layout.positions.keys.toList();
  for (var i = 0; i < ids.length; i++) {
    for (var j = i + 1; j < ids.length; j++) {
      final a = layout.cardRect(ids[i]);
      final b = layout.cardRect(ids[j]);
      expect(a.overlaps(b), isFalse, reason: '${ids[i]} sobrepõe ${ids[j]}');
    }
  }
}

void expectInside(TreeLayout layout) {
  final bounds = Offset.zero & layout.size;
  for (final id in layout.positions.keys) {
    final r = layout.cardRect(id);
    expect(bounds.contains(r.topLeft) && bounds.contains(r.bottomRight - const Offset(1, 1)),
        isTrue,
        reason: '$id fora da área');
  }
}

double cx(TreeLayout l, Person p) => l.cardRect(p.id).center.dx;
double top(TreeLayout l, Person p) => l.cardRect(p.id).top;

void main() {
  test('árvore vazia', () {
    final b = Builder();
    final l = computeLayout(b.tree);
    expect(l.positions, isEmpty);
    expect(l.size.width, greaterThan(0));
  });

  test('casal com filhos: filhos embaixo, centralizados', () {
    final b = Builder();
    final dad = b.person('Pai', Gender.male);
    final mom = b.spouse(dad, 'Mãe', Gender.female);
    final kids = [for (var i = 0; i < 3; i++) b.child(dad, 'F$i', with_: mom)];
    final l = computeLayout(b.tree);

    expectNoOverlap(l);
    expectInside(l);
    expect(top(l, dad), top(l, mom));
    for (final k in kids) {
      expect(top(l, k), greaterThan(top(l, dad)));
    }
    // Casal lado a lado, homem à esquerda.
    expect(cx(l, dad), lessThan(cx(l, mom)));
    final coupleMid = (cx(l, dad) + cx(l, mom)) / 2;
    final kidsMid = kids.map((k) => cx(l, k)).reduce((a, b) => a + b) / kids.length;
    expect((coupleMid - kidsMid).abs(), lessThan(1));
  });

  test('três gerações e parentes por casamento', () {
    final b = Builder();
    final me = b.person('Eu', Gender.male);
    final dad = b.parent(me, 'Pai', Gender.male);
    final mom = b.parent(me, 'Mãe', Gender.female);
    final gf = b.parent(dad, 'Avô', Gender.male);
    final gm = b.parent(dad, 'Avó', Gender.female);
    final aunt = b.child(gf, 'Tia', with_: gm);
    b.spouse(aunt, 'Tio', Gender.male);
    final cousin = b.child(aunt, 'Primo');
    final mgf = b.parent(mom, 'Avô materno', Gender.male);
    final wife = b.spouse(me, 'Esposa', Gender.female);
    final kid = b.child(me, 'Filho', with_: wife);

    final l = computeLayout(b.tree);
    expectNoOverlap(l);
    expectInside(l);

    expect(l.generations[gf.id], 0);
    expect(l.generations[mgf.id], 0);
    expect(l.generations[dad.id], 1);
    expect(l.generations[aunt.id], 1);
    expect(l.generations[me.id], 2);
    expect(l.generations[cousin.id], 2);
    expect(l.generations[kid.id], 3);

    // Pai e mãe juntos; o casal centralizado sobre o filho único fica perto.
    expect((top(l, dad) - top(l, mom)).abs(), 0);
    expect((cx(l, dad) - cx(l, mom)).abs(),
        l.config.cardWidth + l.config.spouseGap);
  });

  test('segundo casamento: cônjuges dos dois lados', () {
    final b = Builder();
    final a = b.person('A', Gender.male);
    final first = b.spouse(a, 'Primeira', Gender.female);
    final second = b.spouse(a, 'Segunda', Gender.female);
    final k1 = b.child(a, 'K1', with_: first);
    final k2 = b.child(a, 'K2', with_: second);
    final l = computeLayout(b.tree);

    expectNoOverlap(l);
    // A fica no meio dos dois cônjuges.
    final xs = [cx(l, first), cx(l, a), cx(l, second)]..sort();
    expect(xs[1], cx(l, a));
    // Cada filho fica do lado do casal correspondente.
    final firstLeft = cx(l, first) < cx(l, second);
    expect(cx(l, k1) < cx(l, k2), firstLeft);
  });

  test('pessoas soltas ficam lado a lado sem sobrepor', () {
    final b = Builder();
    final a = b.person('A');
    b.child(a, 'A1');
    b.person('Solta 1');
    final s2 = b.person('Solta 2');
    b.spouse(s2, 'Cônjuge');
    final l = computeLayout(b.tree);
    expectNoOverlap(l);
    expectInside(l);
    expect(l.positions.length, 5);
  });

  test('família grande não sobrepõe cartões', () {
    final b = Builder();
    final root = b.person('Raiz', Gender.male);
    final w = b.spouse(root, 'Esposa', Gender.female);
    for (var i = 0; i < 4; i++) {
      final c = b.child(root, 'C$i', with_: w);
      final s = b.spouse(c, 'S$i');
      for (var j = 0; j < 3; j++) {
        final g = b.child(c, 'G$i$j', with_: s);
        if (j == 0) b.child(g, 'B$i$j');
      }
      b.parent(s, 'SP$i');
    }
    final l = computeLayout(b.tree);
    expectNoOverlap(l);
    expectInside(l);
    expect(l.lines, isNotEmpty);
  });

  test('isotonicPlacement respeita o espaçamento', () {
    final xs = isotonicPlacement([0, 0, 0], [1, 1, 1], [100, 100, 100], 10);
    expect(xs[1] - xs[0], 110);
    expect(xs[2] - xs[1], 110);
    // Centralizado em torno do desejado.
    expect(xs[1], closeTo(0, 1e-9));
    final free = isotonicPlacement([0, 500], [1, 1], [100, 100], 10);
    expect(free, [0, 500]);
  });
}
