import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/contact.dart';
import '../../domain/errors/failures.dart';
import 'providers.dart';

class ContactListState {
  final List<Contact> contacts;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
  final String searchQuery;

  const ContactListState({
    this.contacts = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.errorMessage,
    this.searchQuery = '',
  });

  bool get isSearchMode => searchQuery.trim().isNotEmpty;

  ContactListState copyWith({
    List<Contact>? contacts,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearError = false,
    String? searchQuery,
  }) {
    return ContactListState(
      contacts: contacts ?? this.contacts,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class ContactListNotifier extends Notifier<ContactListState> {
  static const int pageSize = 20;

  // Used to ignore stale search responses.
  int _searchRequestId = 0;

  @override
  ContactListState build() {
    return const ContactListState();
  }

  /// Loads contacts from local DB. If local DB is empty, tries to fetch page 1.
  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repo = ref.read(contactRepositoryProvider);
      final local = await repo.getLocalContacts();
      if (local.isNotEmpty) {
        state = state.copyWith(
          contacts: local,
          isLoading: false,
          hasMore: local.length >= pageSize,
        );
        return;
      }

      // No local cache: fetch first page from API, then read local DB.
      final fetched = await repo.syncContactsPage(limit: pageSize, skip: 0);
      final refreshed = await repo.getLocalContacts();
      state = state.copyWith(
        contacts: refreshed,
        isLoading: false,
        hasMore: fetched == pageSize,
      );
    } on Failure catch (e) {
      // If API fails but we have no cache, show error state.
      final repo = ref.read(contactRepositoryProvider);
      final local = await repo.getLocalContacts();
      state = state.copyWith(
        contacts: local,
        isLoading: false,
        errorMessage: local.isEmpty ? e.message : null,
        hasMore: local.length >= pageSize,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Something went wrong. Please try again.',
      );
    }
  }

  /// Pull-to-refresh: re-sync page 1 from API, then read local DB.
  Future<void> refresh() async {
    // During search we just re-run the local search.
    if (state.isSearchMode) {
      await search(state.searchQuery);
      return;
    }

    state = state.copyWith(clearError: true);
    try {
      final repo = ref.read(contactRepositoryProvider);
      await repo.refreshContacts(limit: pageSize);
      final local = await repo.getLocalContacts();
      state = state.copyWith(
        contacts: local,
        isLoading: false,
        hasMore: local.length >= pageSize,
      );
    } on Failure catch (e) {
      final repo = ref.read(contactRepositoryProvider);
      final local = await repo.getLocalContacts();
      state = state.copyWith(
        contacts: local,
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Something went wrong. Please try again.',
      );
    }
  }

  /// Loads next page from API and saves to local DB, then reads local DB.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    if (state.isSearchMode) return; // no pagination during local search

    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final repo = ref.read(contactRepositoryProvider);
      final skip = state.contacts.length;
      final fetched = await repo.syncContactsPage(limit: pageSize, skip: skip);
      final local = await repo.getLocalContacts();
      state = state.copyWith(
        contacts: local,
        isLoadingMore: false,
        hasMore: fetched == pageSize,
      );
    } on Failure catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: 'Something went wrong. Please try again.',
      );
    }
  }

  /// Reloads the list from local DB only (no API call).
  Future<void> loadFromLocal() async {
    final repo = ref.read(contactRepositoryProvider);
    final local = await repo.getLocalContacts();
    state = state.copyWith(
      contacts: local,
      isLoading: false,
      isLoadingMore: false,
      hasMore: local.length >= pageSize,
      clearError: true,
      searchQuery: '',
    );
  }

  /// Searches contacts locally by name/email.
  /// Uses request id so old (slow) results cannot replace newer ones.
  Future<void> search(String query) async {
    final trimmed = query.trim();
    state = state.copyWith(searchQuery: query, clearError: true);

    if (trimmed.isEmpty) {
      // Search cleared: show normal local list again.
      _searchRequestId++;
      final repo = ref.read(contactRepositoryProvider);
      final local = await repo.getLocalContacts();
      state = state.copyWith(
        contacts: local,
        isLoading: false,
        hasMore: local.length >= pageSize,
      );
      return;
    }

    final requestId = ++_searchRequestId;
    state = state.copyWith(isLoading: true);

    final repo = ref.read(contactRepositoryProvider);
    final results = await repo.searchLocalContacts(trimmed);

    // Ignore stale response.
    if (requestId != _searchRequestId) return;

    state = state.copyWith(
      contacts: results,
      isLoading: false,
      hasMore: false, // local search returns full matches
    );
  }
}

final contactListProvider =
    NotifierProvider<ContactListNotifier, ContactListState>(
  ContactListNotifier.new,
);
