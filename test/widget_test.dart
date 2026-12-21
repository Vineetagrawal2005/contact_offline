import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:contact_offline/domain/entities/contact.dart';
import 'package:contact_offline/domain/repositories/contact_repository.dart';
import 'package:contact_offline/presentation/providers/providers.dart';
import 'package:contact_offline/presentation/screens/contact_list_screen.dart';

class MockContactRepository extends Mock implements ContactRepository {}

void main() {
  testWidgets('Contact list shows contacts from local database',
      (WidgetTester tester) async {
    final repo = MockContactRepository();
    when(() => repo.getLocalContacts()).thenAnswer(
      (_) async => const [
        Contact(
          id: 1,
          firstName: 'John',
          lastName: 'Doe',
          email: 'john@example.com',
          phone: '12345',
          image: '',
          syncStatus: SyncStatus.synced,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [contactRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: ContactListScreen()),
      ),
    );

    // Let loadInitial() finish.
    await tester.pump();
    await tester.pump();

    expect(find.text('John Doe'), findsOneWidget);
    expect(find.textContaining('john@example.com'), findsOneWidget);
    expect(find.textContaining('12345'), findsOneWidget);
  });
}
