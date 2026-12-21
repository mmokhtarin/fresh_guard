import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/widgets/breach_banner.dart';

import '../helpers/incident_fakes.dart';

Widget wrap(Widget child, {double textScale = 1.0}) {
  return MaterialApp(
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: app!,
    ),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  testWidgets('TC-15: banner shows the breach code, room, readings and time', (
    tester,
  ) async {
    final incident = makeIncident(
      parameter: 'Temperature, Ethylene',
      peak: 6.8,
      summary: 'Temp 6.8°C (Max 4.0°C) · C2H4 12.4 ppm (Max 5.0 ppm)',
    );
    await tester.pumpWidget(wrap(BreachBanner(incident: incident)));

    expect(find.text('CRITICAL BREACH · #INC-1'), findsOneWidget);
    expect(find.text('Room A: Temp & C2H4 Breach'), findsOneWidget);
    expect(
      find.text('Temp 6.8°C (Max 4.0°C) · C2H4 12.4 ppm (Max 5.0 ppm)'),
      findsOneWidget,
    );
    expect(find.text('06:00 AM'), findsOneWidget);
  });

  testWidgets('TC-16: tapping Run AI Diagnosis opens the diagnosis callback', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      wrap(
        BreachBanner(
          incident: makeIncident(),
          onRunAiDiagnosis: () => opened++,
          onAcknowledge: () {},
        ),
      ),
    );

    await tester.tap(find.text('Run AI Diagnosis'));
    expect(opened, 1);
  });

  testWidgets('Acknowledge calls back and has a 48 dp touch target', (
    tester,
  ) async {
    var acknowledged = 0;
    await tester.pumpWidget(
      wrap(
        BreachBanner(
          incident: makeIncident(),
          onAcknowledge: () => acknowledged++,
        ),
      ),
    );

    final size = tester.getSize(
      find.widgetWithText(OutlinedButton, 'Acknowledge'),
    );
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));

    await tester.tap(find.text('Acknowledge'));
    expect(acknowledged, 1);
  });

  testWidgets('hides Run AI Diagnosis and disables Acknowledge when null', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(BreachBanner(incident: makeIncident())));

    expect(find.text('Run AI Diagnosis'), findsNothing);
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Acknowledge'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('layout holds at 200% text scale without overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        BreachBanner(
          incident: makeIncident(parameter: 'Temperature, Ethylene'),
          onAcknowledge: () {},
          onRunAiDiagnosis: () {},
        ),
        textScale: 2.0,
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Acknowledge'), findsOneWidget);
  });
}
