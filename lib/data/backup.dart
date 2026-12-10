import 'dart:convert';

import '../models/family_tree.dart';

/// Backup de todas as árvores num único arquivo JSON, com fotos.
///
/// Serve para guardar uma cópia fora do celular e para passar os dados para
/// outro aparelho. O formato só pode crescer: versões novas do app precisam
/// continuar lendo backups antigos.
class TreeBackup {
  /// Aumente quando o formato mudar de um jeito que versões antigas não leiam.
  static const format = 1;
  static const _appId = 'arvore_genealogica';

  static String encode(List<FamilyTree> trees, {DateTime? now}) =>
      const JsonEncoder.withIndent(' ').convert({
        'app': _appId,
        'format': format,
        'exportedAt': (now ?? DateTime.now()).toIso8601String(),
        'trees': trees.map((t) => t.toJson()).toList(),
      });

  /// Lê um backup. Também aceita o JSON de uma árvore sozinha.
  /// Lança [FormatException] com uma mensagem para o usuário.
  static List<FamilyTree> decode(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const FormatException('O arquivo não é um backup de árvores.');
    }
    if (json is! Map) {
      throw const FormatException('O arquivo não é um backup de árvores.');
    }
    final map = Map<String, dynamic>.from(json);

    if (map.containsKey('people') && map.containsKey('id')) {
      return [_tree(map)];
    }
    if (map['app'] != _appId || map['trees'] is! List) {
      throw const FormatException('O arquivo não é um backup de árvores.');
    }
    final fileFormat = map['format'];
    if (fileFormat is int && fileFormat > format) {
      throw const FormatException(
          'Este backup foi feito por uma versão mais nova do app. Atualize o app para importá-lo.');
    }
    return [for (final raw in map['trees'] as List) _tree(raw)];
  }

  static FamilyTree _tree(Object? raw) {
    try {
      return FamilyTree.fromJson(Map<String, dynamic>.from(raw as Map));
    } catch (_) {
      throw const FormatException('O backup está corrompido ou incompleto.');
    }
  }

  static String fileName(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'arvores_backup_${now.year}-${two(now.month)}-${two(now.day)}.json';
  }
}
