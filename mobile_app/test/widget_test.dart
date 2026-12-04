import 'package:flutter_test/flutter_test.dart';
import 'package:lmaw9af_mobile/main.dart';

void main() {
  testWidgets('Lmaw9af Mobile App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const Lmaw9afMobileApp());
    expect(find.byType(Lmaw9afMobileApp), findsOneWidget);
  });
}
