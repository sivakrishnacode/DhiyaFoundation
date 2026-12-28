import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';

/// Both fields are empty when the user chose to type the details.
typedef PickedContact = ({String name, String mobile});

/// Null when the user goes back without choosing.
Future<PickedContact?> pickContact(BuildContext context) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<PickedContact>(fullscreenDialog: true, builder: (_) => const ContactPicker()),
);

/// The phone's contacts, one row per number. They are read on the device only;
/// nothing is uploaded except the customer the user saves.
class ContactPicker extends StatefulWidget {
  const ContactPicker({super.key});
  @override
  State<ContactPicker> createState() => _ContactPickerState();
}

class _ContactPickerState extends State<ContactPicker> with WidgetsBindingObserver {
  List<PickedContact>? _contacts;
  bool _denied = false, _failed = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Picks up access granted in the phone's settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _denied) _load(ask: false);
  }

  Future<void> _load({bool ask = true}) async {
    try {
      final permissions = FlutterContacts.permissions;
      final status = ask ? await permissions.request(PermissionType.read) : await permissions.check(PermissionType.read);
      if (status != PermissionStatus.granted && status != PermissionStatus.limited) {
        if (mounted) setState(() => _denied = true);
        return;
      }
      final found = await FlutterContacts.getAll(properties: {ContactProperty.phone});
      final rows = <PickedContact>{
        for (final c in found)
          for (final p in c.phones)
            if (Validate.mobile(Validate.contactMobile(p.number)) == null)
              (name: (c.displayName ?? '').trim(), mobile: Validate.contactMobile(p.number)),
      }.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (mounted) {
        setState(() {
          _contacts = rows;
          _denied = _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add customer')),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              decoration: const InputDecoration(hintText: 'Search name or number', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.brandSoft,
              child: Icon(Icons.edit_outlined, color: AppColors.brand),
            ),
            title: const Text('Enter details manually', style: TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => Navigator.pop(context, (name: '', mobile: '')),
          ),
          const Divider(),
          Expanded(child: _list()),
        ],
      ),
    ),
  );

  Widget _list() {
    if (_denied) {
      return SingleChildScrollView(
        child: EmptyState(
          icon: Icons.contacts_outlined,
          title: 'Contacts access is off',
          body: 'Allow contacts in the phone settings to choose a customer from your list.',
          action: OutlinedButton(onPressed: FlutterContacts.permissions.openSettings, child: const Text('Open settings')),
        ),
      );
    }
    if (_failed) {
      return SingleChildScrollView(
        child: EmptyState(
          icon: Icons.contacts_outlined,
          title: 'Contacts could not be loaded',
          body: 'Try again, or enter the details manually.',
          action: OutlinedButton(
            onPressed: () {
              setState(() => _failed = false);
              _load();
            },
            child: const Text('Try again'),
          ),
        ),
      );
    }
    final all = _contacts;
    if (all == null) return const SingleChildScrollView(child: Skeleton(rows: 6));
    final text = _search.trim().toLowerCase();
    final digits = text.replaceAll(RegExp(r'[\s()+-]'), '');
    final isNumber = RegExp(r'^\d+$').hasMatch(digits);
    final rows = [
      for (final c in all)
        if (c.name.toLowerCase().contains(text) || (isNumber && c.mobile.contains(digits))) c,
    ];
    if (rows.isEmpty) {
      return const SingleChildScrollView(
        child: EmptyState(icon: Icons.person_search_outlined, title: 'No contacts found', body: 'Try another name, or enter the details manually.'),
      );
    }
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final c = rows[i];
        final title = c.name.isEmpty ? c.mobile : c.name;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: AppColors.brandSoft,
            child: Text(title.characters.first.toUpperCase(), style: const TextStyle(color: AppColors.brand, fontWeight: FontWeight.w600)),
          ),
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(c.mobile),
          onTap: () => Navigator.pop(context, c),
        );
      },
    );
  }
}
