import 'package:flutter/material.dart';

class ContactDetailScreen extends StatelessWidget {
  final int contactId;

  const ContactDetailScreen({super.key, required this.contactId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contact detail')),
      body: Center(child: Text('Detail for contact #$contactId')),
    );
  }
}
