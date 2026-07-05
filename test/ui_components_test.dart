import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizify/widgets/glow_widgets.dart';


void main() {
  group('UI Module - Component Widget Tests', () {
    
    testWidgets('GlowButton should display label and respond to tap', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: GlowButton(
            label: 'Submit',
            onTap: () => tapped = true,
          ),
        ),
      ));

      expect(find.text('Submit'), findsOneWidget);
      
      await tester.tap(find.byType(GlowButton));
      await tester.pumpAndSettle();
      
      expect(tapped, isTrue);
    });

    testWidgets('GlowButton should show CircularProgressIndicator when loading', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: GlowButton(
            label: 'Submit',
            isLoading: true,
          ),
        ),
      ));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Submit'), findsNothing);
    });

    testWidgets('GlowInput should update controller text', (tester) async {
      final ctrl = TextEditingController();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: GlowInput(
            hint: 'Enter Email',
            controller: ctrl,
          ),
        ),
      ));

      await tester.enterText(find.byType(TextField), 'test@example.com');
      expect(ctrl.text, 'test@example.com');
    });

    testWidgets('GlowBadge should display correct label and color', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: GlowBadge(
            label: 'Active',
            color: Colors.green,
          ),
        ),
      ));

      expect(find.text('Active'), findsOneWidget);
      final container = tester.widget<Container>(find.byType(Container).last);
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, Colors.green.withValues(alpha: 0.15));
    });

    testWidgets('StatCard should display value and label', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: StatCard(
            value: '45',
            label: 'Score',
            icon: Icons.star,
          ),
        ),
      ));

      expect(find.text('45'), findsOneWidget);
      expect(find.text('Score'), findsOneWidget);
      expect(find.byIcon(Icons.star), findsOneWidget);
    });
  });
}
