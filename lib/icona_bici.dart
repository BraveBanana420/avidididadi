import 'package:flutter/material.dart';

/// Una bici da strada (telaio a diamante, manubrio a corna, sella alta) al
/// posto della bici da città di Material, che non ha una bici sportiva.
/// Prende misura e colore da [IconTheme], come [Icon]. [piena]: ruote piene
/// (sensore collegato); vuota: solo il contorno (non collegato).
class IconaBiciStrada extends StatelessWidget {
  final bool piena;
  final double? size;
  final Color? color;
  const IconaBiciStrada({super.key, this.piena = true, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final tema = IconTheme.of(context);
    final lato = size ?? tema.size ?? 24;
    final colore =
        color ?? tema.color ?? Theme.of(context).colorScheme.onSurface;
    return Semantics(
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: lato,
        child: CustomPaint(painter: _BiciStrada(colore, piena)),
      ),
    );
  }
}

class _BiciStrada extends CustomPainter {
  final Color colore;
  final bool piena;
  _BiciStrada(this.colore, this.piena);

  @override
  void paint(Canvas canvas, Size size) {
    // Disegnata su una griglia di 24, come le icone di Material.
    canvas.scale(size.width / 24, size.height / 24);
    final tratto = Paint()
      ..color = colore
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Ruote un po' più basse e piccole e manubrio più alto: tra le corna
    // del manubrio e la ruota davanti resta sempre un po' di vuoto.
    const dietro = Offset(5.1, 17.2);
    const davanti = Offset(18.9, 17.2);
    const r = 3.9;
    if (piena) {
      final fondo = Paint()..color = colore.withValues(alpha: 0.3);
      canvas.drawCircle(dietro, r, fondo);
      canvas.drawCircle(davanti, r, fondo);
    }
    canvas.drawCircle(dietro, r, tratto);
    canvas.drawCircle(davanti, r, tratto);

    const movimento = Offset(10.8, 17.2); // dove si attaccano i pedali
    const sotto = Offset(9, 9.8); // tubo sella, sotto la sella
    const sterzo = Offset(16, 9.2); // in cima allo sterzo
    const forcella = Offset(16.6, 11.2);
    final telaio = Path()
      ..moveTo(dietro.dx, dietro.dy)
      ..lineTo(movimento.dx, movimento.dy)
      ..lineTo(sotto.dx, sotto.dy)
      ..lineTo(dietro.dx, dietro.dy)
      ..moveTo(sotto.dx, sotto.dy)
      ..lineTo(sterzo.dx, sterzo.dy)
      ..lineTo(forcella.dx, forcella.dy)
      ..lineTo(movimento.dx, movimento.dy)
      ..moveTo(forcella.dx, forcella.dy)
      ..lineTo(davanti.dx, davanti.dy)
      // Reggisella e sella, più alta del manubrio.
      ..moveTo(sotto.dx, sotto.dy)
      ..lineTo(8.5, 7)
      ..moveTo(6.8, 6.8)
      ..lineTo(10.2, 6.8)
      // Attacco e manubrio a corna: avanti, giù e di nuovo indietro, corto.
      ..moveTo(sterzo.dx, sterzo.dy)
      ..lineTo(18.2, 8.1)
      ..quadraticBezierTo(20, 7.9, 19.9, 9.3)
      ..quadraticBezierTo(19.8, 10.2, 18.7, 10.1);
    canvas.drawPath(telaio, tratto);
  }

  @override
  bool shouldRepaint(_BiciStrada old) =>
      old.colore != colore || old.piena != piena;
}
