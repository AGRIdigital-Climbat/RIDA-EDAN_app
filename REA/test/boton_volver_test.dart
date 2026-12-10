import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rea/widgets/boton_volver.dart';

void main() {
  testWidgets('BotonVolver no se muestra en la pantalla raíz', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Center(child: Text('raíz')),
              Positioned(top: 8, left: 8, child: BotonVolver()),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Volver'), findsNothing);
  });

  testWidgets('BotonVolver aparece con ruta anterior y regresa', (
    tester,
  ) async {
    final navegador = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navegador,
        home: const Scaffold(body: Center(child: Text('raíz'))),
      ),
    );

    navegador.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          body: Stack(
            children: [
              Center(child: Text('detalle')),
              Positioned(top: 8, left: 8, child: BotonVolver()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Volver'), findsOneWidget);

    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();

    expect(find.text('raíz'), findsOneWidget);
    expect(find.text('Volver'), findsNothing);
  });
}
