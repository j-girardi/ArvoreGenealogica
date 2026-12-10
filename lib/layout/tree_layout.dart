import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import '../models/family_tree.dart';
import '../models/person.dart';

class LayoutConfig {
  const LayoutConfig({
    this.cardWidth = 150,
    this.cardHeight = 88,
    this.siblingGap = 28,
    this.spouseGap = 28,
    this.generationGap = 76,
    this.componentGap = 90,
    this.padding = 40,
  });

  final double cardWidth;
  final double cardHeight;

  /// Espaço mínimo entre blocos vizinhos na mesma geração.
  final double siblingGap;

  /// Espaço entre cônjuges (onde passa a linha do casal).
  final double spouseGap;

  /// Espaço vertical entre gerações (onde passam as linhas para os filhos).
  final double generationGap;

  /// Espaço entre grupos de pessoas sem ligação entre si.
  final double componentGap;
  final double padding;
}

/// Resultado do posicionamento: onde fica cada cartão e as linhas a desenhar.
class TreeLayout {
  TreeLayout({
    required this.positions,
    required this.generations,
    required this.size,
    required this.lines,
    required this.config,
  });

  /// Canto superior esquerdo de cada cartão.
  final Map<String, Offset> positions;
  final Map<String, int> generations;
  final Size size;

  /// Linhas em ângulo reto (cada uma é uma sequência de pontos).
  final List<List<Offset>> lines;
  final LayoutConfig config;

  Rect cardRect(String id) =>
      positions[id]! & Size(config.cardWidth, config.cardHeight);
}

/// Organiza a árvore em gerações (linhas), mantendo casais lado a lado e
/// filhos centralizados embaixo dos pais.
///
/// 1. Gerações: busca em largura a partir da raiz (pais −1, filhos +1,
///    cônjuges na mesma geração).
/// 2. Cada geração vira uma fila de "blocos" (uma pessoa e seus cônjuges).
/// 3. A ordem dos blocos é ajustada pelo método do baricentro para reduzir
///    cruzamentos.
/// 4. A posição horizontal é refinada várias vezes: cada bloco quer ficar
///    alinhado com pais e filhos, e uma regressão isotônica (PAVA) acha a
///    posição mais próxima disso sem sobrepor cartões.
/// 5. Grupos sem ligação entre si ficam lado a lado.
TreeLayout computeLayout(
  FamilyTree tree, {
  LayoutConfig config = const LayoutConfig(),
}) =>
    _LayoutBuilder(tree, config).build();

class _Block {
  _Block(this.members, this.level, this.width);
  final List<String> members;
  final int level;
  final double width;
  double x = 0;
}

class _FamilyLine {
  _FamilyLine(this.anchor, this.children, this.rowTop);
  final Offset anchor;
  final List<Rect> children;
  final double rowTop;
  late double minX;
  late double maxX;
  int track = 0;
}

class _LayoutBuilder {
  _LayoutBuilder(this.tree, this.c);

  final FamilyTree tree;
  final LayoutConfig c;

  final Map<String, List<String>> parents = {};
  final Map<String, List<String>> children = {};
  final Map<String, List<String>> spouses = {};
  final Map<String, int> level = {};
  final Map<String, _Block> blockOf = {};
  final Map<String, int> indexInBlock = {};

  double get _memberStep => c.cardWidth + c.spouseGap;

  TreeLayout build() {
    final ids = tree.people.keys.toList();
    if (ids.isEmpty) {
      return TreeLayout(
        positions: const {},
        generations: const {},
        size: Size(c.padding * 2, c.padding * 2),
        lines: const [],
        config: c,
      );
    }
    _buildGraph(ids);

    final positions = <String, Offset>{};
    var offsetX = c.padding;
    var maxLevel = 0;
    for (final comp in _components(ids)) {
      final local = _layoutComponent(comp);
      var width = 0.0;
      for (final id in comp) {
        final x = local[id]!;
        width = math.max(width, x + c.cardWidth);
        positions[id] = Offset(
          offsetX + x,
          c.padding + level[id]! * (c.cardHeight + c.generationGap),
        );
        maxLevel = math.max(maxLevel, level[id]!);
      }
      offsetX += width + c.componentGap;
    }

    final width = offsetX - c.componentGap + c.padding;
    final height = c.padding * 2 +
        (maxLevel + 1) * c.cardHeight +
        maxLevel * c.generationGap;

    return TreeLayout(
      positions: positions,
      generations: Map.of(level),
      size: Size(width, height),
      lines: _lines(positions),
      config: c,
    );
  }

  // ---------- Grafo ----------

  void _buildGraph(List<String> ids) {
    for (final id in ids) {
      parents[id] = [];
      children[id] = [];
      spouses[id] = [];
    }
    for (final p in tree.people.values) {
      for (final parentId in p.parentIds.toSet()) {
        if (parentId == p.id || !tree.people.containsKey(parentId)) continue;
        parents[p.id]!.add(parentId);
        children[parentId]!.add(p.id);
      }
      for (final s in p.spouseIds) {
        if (s == p.id || !tree.people.containsKey(s)) continue;
        if (!spouses[p.id]!.contains(s)) spouses[p.id]!.add(s);
        if (!spouses[s]!.contains(p.id)) spouses[s]!.add(p.id);
      }
    }
  }

  /// Grupos conectados, com a geração de cada pessoa (0 = mais antiga).
  List<List<String>> _components(List<String> ids) {
    final root = tree.effectiveRootId;
    final starts = [?root, ...ids];
    final result = <List<String>>[];
    for (final s in starts) {
      if (level.containsKey(s)) continue;
      final comp = <String>[];
      final queue = Queue<String>()..add(s);
      level[s] = 0;
      void visit(String id, int l) {
        if (level.containsKey(id)) return;
        level[id] = l;
        queue.add(id);
      }

      while (queue.isNotEmpty) {
        final id = queue.removeFirst();
        comp.add(id);
        final l = level[id]!;
        for (final sp in spouses[id]!) {
          visit(sp, l);
        }
        for (final p in parents[id]!) {
          visit(p, l - 1);
        }
        for (final ch in children[id]!) {
          visit(ch, l + 1);
        }
      }
      final minLevel = comp.map((id) => level[id]!).reduce(math.min);
      for (final id in comp) {
        level[id] = level[id]! - minLevel;
      }
      result.add(comp);
    }
    return result;
  }

  // ---------- Um grupo conectado ----------

  /// Devolve o x (esquerda do cartão) de cada pessoa, começando em 0.
  Map<String, double> _layoutComponent(List<String> comp) {
    final maxLevel = comp.map((id) => level[id]!).reduce(math.max);
    final rows = List.generate(maxLevel + 1, (_) => <_Block>[]);

    // Blocos: pessoa + cônjuges da mesma geração.
    for (final id in comp) {
      if (blockOf.containsKey(id)) continue;
      final members = _orderCouple(_spouseGroup(id));
      final block = _Block(
        members,
        level[id]!,
        members.length * c.cardWidth + (members.length - 1) * c.spouseGap,
      );
      for (var i = 0; i < members.length; i++) {
        blockOf[members[i]] = block;
        indexInBlock[members[i]] = i;
      }
      rows[block.level].add(block);
    }

    for (final row in rows) {
      _pack(row);
    }

    // Ordem dentro de cada geração (baricentro).
    for (var iter = 0; iter < 4; iter++) {
      for (var l = 1; l <= maxLevel; l++) {
        _reorder(rows[l], (id) => parents[id]!, l - 1, flipCouples: true);
        _pack(rows[l]);
      }
      for (var l = maxLevel - 1; l >= 0; l--) {
        _reorder(rows[l], (id) => children[id]!, l + 1);
        _pack(rows[l]);
      }
    }

    // Posição horizontal.
    for (var iter = 0; iter < 30; iter++) {
      if (iter.isEven) {
        for (var l = 0; l <= maxLevel; l++) {
          _placeRow(rows[l]);
        }
      } else {
        for (var l = maxLevel; l >= 0; l--) {
          _placeRow(rows[l]);
        }
      }
    }

    var minX = double.infinity;
    for (final row in rows) {
      for (final b in row) {
        minX = math.min(minX, b.x);
      }
    }
    return {for (final id in comp) id: _left(id) - minX};
  }

  Set<String> _spouseGroup(String start) {
    final group = <String>{start};
    final queue = Queue<String>()..add(start);
    while (queue.isNotEmpty) {
      final id = queue.removeFirst();
      for (final s in spouses[id]!) {
        if (level[s] == level[start] && !blockOf.containsKey(s) && group.add(s)) {
          queue.add(s);
        }
      }
    }
    return group;
  }

  /// Ordena um casal (ou cadeia de casamentos) para que cada pessoa fique ao
  /// lado de seus cônjuges.
  List<String> _orderCouple(Set<String> group) {
    if (group.length == 1) return group.toList();
    int degree(String id) => spouses[id]!.where(group.contains).length;
    final candidates = group.toList()
      ..sort((a, b) {
        final d = degree(a).compareTo(degree(b));
        if (d != 0) return d;
        return _genderRank(a).compareTo(_genderRank(b));
      });
    final order = <String>[];
    final visited = <String>{};
    void dfs(String id) {
      if (!visited.add(id)) return;
      order.add(id);
      for (final s in spouses[id]!) {
        if (group.contains(s)) dfs(s);
      }
    }

    for (final id in candidates) {
      dfs(id);
    }
    return order;
  }

  int _genderRank(String id) => switch (tree.people[id]!.gender) {
        Gender.male => 0,
        Gender.other => 1,
        Gender.female => 2,
      };

  void _pack(List<_Block> row) {
    var x = 0.0;
    for (final b in row) {
      b.x = x;
      x += b.width + c.siblingGap;
    }
  }

  double _left(String id) => blockOf[id]!.x + indexInBlock[id]! * _memberStep;
  double _center(String id) => _left(id) + c.cardWidth / 2;

  double? _meanCenter(Iterable<String> ids, int targetLevel) {
    var sum = 0.0;
    var n = 0;
    for (final id in ids) {
      if (level[id] != targetLevel || !blockOf.containsKey(id)) continue;
      sum += _center(id);
      n++;
    }
    return n == 0 ? null : sum / n;
  }

  void _reorder(
    List<_Block> row,
    List<String> Function(String) neighbors,
    int targetLevel, {
    bool flipCouples = false,
  }) {
    final keys = <_Block, double>{};
    for (final b in row) {
      if (flipCouples && b.members.length > 1) {
        final first = _meanCenter(neighbors(b.members.first), targetLevel);
        final last = _meanCenter(neighbors(b.members.last), targetLevel);
        if (first != null && last != null && first > last) {
          final reversed = b.members.reversed.toList();
          b.members
            ..clear()
            ..addAll(reversed);
          for (var i = 0; i < b.members.length; i++) {
            indexInBlock[b.members[i]] = i;
          }
        }
      }
      final key =
          _meanCenter(b.members.expand(neighbors), targetLevel) ?? b.x + b.width / 2;
      keys[b] = key;
    }
    final indexed = row.asMap().entries.toList()
      ..sort((a, b) {
        final d = keys[a.value]!.compareTo(keys[b.value]!);
        return d != 0 ? d : a.key.compareTo(b.key);
      });
    final sorted = indexed.map((e) => e.value).toList();
    row
      ..clear()
      ..addAll(sorted);
  }

  /// Calcula onde cada bloco "quer" ficar (alinhado com pais e filhos) e
  /// acha as posições mais próximas disso sem sobreposição.
  void _placeRow(List<_Block> row) {
    if (row.isEmpty) return;
    final desired = <double>[];
    final weights = <double>[];
    for (final b in row) {
      var sumW = 0.0;
      var sumWD = 0.0;

      // Cada pessoa embaixo do ponto médio dos pais.
      for (var i = 0; i < b.members.length; i++) {
        final anchor = _meanCenter(parents[b.members[i]]!, b.level - 1);
        if (anchor == null) continue;
        sumWD += anchor - i * _memberStep - c.cardWidth / 2;
        sumW += 1;
      }

      // Cada família (pais deste bloco) em cima dos seus filhos.
      final families = <String, List<String>>{};
      for (final m in b.members) {
        for (final ch in children[m]!) {
          if (level[ch] != b.level + 1) continue;
          final inBlock = parents[ch]!.where(b.members.contains).toList()..sort();
          families.putIfAbsent(inBlock.join('|'), () => []);
          if (!families[inBlock.join('|')]!.contains(ch)) {
            families[inBlock.join('|')]!.add(ch);
          }
        }
      }
      for (final entry in families.entries) {
        final parentIdx = entry.key.split('|').map((id) => indexInBlock[id]!);
        final anchorOffset = parentIdx
                .map((i) => i * _memberStep + c.cardWidth / 2)
                .reduce((a, b) => a + b) /
            parentIdx.length;
        final childCenter = _meanCenter(entry.value, b.level + 1);
        if (childCenter == null) continue;
        sumWD += childCenter - anchorOffset;
        sumW += 1;
      }

      if (sumW == 0) {
        desired.add(b.x);
        weights.add(0.001);
      } else {
        desired.add(sumWD / sumW);
        weights.add(sumW);
      }
    }

    final xs = isotonicPlacement(
      desired,
      weights,
      row.map((b) => b.width).toList(),
      c.siblingGap,
    );
    for (var i = 0; i < row.length; i++) {
      row[i].x = xs[i];
    }
  }

  // ---------- Linhas ----------

  List<List<Offset>> _lines(Map<String, Offset> positions) {
    final lines = <List<Offset>>[];
    Rect rect(String id) =>
        positions[id]! & Size(c.cardWidth, c.cardHeight);

    // Linhas de casal.
    final drawnPairs = <String>{};
    void pairLine(String a, String b) {
      final key = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
      if (!drawnPairs.add(key)) return;
      final ra = rect(a);
      final rb = rect(b);
      if (level[a] == level[b]) {
        final left = ra.left <= rb.left ? ra : rb;
        final right = identical(left, ra) ? rb : ra;
        final y = left.center.dy;
        lines.add([Offset(left.right, y), Offset(right.left, y)]);
      } else {
        lines.add([ra.center, rb.center]);
      }
    }

    for (final id in tree.people.keys) {
      for (final s in spouses[id]!) {
        pairLine(id, s);
      }
    }

    // Famílias: pais -> filhos.
    final families = <String, List<String>>{};
    for (final id in tree.people.keys) {
      final ps = [...parents[id]!]..sort();
      if (ps.isEmpty) continue;
      families.putIfAbsent(ps.join('|'), () => []).add(id);
    }

    final familyLines = <_FamilyLine>[];
    for (final entry in families.entries) {
      final ps = entry.key.split('|');
      Offset anchor;
      if (ps.length == 2 && level[ps[0]] == level[ps[1]]) {
        pairLine(ps[0], ps[1]);
        final a = rect(ps[0]).center;
        final b = rect(ps[1]).center;
        anchor = Offset((a.dx + b.dx) / 2, a.dy);
      } else {
        final lowest = ps.map(rect).reduce((a, b) => a.bottom >= b.bottom ? a : b);
        anchor = lowest.bottomCenter;
      }
      final kids = entry.value.map(rect).toList();
      final rowTop = kids.map((r) => r.top).reduce(math.min);
      if (rowTop - c.generationGap / 2 <= anchor.dy) {
        // Gerações conflitantes: liga direto.
        for (final k in kids) {
          lines.add([anchor, k.topCenter]);
        }
        continue;
      }
      final f = _FamilyLine(anchor, kids, rowTop);
      final xs = [anchor.dx, ...kids.map((k) => k.center.dx)];
      f.minX = xs.reduce(math.min);
      f.maxX = xs.reduce(math.max);
      familyLines.add(f);
    }

    // Barras horizontais de famílias diferentes que se sobrepõem ficam em
    // alturas diferentes.
    const trackOffsets = [0.0, -12.0, 12.0, -24.0, 24.0];
    final byRow = <double, List<_FamilyLine>>{};
    for (final f in familyLines) {
      byRow.putIfAbsent(f.rowTop, () => []).add(f);
    }
    for (final row in byRow.values) {
      row.sort((a, b) => a.minX.compareTo(b.minX));
      final trackEnds = <double>[];
      for (final f in row) {
        var t = 0;
        while (t < trackEnds.length && trackEnds[t] >= f.minX - 6) {
          t++;
        }
        if (t == trackEnds.length) trackEnds.add(f.maxX);
        trackEnds[t] = f.maxX;
        f.track = t;
      }
    }

    for (final f in familyLines) {
      final busY = f.rowTop -
          c.generationGap / 2 +
          trackOffsets[f.track % trackOffsets.length];
      lines.add([f.anchor, Offset(f.anchor.dx, busY)]);
      if (f.maxX > f.minX) {
        lines.add([Offset(f.minX, busY), Offset(f.maxX, busY)]);
      }
      for (final k in f.children) {
        lines.add([Offset(k.center.dx, busY), k.topCenter]);
      }
    }
    return lines;
  }
}

/// Posições (esquerda) mais próximas de [desired], em ordem, sem que um bloco
/// encoste no seguinte: mínimos quadrados ponderados sob as restrições
/// `x[i+1] >= x[i] + widths[i] + gap`, resolvido como regressão isotônica
/// (pool adjacent violators).
List<double> isotonicPlacement(
  List<double> desired,
  List<double> weights,
  List<double> widths,
  double gap,
) {
  final n = desired.length;
  final shift = List<double>.filled(n, 0);
  for (var i = 1; i < n; i++) {
    shift[i] = shift[i - 1] + widths[i - 1] + gap;
  }
  final poolW = <double>[];
  final poolWY = <double>[];
  final poolSize = <int>[];
  for (var i = 0; i < n; i++) {
    poolW.add(weights[i]);
    poolWY.add(weights[i] * (desired[i] - shift[i]));
    poolSize.add(1);
    while (poolW.length >= 2) {
      final k = poolW.length - 1;
      if (poolWY[k - 1] / poolW[k - 1] <= poolWY[k] / poolW[k]) break;
      poolW[k - 1] += poolW[k];
      poolWY[k - 1] += poolWY[k];
      poolSize[k - 1] += poolSize[k];
      poolW.removeLast();
      poolWY.removeLast();
      poolSize.removeLast();
    }
  }
  final result = <double>[];
  for (var p = 0; p < poolW.length; p++) {
    final mean = poolWY[p] / poolW[p];
    for (var j = 0; j < poolSize[p]; j++) {
      result.add(mean + shift[result.length]);
    }
  }
  return result;
}
