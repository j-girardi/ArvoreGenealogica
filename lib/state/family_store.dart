import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/tree_repository.dart';
import '../models/family_tree.dart';
import '../models/person.dart';

class RelationError implements Exception {
  RelationError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Guarda todas as árvores e todas as operações sobre pessoas e vínculos.
/// Cada alteração é salva no repositório na hora.
class FamilyStore extends ChangeNotifier {
  FamilyStore(this._repo);

  final TreeRepository _repo;
  final Map<String, FamilyTree> _trees = {};
  static const _uuid = Uuid();

  static String newId() => _uuid.v4();

  List<FamilyTree> get trees => _trees.values.toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  FamilyTree? tree(String id) => _trees[id];

  Future<void> load() async {
    _trees.clear();
    for (final t in await _repo.loadAll()) {
      _trees[t.id] = t;
    }
    notifyListeners();
  }

  // ---------- Árvores ----------

  FamilyTree createTree(String name) {
    final t = FamilyTree(id: newId(), name: name.trim());
    _trees[t.id] = t;
    _commit(t);
    return t;
  }

  void renameTree(String treeId, String name) {
    final t = _require(treeId);
    t.name = name.trim();
    _commit(t);
  }

  Future<void> deleteTree(String treeId) async {
    _trees.remove(treeId);
    notifyListeners();
    await _repo.delete(treeId);
  }

  /// Grava as árvores de um backup. Uma árvore com o mesmo id de uma que já
  /// existe substitui a atual; as demais são adicionadas.
  Future<void> importTrees(List<FamilyTree> trees) async {
    for (final t in trees) {
      _trees[t.id] = t;
    }
    notifyListeners();
    for (final t in trees) {
      await _repo.save(t);
    }
  }

  // ---------- Pessoas ----------

  /// Adiciona uma pessoa sem vínculos.
  Person addPerson(String treeId, Person person) {
    final t = _require(treeId);
    t.people[person.id] = person;
    t.rootId ??= person.id;
    _commit(t);
    return person;
  }

  /// Atualiza os dados pessoais (não mexe nos vínculos).
  void updatePerson(String treeId, Person edited) {
    final t = _require(treeId);
    final p = t.people[edited.id];
    if (p == null) return;
    p.copyDetailsFrom(edited);
    _commit(t);
  }

  void deletePerson(String treeId, String personId) {
    final t = _require(treeId);
    if (t.people.remove(personId) == null) return;
    for (final p in t.people.values) {
      p.parentIds.remove(personId);
      p.spouseIds.remove(personId);
    }
    if (t.rootId == personId) t.rootId = t.effectiveRootId;
    _commit(t);
  }

  void setRoot(String treeId, String personId) {
    final t = _require(treeId);
    if (!t.people.containsKey(personId)) return;
    t.rootId = personId;
    _commit(t);
  }

  // ---------- Vínculos ----------

  bool canAddParent(String treeId, String childId) =>
      (_require(treeId).people[childId]?.parentIds.length ?? 2) < 2;

  /// Cria [parent] como pai/mãe de [childId]. Se a criança já tem um dos
  /// pais cadastrado, o novo vira cônjuge dele.
  Person addParent(String treeId, String childId, Person parent) {
    final t = _require(treeId);
    final child = _requirePerson(t, childId);
    if (child.parentIds.length >= 2) {
      throw RelationError('${child.name} já tem pai e mãe cadastrados.');
    }
    t.people[parent.id] = parent;
    if (child.parentIds.length == 1) {
      final other = t.people[child.parentIds.first];
      if (other != null) _link(other, parent);
    }
    child.parentIds.add(parent.id);
    _commit(t);
    return parent;
  }

  /// Cria [child] como filho(a) de [parentId] e, se informado, também de
  /// [otherParentId] (normalmente um cônjuge).
  Person addChild(
    String treeId,
    String parentId,
    Person child, {
    String? otherParentId,
  }) {
    final t = _require(treeId);
    _requirePerson(t, parentId);
    if (otherParentId != null) _requirePerson(t, otherParentId);
    child.parentIds
      ..clear()
      ..add(parentId);
    if (otherParentId != null && otherParentId != parentId) {
      child.parentIds.add(otherParentId);
    }
    t.people[child.id] = child;
    _commit(t);
    return child;
  }

  Person addSpouse(String treeId, String personId, Person spouse) {
    final t = _require(treeId);
    final p = _requirePerson(t, personId);
    t.people[spouse.id] = spouse;
    _link(p, spouse);
    _commit(t);
    return spouse;
  }

  // ---------- Interno ----------

  void _link(Person a, Person b) {
    if (!a.spouseIds.contains(b.id)) a.spouseIds.add(b.id);
    if (!b.spouseIds.contains(a.id)) b.spouseIds.add(a.id);
  }

  FamilyTree _require(String treeId) {
    final t = _trees[treeId];
    if (t == null) throw RelationError('Árvore não encontrada.');
    return t;
  }

  Person _requirePerson(FamilyTree t, String id) {
    final p = t.people[id];
    if (p == null) throw RelationError('Pessoa não encontrada.');
    return p;
  }

  void _commit(FamilyTree t) {
    t.updatedAt = DateTime.now();
    notifyListeners();
    _repo.save(t);
  }
}
