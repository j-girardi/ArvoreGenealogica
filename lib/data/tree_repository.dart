import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';

import '../models/family_tree.dart';

abstract class TreeRepository {
  Future<List<FamilyTree>> loadAll();
  Future<void> save(FamilyTree tree);
  Future<void> delete(String treeId);
}

/// Guarda cada árvore como um JSON numa box do Hive, só no aparelho.
class HiveTreeRepository implements TreeRepository {
  HiveTreeRepository._(this._box);

  final Box<String> _box;

  static Future<HiveTreeRepository> open() async {
    await Hive.initFlutter();
    final box = await Hive.openBox<String>('trees');
    return HiveTreeRepository._(box);
  }

  @override
  Future<List<FamilyTree>> loadAll() async {
    final trees = <FamilyTree>[];
    for (final raw in _box.values) {
      try {
        trees.add(FamilyTree.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Ignora um registro corrompido em vez de impedir o app de abrir.
      }
    }
    return trees;
  }

  @override
  Future<void> save(FamilyTree tree) =>
      _box.put(tree.id, jsonEncode(tree.toJson()));

  @override
  Future<void> delete(String treeId) => _box.delete(treeId);
}

/// Usado nos testes.
class InMemoryTreeRepository implements TreeRepository {
  final Map<String, String> data = {};

  @override
  Future<List<FamilyTree>> loadAll() async => data.values
      .map((raw) => FamilyTree.fromJson(jsonDecode(raw) as Map<String, dynamic>))
      .toList();

  @override
  Future<void> save(FamilyTree tree) async =>
      data[tree.id] = jsonEncode(tree.toJson());

  @override
  Future<void> delete(String treeId) async => data.remove(treeId);
}
