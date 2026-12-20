import 'package:flutter_test/flutter_test.dart';

import 'package:contact_offline/main.dart';

void main() {
  testWidgets('App shows home placeholder', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Contacts Manager'), findsOneWidget);
  });
}
