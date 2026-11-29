import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/content/models.dart';

/// Deity display pic. Pack art when bundled; otherwise the god's face cut
/// from their own sanctum plate (`assets/plates/<god>_face.jpg`, founder
/// report 29 Nov 2026: every god shows theirs, as Ayyappa does). A god whose
/// plate has not landed yet (Subrahmanya) shows a gold medallion with the
/// Telugu initial until the file is added; no code change is needed then.
class DeityAvatar extends StatelessWidget {
  const DeityAvatar({super.key, required this.deity, this.size = 56});
  final DeityPack deity;
  final double size;

  /// The display pic file for god [id] (may not be bundled yet).
  static String faceAsset(String id) => 'assets/plates/${id}_face.jpg';

  @override
  Widget build(BuildContext context) {
    if (deity.icon.isAsset) {
      return ClipOval(child: Image.asset(deity.icon.assetPath, width: size, height: size, fit: BoxFit.cover));
    }
    return Container(
      key: ValueKey('deity-avatar-${deity.id}'),
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Color(deity.accentColor), width: size * 0.04)),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(faceAsset(deity.id), width: size, height: size, fit: BoxFit.cover,
          errorBuilder: (context, _, _) => _medallion()),
    );
  }

  Widget _medallion() {
    final primary = Color(deity.primaryColor);
    final accent = Color(deity.accentColor);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [Color.lerp(primary, Colors.white, 0.15)!, primary]),
        border: Border.all(color: accent, width: size * 0.05),
        boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: size * 0.2)],
      ),
      alignment: Alignment.center,
      child: Text(
        deity.idolGlyph,
        style: TextStyle(
          fontFamily: K.teluguSerif,
          color: K.goldSoft,
          fontSize: size * (deity.idolGlyph.length > 1 ? 0.34 : 0.44),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
