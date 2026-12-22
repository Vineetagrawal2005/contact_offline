import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/contact.dart';
import '../providers/contact_list_provider.dart';
import '../providers/providers.dart';

class ContactListScreen extends ConsumerStatefulWidget {
  const ContactListScreen({super.key});

  @override
  ConsumerState<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends ConsumerState<ContactListScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);

    // Load contacts after the first frame.
    Future.microtask(() {
      ref.read(contactListProvider.notifier).loadInitial();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      ref.read(contactListProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    // Debounce: wait 350ms after the user stops typing.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(contactListProvider.notifier).search(value);
    });
  }

  Future<void> _onRefresh() async {
    await ref.read(contactListProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(contactListProvider);

    // Keep search field in sync when search is cleared programmatically.
    if (!state.isSearchMode && _searchController.text.isNotEmpty) {
      _searchController.clear();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Retry failed sync',
            onPressed: () async {
              await ref.read(syncServiceProvider).retryFailed();
              await ref.read(contactListProvider.notifier).loadFromLocal();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: RefreshIndicator(
              onRefresh: _onRefresh,
              child: _buildList(state),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await context.push('/contacts/new');
          await ref.read(contactListProvider.notifier).loadFromLocal();
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSearchField(ContactListState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        decoration: InputDecoration(
          hintText: 'Search by name or email',
          prefixIcon: const Icon(Icons.search),
          isDense: true,
          suffixIcon: state.searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    _onSearchChanged('');
                  },
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildList(ContactListState state) {
    // Initial loading (no data yet)
    if (state.isLoading && state.contacts.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _buildSearchField(state),
          const SizedBox(height: 120),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    // Error with no cached data
    if (state.errorMessage != null && state.contacts.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _buildSearchField(state),
          const SizedBox(height: 80),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(state.errorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    ref.read(contactListProvider.notifier).loadInitial();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Empty state
    if (state.contacts.isEmpty) {
      final message = state.isSearchMode
          ? 'No contacts match your search.'
          : 'No contacts found.\nIf you are offline, connect to internet and pull to refresh.';
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _buildSearchField(state),
          const SizedBox(height: 120),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(message, textAlign: TextAlign.center),
          ),
        ],
      );
    }

    // Loaded list (search field is the first item)
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: state.contacts.length + 2, // +1 search field, +1 footer
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildSearchField(state);
        }

        final contactIndex = index - 1;
        if (contactIndex == state.contacts.length) {
          return _buildFooter(state);
        }

        final contact = state.contacts[contactIndex];
        return _ContactRow(
          contact: contact,
          onTap: () async {
            await context.push('/contacts/${contact.id}');
            await ref.read(contactListProvider.notifier).loadFromLocal();
          },
        );
      },
    );
  }

  Widget _buildFooter(ContactListState state) {
    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (state.errorMessage != null && !state.isSearchMode) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(state.errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                ref.read(contactListProvider.notifier).loadMore();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (!state.hasMore && !state.isSearchMode) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('No more contacts')),
      );
    }

    return const SizedBox(height: 24);
  }
}

class _ContactRow extends StatelessWidget {
  final Contact contact;
  final VoidCallback onTap;

  const _ContactRow({required this.contact, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = contact.fullName;
    final email = contact.email.trim().isEmpty ? 'No email' : contact.email;
    final phone = contact.phone.trim().isEmpty ? 'No phone' : contact.phone;
    final imageUrl = contact.image.trim();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          radius: 24,
          backgroundImage: imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
          child: imageUrl.isEmpty ? const Icon(Icons.person) : null,
        ),
        title: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '$email\n$phone',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        isThreeLine: true,
        trailing: _SyncBadge(status: contact.syncStatus),
        onTap: onTap,
      ),
    );
  }
}

class _SyncBadge extends StatelessWidget {
  final SyncStatus status;

  const _SyncBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      SyncStatus.synced => 'Synced',
      SyncStatus.pending => 'Pending',
      SyncStatus.failed => 'Failed',
    };

    final color = switch (status) {
      SyncStatus.synced => Colors.green,
      SyncStatus.pending => Colors.orange,
      SyncStatus.failed => Colors.red,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
