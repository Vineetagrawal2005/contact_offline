import 'package:go_router/go_router.dart';

import '../screens/contact_detail_screen.dart';
import '../screens/contact_form_screen.dart';
import '../screens/contact_list_screen.dart';

/// App routes.
///
/// - /                : contact list
/// - /contacts/new    : create contact
/// - /contacts/:id    : contact detail
/// - /contacts/:id/edit : edit contact
final GoRouter appRouter = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const ContactListScreen(),
      routes: [
        GoRoute(
          path: 'contacts/new',
          builder: (context, state) => const ContactFormScreen(),
        ),
        GoRoute(
          path: 'contacts/:id',
          builder: (context, state) {
            final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
            return ContactDetailScreen(contactId: id);
          },
          routes: [
            GoRoute(
              path: 'edit',
              builder: (context, state) {
                final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
                return ContactFormScreen(contactId: id);
              },
            ),
          ],
        ),
      ],
    ),
  ],
);
