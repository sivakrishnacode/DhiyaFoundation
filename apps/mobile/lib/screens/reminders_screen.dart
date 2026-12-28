import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models.dart';
import '../core/providers.dart';
import '../widgets/common.dart';
import 'reminder_widgets.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});
  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  ReminderStatus? _filter; // null shows everything still open
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reminders')),
    body: Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final (label, value) in [
                ('Open', null),
                ('Overdue', ReminderStatus.overdue),
                ('Pending', ReminderStatus.pending),
                ('Completed', ReminderStatus.completed),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(label), selected: _filter == value, onSelected: (_) => setState(() => _filter = value)),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.read(revisionProvider.notifier).bump();
              await ref.read(remindersProvider(null).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Panel(
                  child: AsyncView(
                    ref.watch(remindersProvider(null)),
                    builder: (all) {
                      final rows = all.where((r) => _filter == null ? !r.isDone : r.status == _filter).toList();
                      return rows.isEmpty
                          ? const EmptyState(icon: Icons.alarm, title: 'No reminders here', body: 'Open a customer and choose Reminders to set one.')
                          : ReminderList(rows, showCustomer: true);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
