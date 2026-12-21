import 'dart:async';

import 'package:contact_offline/domain/entities/contact.dart';
import 'package:contact_offline/domain/repositories/contact_repository.dart';
import 'package:contact_offline/presentation/providers/providers.dart';
import 'package:contact_offline/presentation/screens/contact_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockContactRepository extends Mock implements ContactRepository {}

void main() {
  testWidgets('shows validation error when name is empty', (tester) async {
    final repo = MockContactRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [contactRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: ContactFormScreen()),
      ),
    );

    // Tap save without entering a name.
    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(find.text('Name is required'), findsOneWidget);
    verifyNever(() => repo.createContact(
          firstName: any(named: 'firstName'),
          lastName: any(named: 'lastName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
        ));
  });

  testWidgets('Save cannot be tapped twice while saving', (tester) async {
    final repo = MockContactRepository();
    final completer = Completer<Contact>();

    when(() => repo.createContact(
          firstName: any(named: 'firstName'),
          lastName: any(named: 'lastName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
        )).thenAnswer((_) => completer.future);

    when(() => repo.getLocalContacts()).thenAnswer((_) async => []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [contactRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ContactFormScreen(),
                    ),
                  );
                },
                child: const Text('Open form'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'First name'), 'Jane');
    await tester.enterText(find.widgetWithText(TextFormField, 'Last name'), 'Doe');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'), 'jane@example.com');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone'), '1234567890');

    // Tap save twice quickly.
    await tester.tap(find.text('Save'));
    await tester.pump(); // starts saving (button disabled)
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump();

    // createContact should be called only once.
    verify(() => repo.createContact(
          firstName: any(named: 'firstName'),
          lastName: any(named: 'lastName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
        )).called(1);

    // Complete the future so the test can finish cleanly.
    completer.complete(
      const Contact(
        id: -1,
        firstName: 'Jane',
        lastName: 'Doe',
        email: 'jane@example.com',
        phone: '1234567890',
        image: '',
        syncStatus: SyncStatus.pending,
      ),
    );
    await tester.pumpAndSettle();
  });
}
