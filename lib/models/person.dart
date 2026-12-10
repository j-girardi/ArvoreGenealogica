import 'dart:convert';
import 'dart:typed_data';

enum Gender { male, female, other }

extension GenderLabel on Gender {
  String get label => switch (this) {
        Gender.male => 'Masculino',
        Gender.female => 'Feminino',
        Gender.other => 'Outro',
      };
}

/// Uma pessoa da árvore.
///
/// As datas são texto livre ("1950", "12/03/1950", "c. 1890"), porque em
/// genealogia é comum saber só o ano ou uma data aproximada.
class Person {
  Person({
    required this.id,
    required this.name,
    this.gender = Gender.other,
    this.birth = '',
    this.death = '',
    this.birthPlace = '',
    this.notes = '',
    this.photo,
    List<String>? parentIds,
    List<String>? spouseIds,
  })  : parentIds = parentIds ?? [],
        spouseIds = spouseIds ?? [];

  final String id;
  String name;
  Gender gender;
  String birth;
  String death;
  String birthPlace;
  String notes;
  Uint8List? photo;

  /// No máximo dois.
  final List<String> parentIds;
  final List<String> spouseIds;

  static final _yearRegex = RegExp(r'\d{4}');

  String? get birthYear => _yearRegex.firstMatch(birth)?.group(0);
  String? get deathYear => _yearRegex.firstMatch(death)?.group(0);

  /// "1950 – 2010", "n. 1950", "† 2010" ou vazio.
  String get lifeSpan {
    final b = birthYear ?? (birth.trim().isEmpty ? null : birth.trim());
    final d = deathYear ?? (death.trim().isEmpty ? null : death.trim());
    if (b != null && d != null) return '$b – $d';
    if (b != null) return 'n. $b';
    if (d != null) return '† $d';
    return '';
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  /// Copia só os dados pessoais (sem os vínculos) de [other].
  void copyDetailsFrom(Person other) {
    name = other.name;
    gender = other.gender;
    birth = other.birth;
    death = other.death;
    birthPlace = other.birthPlace;
    notes = other.notes;
    photo = other.photo;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gender': gender.name,
        'birth': birth,
        'death': death,
        'birthPlace': birthPlace,
        'notes': notes,
        if (photo != null) 'photo': base64Encode(photo!),
        'parentIds': parentIds,
        'spouseIds': spouseIds,
      };

  factory Person.fromJson(Map<String, dynamic> json) => Person(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        gender: Gender.values.firstWhere(
          (g) => g.name == json['gender'],
          orElse: () => Gender.other,
        ),
        birth: json['birth'] as String? ?? '',
        death: json['death'] as String? ?? '',
        birthPlace: json['birthPlace'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        photo: json['photo'] == null
            ? null
            : base64Decode(json['photo'] as String),
        parentIds: List<String>.from(json['parentIds'] as List? ?? const []),
        spouseIds: List<String>.from(json['spouseIds'] as List? ?? const []),
      );
}
