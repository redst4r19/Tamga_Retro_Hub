import 'package:flutter/material.dart';

import '../../core/models/pilot_profile.dart';
import '../../core/theme/retro_theme.dart';

/// Crisp retro pixel-grid pilot helmet avatar widget with optional lock and
/// selection frames.
class PilotAvatarWidget extends StatelessWidget {
  const PilotAvatarWidget({
    super.key,
    required this.avatarId,
    this.size = 44.0,
    this.locked = false,
    this.selected = false,
  });

  final String avatarId;
  final double size;
  final bool locked;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final spec = avatarById(avatarId);
    final borderColor = selected
        ? RetroColors.amberGold
        : (locked ? RetroColors.borderSubtle : spec.accentColor.withAlpha(170));

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: RetroColors.background,
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(
          color: borderColor,
          width: selected ? 2.2 : 1.3,
        ),
        boxShadow: selected
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color.fromRGBO(245, 158, 11, 0.35),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.20),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CustomPaint(
              painter: _PixelPilotAvatarPainter(
                spec: spec,
                dimmed: locked,
              ),
            ),
            if (locked)
              Container(
                color: const Color.fromRGBO(9, 16, 30, 0.68),
                alignment: Alignment.center,
                child: Icon(
                  Icons.lock_rounded,
                  size: size * 0.42,
                  color: RetroColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PixelPilotAvatarPainter extends CustomPainter {
  const _PixelPilotAvatarPainter({
    required this.spec,
    required this.dimmed,
  });

  final PilotAvatarSpec spec;
  final bool dimmed;

  static const List<String> _rows = <String>[
    '....OOOOOOOO....',
    '...OAAAAAAAAO...',
    '..OPPPAPPPAPPO..',
    '.OPPPPAAPPPPPPO.',
    '.OPOOOOOOOOOOPO.',
    '.OOVVVVVVVVVVOO.',
    '.OOVHHVVVVVVVOO.',
    '.OOVVVVVVVVVVOO.',
    '..OOOOOOOOOOOO..',
    '..OPPPSSSSPPPO..',
    '...OPPSMMSSPO...',
    '....OOSMMSSO....',
    '...OOOPPPPPOO...',
    '..OAPPPPPPPPAO..',
    '.OAAAPPPPPPPAAO.',
    '.OOOOOOOOOOOOOO.',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;

    // Subtle dark-retro backdrop with diagonal accent glow.
    paint.color = const Color(0xFF0E1729);
    canvas.drawRect(Offset.zero & size, paint);
    paint.color = spec.accentColor.withAlpha(dimmed ? 20 : 38);
    canvas.drawRect(
      Rect.fromLTWH(0.0, size.height * 0.66, size.width, size.height * 0.34),
      paint,
    );

    final palette = <String, Color>{
      'O': const Color(0xFF09101E),
      'P': spec.primaryColor,
      'V': spec.visorColor,
      'A': spec.accentColor,
      'H': const Color(0xFFFFFFFF),
      'S': const Color(0xFF334155),
      'M': const Color(0xFF94A3B8),
    };

    final cellW = size.width / _rows.first.length;
    final cellH = size.height / _rows.length;

    for (var r = 0; r < _rows.length; r++) {
      final line = _rows[r];
      for (var c = 0; c < line.length; c++) {
        final key = line[c];
        if (key == '.') continue;
        final color = palette[key];
        if (color == null) continue;
        paint.color = dimmed ? color.withAlpha(110) : color;
        canvas.drawRect(
          Rect.fromLTWH(c * cellW, r * cellH, cellW + 0.35, cellH + 0.35),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelPilotAvatarPainter oldDelegate) {
    return oldDelegate.spec != spec || oldDelegate.dimmed != dimmed;
  }
}

/// Compact pill displaying a pilot's earned [PilotRank] tier and chevron emblem.
class PilotRankBadge extends StatelessWidget {
  const PilotRankBadge({
    super.key,
    required this.rank,
    this.compact = false,
  });

  final PilotRank rank;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6.0 : 9.0,
        vertical: compact ? 2.0 : 4.0,
      ),
      decoration: BoxDecoration(
        color: rank.accentColor.withAlpha(36),
        borderRadius: BorderRadius.circular(compact ? 6.0 : 12.0),
        border: Border.all(
          color: rank.accentColor.withAlpha(170),
          width: compact ? 0.9 : 1.1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.military_tech_rounded,
            size: compact ? 11.5 : 14.0,
            color: rank.accentColor,
          ),
          SizedBox(width: compact ? 3.0 : 4.5),
          Flexible(
            child: Text(
              rank.titleTr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: rank.accentColor,
                fontSize: compact ? 10.0 : 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: compact ? 0.2 : 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
