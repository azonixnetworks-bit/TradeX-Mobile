import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradex_mobile/core/theme/tradex_theme.dart';
import 'package:tradex_mobile/features/auth/presentation/widgets/auth_form_components.dart';
import 'package:tradex_mobile/features/funded_advisor/presentation/funded_advisor_widgets.dart';

void main() {
  for (final theme in [TradeXTheme.light, TradeXTheme.dark]) {
    testWidgets(
      'shared card color reaches Auth and Funded in ${theme.brightness}',
      (tester) async {
        const color = Color(0xFF386B7F);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme.copyWith(
              cardTheme: theme.cardTheme.copyWith(color: color),
            ),
            home: const Scaffold(
              body: Column(
                children: [
                  TradeXAuthCard(child: Text('Auth')),
                  FundedCard(child: Text('Funded')),
                ],
              ),
            ),
          ),
        );

        for (final label in ['Auth', 'Funded']) {
          expect(
            find.ancestor(
              of: find.text(label),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Container &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).color == color,
              ),
            ),
            findsOneWidget,
          );
        }
      },
    );
  }
}
