import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/contact.dart';
import '../providers/contact_list_provider.dart';
import '../providers/providers.dart';

class ContactFormScreen extends ConsumerStatefulWidget {
  final int? contactId;

  const ContactFormScreen({super.key, this.contactId});

  bool get isEdit => contactId != null;

  @override
  ConsumerState<ContactFormScreen> createState() => _ContactFormScreenState();
}

class _ContactFormScreenState extends ConsumerState<ContactFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _isSaving = false;
  bool _loadedExisting = false;
  Contact? _existingContact;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _fillForm(Contact? contact) {
    if (_loadedExisting || contact == null) return;
    _loadedExisting = true;
    _existingContact = contact;
    _firstNameController.text = contact.firstName;
    _lastNameController.text = contact.lastName;
    _emailController.text = contact.email;
    _phoneController.text = contact.phone;
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Name is required';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Email is required';
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(text)) return 'Enter a valid email';
    return null;
  }

  String? _validatePhone(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Phone is required';
    final phoneRegex = RegExp(r'^[0-9+()\-\s]{7,}$');
    if (!phoneRegex.hasMatch(text)) return 'Enter a valid phone number';
    return null;
  }

  Future<void> _save() async {
    if (_isSaving) return; // prevent double-tap
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final repo = ref.read(contactRepositoryProvider);

      if (widget.isEdit) {
        final existing = _existingContact;
        if (existing == null) {
          throw Exception('Contact not loaded');
        }
        final updated = existing.copyWith(
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim(),
        );
        await repo.updateContact(updated);
        ref.invalidate(contactDetailProvider(existing.id));
      } else {
        await repo.createContact(
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim(),
        );
      }

      await ref.read(contactListProvider.notifier).loadFromLocal();

      if (mounted) {
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save contact. Please try again.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // If editing, load existing contact and fill the form once.
    if (widget.isEdit) {
      final contactAsync = ref.watch(contactDetailProvider(widget.contactId!));
      contactAsync.whenData(_fillForm);

      if (contactAsync.isLoading && !_loadedExisting) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit contact')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }

      if (contactAsync.hasError && !_loadedExisting) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit contact')),
          body: const Center(child: Text('Could not load contact.')),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Edit contact' : 'Create contact'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: ListView(
                children: [
              TextFormField(
                controller: _firstNameController,
                decoration: const InputDecoration(labelText: 'First name'),
                validator: _validateName,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _lastNameController,
                decoration: const InputDecoration(labelText: 'Last name'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: _validateEmail,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Phone'),
                validator: _validatePhone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ),
              ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
