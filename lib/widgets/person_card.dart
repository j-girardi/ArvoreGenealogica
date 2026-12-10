import 'package:material_ui/material_ui.dart';

import '../models/person.dart';

class GenderColors {
  static Color border(Gender g) => switch (g) {
        Gender.male => const Color(0xFF3B7DD8),
        Gender.female => const Color(0xFFD8578A),
        Gender.other => const Color(0xFF7E8A97),
      };

  static Color fill(Gender g) => switch (g) {
        Gender.male => const Color(0xFFEAF2FC),
        Gender.female => const Color(0xFFFCEDF3),
        Gender.other => const Color(0xFFF1F3F5),
      };
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.person, this.radius = 22});

  final Person person;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = GenderColors.border(person.gender);
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.18),
      foregroundImage:
          person.photo == null ? null : MemoryImage(person.photo!),
      child: Text(
        person.initials,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.75,
        ),
      ),
    );
  }
}

/// Cartão de uma pessoa no desenho da árvore. Usa cores fixas (e não as do
/// tema) para que a imagem exportada fique igual à tela.
class PersonCard extends StatelessWidget {
  const PersonCard({
    super.key,
    required this.person,
    required this.width,
    required this.height,
    this.isRoot = false,
    this.selected = false,
  });

  final Person person;
  final double width;
  final double height;
  final bool isRoot;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final border = GenderColors.border(person.gender);
    final life = person.lifeSpan;
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: GenderColors.fill(person.gender),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: selected ? 3 : 1.5),
        boxShadow: const [
          BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          PersonAvatar(person: person),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name.isEmpty ? 'Sem nome' : person.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1F2933),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    height: 1.15,
                  ),
                ),
                if (life.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    life,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF52606D), fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
          if (isRoot)
            const Padding(
              padding: EdgeInsets.only(left: 2),
              child: Icon(Icons.star_rounded, size: 16, color: Color(0xFFE0A800)),
            ),
        ],
      ),
    );
  }
}
