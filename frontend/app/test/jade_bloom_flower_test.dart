import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siao/core/widgets/jade_bloom_flower.dart';

void main() {
  testWidgets('renders the Jade bloom flower with all parts', (tester) async {
    final key = GlobalKey<JadeBloomFlowerState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: JadeBloomFlower(key: key),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1200));

    expect(find.byType(JadeBloomFlower), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('✦'), findsOneWidget);
    expect(find.text('✧'), findsOneWidget);

    key.currentState!.bloom();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}
