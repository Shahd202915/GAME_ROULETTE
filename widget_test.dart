import 'package:flutter_test/flutter_test.dart';
import 'package:game_roulette/main.dart';

void main() {
  testWidgets('Game Roulette app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const GameRouletteApp());

    expect(find.byType(GameRouletteApp), findsOneWidget);
  });
}
