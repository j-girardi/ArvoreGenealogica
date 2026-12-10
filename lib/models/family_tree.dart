import 'person.dart';

class FamilyTree {
  FamilyTree({
    required this.id,
    required this.name,
    this.rootId,
    Map<String, Person>? people,
    DateTime? updatedAt,
  })  : people = people ?? {},
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;

  /// Pessoa a partir da qual a árvore é organizada.
  String? rootId;
  final Map<String, Person> people;
  DateTime updatedAt;

  Person? operator [](String id) => people[id];

  /// A raiz escolhida ou, se ela não existir mais, a primeira pessoa.
  String? get effectiveRootId {
    if (rootId != null && people.containsKey(rootId)) return rootId;
    return people.isEmpty ? null : people.keys.first;
  }

  List<Person> childrenOf(String id) =>
      people.values.where((p) => p.parentIds.contains(id)).toList();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'rootId': rootId,
        'updatedAt': updatedAt.toIso8601String(),
        'people': people.values.map((p) => p.toJson()).toList(),
      };

  factory FamilyTree.fromJson(Map<String, dynamic> json) {
    final people = <String, Person>{};
    for (final raw in json['people'] as List? ?? const []) {
      final p = Person.fromJson(Map<String, dynamic>.from(raw as Map));
      people[p.id] = p;
    }
    return FamilyTree(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Árvore',
      rootId: json['rootId'] as String?,
      people: people,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
  }
}
