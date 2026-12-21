import 'package:flutter/material.dart';

class ContactFormScreen extends StatelessWidget {
  final int? contactId;

  const ContactFormScreen({super.key, this.contactId});

  bool get isEdit => contactId != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit contact' : 'Create contact')),
      body: Center(
        child: Text(isEdit ? 'Edit form for #$contactId' : 'Create form'),
      ),
    );
  }
}
