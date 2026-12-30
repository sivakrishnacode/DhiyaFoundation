import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../core/files.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';
import 'attachment_widgets.dart';
import 'contact_picker.dart';

/// Chooses a contact, adds the customer with an optional first entry and files, then opens the ledger.
Future<void> addCustomer(BuildContext context) async {
  final contact = await pickContact(context);
  if (contact == null || !context.mounted) return;
  final id = await showForm<String>(context, title: 'Add customer', child: CustomerForm(contact: contact));
  if (id != null && context.mounted) await context.push('/customers/$id?tab=ledger');
}

class CustomerForm extends ConsumerStatefulWidget {
  const CustomerForm({super.key, this.customer, this.contact});
  final Customer? customer;
  final PickedContact? contact;
  @override
  ConsumerState<CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends ConsumerState<CustomerForm> with SheetForm {
  late final _name = TextEditingController(text: widget.customer?.name ?? widget.contact?.name);
  late final _mobile = TextEditingController(text: widget.customer?.mobile ?? widget.contact?.mobile);
  late final _description = TextEditingController(text: widget.customer?.description);
  final _amount = TextEditingController();
  final _requestId = const Uuid().v4();
  DateTime _at = DateTime.now();
  late DateTime _addedOn = widget.customer?.addedOn ?? today();
  bool _isCredit = false;
  final _files = <PickedFile>[];

  // What an earlier attempt already saved, so pressing save again only finishes the rest.
  String? _savedId;
  String? _entryId;
  bool get _entrySaved => _entryId != null;

  @override
  void dispose() {
    for (final c in [_name, _mobile, _description, _amount]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final values = {
      'name': _name.text.trim(),
      'mobile': Validate.cleanMobile(_mobile.text),
      'description': _description.text.trim(),
      // A new customer belongs to the month of the date chosen here, also without an amount.
      'added_on': isoDay(widget.customer == null ? toIst(_at) : _addedOn),
    };
    final amount = Validate.cleanAmount(_amount.text);
    final existing = widget.customer;
    submit<String?>((api) async {
      if (existing != null) {
        await api.updateCustomer(existing.id, values);
        return null;
      }
      final revision = ref.read(revisionProvider.notifier);
      if (_savedId case final id?) {
        await api.updateCustomer(id, values);
      } else {
        _savedId = await api.createCustomer(values);
        revision.bump();
      }
      final id = _savedId!;
      if (amount.isNotEmpty && !_entrySaved) {
        _entryId = await api.createEntry({
          'customer_id': id,
          'type': _isCredit ? 'credit' : 'debit',
          'source': 'entry',
          'amount': amount,
          'occurred_at': _at.toUtc().toIso8601String(),
          'notes': _description.text.trim(),
        }, _requestId);
      }
      for (final f in [..._files]) {
        await api.uploadAttachment(id, f, entryId: _entryId);
        _files.remove(f);
      }
      return id;
    }, done: existing == null ? 'Customer added' : 'Customer updated');
  }

  Future<void> _chooseContact() async {
    final c = await pickContact(context);
    if (c == null || c.mobile.isEmpty || !mounted) return;
    _name.text = c.name;
    _mobile.text = c.mobile;
  }

  /// Only for a new customer. Entries are added from the ledger after that.
  List<Widget> _firstEntry() => [
    LabeledField(
      'Amount (optional)',
      child: TextFormField(
        controller: _amount,
        enabled: !saving && !_entrySaved,
        autofocus: widget.contact?.name.isNotEmpty ?? false,
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(prefixText: '₹ '),
        validator: Validate.optionalAmount,
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('You gave')),
          ButtonSegment(value: true, label: Text('You got')),
        ],
        selected: {_isCredit},
        onSelectionChanged: saving || _entrySaved ? null : (v) => setState(() => _isCredit = v.first),
      ),
    ),
    IgnorePointer(
      ignoring: saving || _entrySaved,
      child: LabeledField('Date and time', child: DateTimeField(value: _at, onChanged: (v) => setState(() => _at = v))),
    ),
    FileField(_files, enabled: !saving, onChanged: () => setState(() {})),
  ];

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.customer == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.contacts_outlined, size: 18),
              label: const Text('Choose from contacts'),
              onPressed: saving ? null : _chooseContact,
            ),
          ),
        LabeledField(
          'Customer name',
          child: TextFormField(
            controller: _name,
            autofocus: widget.contact?.name.isEmpty ?? false,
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
        if (widget.customer == null)
          ..._firstEntry()
        else
          LabeledField('Date added', child: DayField(value: _addedOn, onChanged: (v) => setState(() => _addedOn = v))),
        LabeledField(
          'Description (optional)',
          child: TextFormField(controller: _description, maxLength: 500, minLines: 1, maxLines: 3, decoration: const InputDecoration(counterText: '')),
        ),
        saveButton(widget.customer == null ? 'Add customer' : 'Save changes', _save),
      ],
    ),
  );
}
