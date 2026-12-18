import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/constants/app_constants.dart';
import 'package:dementia_care/core/theme/app_colors.dart';

/// The cogne mark: an open circle of memories (green nodes on a blue arc)
/// linked to the person at the centre (the warm amber node).
///
/// Drawn in code so it is sharp at any size and adapts to dark mode; the same
/// geometry is used by tool/branding/make_icons.py for the app icons.
class CogneLogo extends StatelessWidget {
  const CogneLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${AppConstants.appName} logo',
        image: true,
        child: SizedBox.square(dimension: size, child: CustomPaint(painter: _CognePainter(dark: AppColors.dark))),
      );
}

/// Logo, name and tagline together, for the start screen.
class CogneWordmark extends StatelessWidget {
  const CogneWordmark({super.key, this.logoSize = 96});

  final double logoSize;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CogneLogo(size: logoSize),
        const SizedBox(height: 8),
        Text(
          AppConstants.appName,
          style: textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(AppConstants.appTagline, textAlign: TextAlign.center, style: textTheme.bodyLarge),
      ],
    );
  }
}

class _CognePainter extends CustomPainter {
  const _CognePainter({required this.dark});

  final bool dark;

  // Geometry in a 100 x 100 box (kept in step with make_icons.py).
  static const double radius = 34;
  static const double arcWidth = 4.2;
  static const double nodeRadius = 7;
  static const double centreRadius = 10.5;

  /// Node angles in degrees (0 = right, counter-clockwise), along the arc.
  static const List<double> nodes = [40, 100, 180, 260, 320];

  /// Nodes joined to the centre.
  static const List<double> links = [40, 180, 320];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    final c = Offset(size.width / 2, size.height / 2);
    Offset at(double deg) {
      final r = deg * math.pi / 180;
      return c + Offset(math.cos(r), -math.sin(r)) * radius * s;
    }

    final arcColor = dark ? const Color(0xFF8DBDF2) : const Color(0xFF5B9BE0);
    final linkColor = dark ? const Color(0xFF9AA5A1) : const Color(0xFF7B8784);
    final nodeFill = dark ? const Color(0xFF2E8A6C) : const Color(0xFF1F6E55);
    final nodeRing = dark ? const Color(0xFF9BE3C4) : const Color(0xFF7FD6B0);
    const centreFill = Color(0xFF7A3E0B);
    final centreRing = dark ? const Color(0xFFF0B45C) : const Color(0xFFD9932E);

    // The open circle: from the top-right node round to the bottom-right one.
    final arc = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = arcWidth * s;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: radius * s),
      -40 * math.pi / 180,
      -280 * math.pi / 180,
      false,
      arc,
    );

    final link = Paint()
      ..color = linkColor
      ..strokeWidth = 1.6 * s;
    for (final d in links) {
      canvas.drawLine(c, at(d), link);
    }

    for (final d in nodes) {
      canvas.drawCircle(at(d), nodeRadius * s, Paint()..color = nodeFill);
      canvas.drawCircle(
        at(d),
        nodeRadius * s,
        Paint()
          ..color = nodeRing
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * s,
      );
    }

    canvas.drawCircle(c, centreRadius * s, Paint()..color = centreFill);
    canvas.drawCircle(
      c,
      centreRadius * s,
      Paint()
        ..color = centreRing
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * s,
    );
  }

  @override
  bool shouldRepaint(_CognePainter old) => old.dark != dark;
}
