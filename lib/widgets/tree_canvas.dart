import 'package:material_ui/material_ui.dart';

import '../layout/tree_layout.dart';
import '../models/family_tree.dart';
import 'person_card.dart';

/// A árvore inteira no tamanho real (sem zoom). Fica dentro de um
/// InteractiveViewer na tela e também é o que vira imagem na exportação.
class TreeCanvas extends StatelessWidget {
  const TreeCanvas({
    super.key,
    required this.tree,
    required this.layout,
    this.selectedId,
    this.onTapPerson,
  });

  final FamilyTree tree;
  final TreeLayout layout;
  final String? selectedId;
  final void Function(String personId)? onTapPerson;

  static const background = Color(0xFFFFFDF8);

  @override
  Widget build(BuildContext context) {
    final cfg = layout.config;
    final rootId = tree.effectiveRootId;
    return SizedBox.fromSize(
      size: layout.size,
      child: ColoredBox(
        color: background,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _LinesPainter(layout.lines)),
            ),
            for (final entry in layout.positions.entries)
              Positioned(
                left: entry.value.dx,
                top: entry.value.dy,
                child: GestureDetector(
                  onTap: onTapPerson == null ? null : () => onTapPerson!(entry.key),
                  child: PersonCard(
                    person: tree.people[entry.key]!,
                    width: cfg.cardWidth,
                    height: cfg.cardHeight,
                    isRoot: entry.key == rootId,
                    selected: entry.key == selectedId,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  _LinesPainter(this.lines);

  final List<List<Offset>> lines;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF8A96A3)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final line in lines) {
      if (line.length < 2) continue;
      final path = Path()..moveTo(line.first.dx, line.first.dy);
      for (final p in line.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) => !identical(old.lines, lines);
}
