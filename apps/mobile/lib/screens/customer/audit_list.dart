import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/theme.dart';

const _labels = {
  'name': 'Name', 'mobile': 'Mobile', 'address': 'Address', 'email': 'Email', 'is_active': 'Active', 'added_on': 'Date added',
  'amount': 'Amount', 'type': 'Type', 'occurred_at': 'Date', 'payment_mode': 'Mode', 'reference': 'Reference',
  'registration_name_1': 'Registration name 1', 'registration_name_2': 'Registration name 2',
  'notes': 'Notes', 'description': 'Description', 'due_at': 'Due', 'completed_at': 'Completed',
};

String _show(String key, Object? v) {
  if (v == null || v == '') return 'empty';
  if (key == 'amount') return formatMoney(v as num);
  if (key.endsWith('_at')) return formatDateTime(DateTime.parse('$v'));
  if (v is bool) return v ? 'yes' : 'no';
  return '$v'.replaceAll('_', ' ');
}

String _title(AuditEntry a) {
  final what = switch (a.entity) {
    'transaction' =>
      '${a.after['source'] == 'payment'
          ? 'Payment'
          : a.after['type'] == 'credit'
          ? 'Credit'
          : 'Debit'} of ${formatMoney(a.after['amount'] as num? ?? 0)}',
    'reminder' => 'Reminder',
    _ => 'Customer',
  };
  return '$what ${a.entity == 'customer' && a.action == 'created' ? 'added' : a.action}';
}

class AuditList extends StatelessWidget {
  const AuditList(this.items, {super.key});
  final List<AuditEntry> items;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, a) in items.indexed) ...[
        if (i > 0) const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_title(a), style: const TextStyle(fontWeight: FontWeight.w500)),
              if (a.action == 'updated')
                for (final MapEntry(:key, value: label) in _labels.entries)
                  if (a.before?[key] != a.after[key])
                    Text('$label: ${_show(key, a.before?[key])} → ${_show(key, a.after[key])}', style: const TextStyle(color: AppColors.muted)),
              Text(formatDateTime(a.at), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ],
          ),
        ),
      ],
    ],
  );
}
