import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models.dart';
import '../core/validators.dart';
import '../widgets/common.dart';

/// Adds a customer, then opens the new ledger ready for the first entry.
Future<void> addCustomer(BuildContext context) async {
  final id = await showForm<String>(context, title: 'Add customer', child: const CustomerForm());
  if (id != null && context.mounted) await context.push('/customers/$id?tab=ledger');
}

class CustomerForm extends ConsumerStatefulWidget {
  const CustomerForm({super.key, this.customer});
  final Customer? customer;
  @override
  ConsumerState<CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends ConsumerState<CustomerForm> with SheetForm {
  late final _name = TextEditingController(text: widget.customer?.name);
  late final _mobile = TextEditingController(text: widget.customer?.mobile);
  late final _address = TextEditingController(text: widget.customer?.address);
  late final _email = TextEditingController(text: widget.customer?.email);

  @override
  void dispose() {
    for (final c in [_name, _mobile, _address, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final email = _email.text.trim();
    final values = {
      'name': _name.text.trim(),
      'mobile': Validate.cleanMobile(_mobile.text),
      'address': _address.text.trim(),
      'email': email.isEmpty ? null : email,
    };
    final existing = widget.customer;
    submit<String?>((api) async {
      if (existing == null) return api.createCustomer(values);
      await api.updateCustomer(existing.id, values);
      return null;
    }, done: existing == null ? 'Customer added' : 'Customer updated');
  }

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      children: [
        LabeledField(
          'Customer name',
          child: TextFormField(
            controller: _name,
            autofocus: widget.customer == null,
            maxLength: 100,
            decoration: const InputDecoration(counterText: ''),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: Validate.name,
          ),
        ),
        LabeledField(
          'Mobile number',
          child: TextFormField(controller: _mobile, keyboardType: TextInputType.phone, textInputAction: TextInputAction.next, validator: Validate.mobile),
        ),
        LabeledField(
          'Address',
          child: TextFormField(controller: _address, maxLength: 300, minLines: 1, maxLines: 3, decoration: const InputDecoration(counterText: '')),
        ),
        LabeledField(
          'Email (optional)',
          child: TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false, validator: Validate.optionalEmail),
        ),
        saveButton(widget.customer == null ? 'Add customer' : 'Save changes', _save),
      ],
    ),
  );
}
