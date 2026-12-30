import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'psc_theme.dart';

class PscAtmosphere extends StatelessWidget {
  const PscAtmosphere({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.45, 0.9),
                radius: 1.1,
                colors: <Color>[Color(0xFF194344), pscBackground, pscInset],
                stops: <double>[0, 0.60, 1],
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.35, -0.8),
                  radius: 0.65,
                  colors: <Color>[Color(0x402C9694), Color(0x002C9694)],
                ),
              ),
            ),
          ),
        ),
        BackdropGroup(child: child),
      ],
    );
  }
}

class PscGlassPanel extends StatelessWidget {
  const PscGlassPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(12));
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x50000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter.grouped(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: radius,
              border: Border.fromBorderSide(
                BorderSide(color: Color(0xFF6C8C82)),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xD0385250),
                  Color(0xEB202F2C),
                  Color(0xEC34433B),
                ],
                stops: <double>[0, 0.62, 1],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class PscFacetedHeader extends StatelessWidget {
  const PscFacetedHeader({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: pscInset,
        child: CustomPaint(
          painter: const _HeaderFacets(),
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
  }
}

class _HeaderFacets extends CustomPainter {
  const _HeaderFacets();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final glow = const LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[pscInset, Color(0xFF254442), pscInset],
      stops: <double>[0.18, 0.65, 1],
    );
    canvas.drawRect(rect, Paint()..shader = glow.createShader(rect));

    final a = Offset(size.width * 0.52, 0);
    final b = Offset(size.width * 0.66, 0);
    final c = Offset(size.width * 0.83, 0);
    final d = Offset(size.width * 0.70, size.height * 0.55);
    final e = Offset(size.width * 0.57, size.height);
    final f = Offset(size.width * 0.80, size.height);
    final outline = Paint()
      ..color = const Color(0x80648F86)
      ..strokeWidth = 1;
    canvas.drawPath(
      Path()..addPolygon(<Offset>[b, d, f], true),
      Paint()..color = const Color(0x38D9B08C),
    );
    for (final vertex in <Offset>[a, b, c, e, f]) {
      canvas.drawLine(d, vertex, outline);
    }
    canvas.drawLine(e, a, outline);
    canvas.drawLine(f, c, outline);
    canvas.drawLine(b, f, outline);
  }

  @override
  bool shouldRepaint(_HeaderFacets oldDelegate) => false;
}
