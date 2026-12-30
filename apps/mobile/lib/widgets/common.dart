import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/providers.dart';
import '../core/theme.dart';

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [
        BoxShadow(color: Color(0x0D121C2E), blurRadius: 2, offset: Offset(0, 1)),
        BoxShadow(color: Color(0x0A121C2E), blurRadius: 14, offset: Offset(0, 4)),
      ],
    ),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class Money extends StatelessWidget {
  const Money(this.value, {super.key, this.color, this.size = 16, this.weight = FontWeight.w600});
  final num value;
  final Color? color;
  final double size;
  final FontWeight weight;
  @override
  Widget build(BuildContext context) => Text(
    formatMoney(value),
    maxLines: 1,
    style: TextStyle(fontSize: size, fontWeight: weight, color: color, fontFeatures: tabularFigures),
  );
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, this.amount, this.text, this.color, this.hint});
  final String label;
  final num? amount;
  final String? text, hint;
  final Color? color;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: amount != null
              ? Money(amount!, color: color, size: 20)
              : Text(text ?? '', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: color)),
        ),
        if (hint != null) Text(hint!, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
      ],
    ),
  );
}

/// Two equal-height tiles per row; grows with the user's text size.
class StatGrid extends StatelessWidget {
  const StatGrid(this.tiles, {super.key});
  final List<Widget> tiles;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < tiles.length; i += 2)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                if (i + 1 < tiles.length) ...[const SizedBox(width: 12), Expanded(child: tiles[i + 1])],
              ],
            ),
          ),
        ),
    ],
  );
}

class Tag extends StatelessWidget {
  const Tag(this.label, this.color, this.background, {super.key});
  final String label;
  final Color color, background;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(99)),
    child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.action});
  final IconData icon;
  final String title, body;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
    child: Column(
      children: [
        CircleAvatar(radius: 24, backgroundColor: AppColors.brandSoft, child: Icon(icon, color: AppColors.brand)),
        const SizedBox(height: 14),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(body, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        if (action != null) ...[const SizedBox(height: 18), action!],
      ],
    ),
  );
}

class LoadError extends StatelessWidget {
  const LoadError(this.error, {super.key, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Text(friendlyError(error), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.debit)),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.rows = 4, this.height = 52});
  final int rows;
  final double height;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), lowerBound: 0.45);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 0.8;
    } else {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: FadeTransition(
      opacity: _pulse,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (var i = 0; i < widget.rows; i++)
              Container(
                height: widget.height,
                margin: EdgeInsets.only(top: i == 0 ? 0 : 12),
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(10)),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Data, skeleton or error. Data stays visible while it refreshes.
class AsyncView<T> extends ConsumerWidget {
  const AsyncView(this.value, {super.key, required this.builder, this.skeletonRows = 4});
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final int skeletonRows;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (value.hasValue) return builder(value.requireValue);
    if (value.hasError) {
      return LoadError(value.error!, onRetry: () => ref.read(revisionProvider.notifier).bump());
    }
    return Skeleton(rows: skeletonRows);
  }
}

class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.busy, required this.onPressed, this.color});
  final String label;
  final bool busy;
  final VoidCallback onPressed;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      style: color == null ? null : FilledButton.styleFrom(backgroundColor: color),
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Text(label),
    ),
  );
}

/// Label above the field, so it stays readable once the field is filled.
class LabeledField extends StatelessWidget {
  const LabeledField(this.label, {super.key, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500))),
        const SizedBox(height: 6),
        Semantics(label: label, child: child),
      ],
    ),
  );
}

Future<T?> showForm<T>(BuildContext context, {required String title, required Widget child}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 18),
        child,
      ],
    ),
  ),
);

/// Shared behaviour of the entry, reminder and customer forms: validate, save once,
/// show a failure inside the sheet, then close and confirm.
mixin SheetForm<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  final formKey = GlobalKey<FormState>();
  bool saving = false;
  String? _failure;

  Future<void> submit<T>(Future<T> Function(Api api) work, {required String done}) async {
    if (saving || !formKey.currentState!.validate()) return;
    setState(() {
      saving = true;
      _failure = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final revision = ref.read(revisionProvider.notifier);
    try {
      final result = await work(ref.read(apiProvider));
      revision.bump();
      if (mounted) Navigator.of(context).pop(result);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          _failure = friendlyError(e);
        });
      }
    }
  }

  Widget saveButton(String label, VoidCallback onPressed, {Color? color}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_failure != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Semantics(liveRegion: true, child: Text(_failure!, style: const TextStyle(color: AppColors.debit))),
        ),
      SubmitButton(label: label, busy: saving, onPressed: onPressed, color: color),
    ],
  );
}

Future<bool> confirmDelete(BuildContext context, {required String title, required String body}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.debit),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

/// Runs a write, refreshes every screen, and reports the result.
Future<bool> runWrite(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(Api api) work, {
  String? done,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final revision = ref.read(revisionProvider.notifier);
  try {
    await work(ref.read(apiProvider));
    revision.bump();
    if (done != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(done)));
    }
    return true;
  } catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.debit));
    return false;
  }
}

/// Picks a date then a time, both in IST wall-clock terms.
class DateTimeField extends StatelessWidget {
  const DateTimeField({super.key, required this.value, required this.onChanged, this.allowFuture = false});
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final bool allowFuture;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, minimumSize: const Size.fromHeight(50)),
    icon: const Icon(Icons.event_outlined, size: 20),
    label: Text(formatDateTime(value)),
    onPressed: () async {
      final wall = toIst(value);
      final today = toIst(DateTime.now());
      final date = await showDatePicker(
        context: context,
        initialDate: wall,
        firstDate: DateTime(2000),
        lastDate: allowFuture ? DateTime(today.year + 10) : DateTime(today.year, today.month, today.day),
      );
      if (date == null || !context.mounted) return;
      final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(wall));
      if (time == null) return;
      onChanged(fromIst(DateTime(date.year, date.month, date.day, time.hour, time.minute)));
    },
  );
}

/// Picks a date without a time.
class DayField extends StatelessWidget {
  const DayField({super.key, required this.value, required this.onChanged});
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, minimumSize: const Size.fromHeight(50)),
    icon: const Icon(Icons.event_outlined, size: 20),
    label: Text(formatDate(value)),
    onPressed: () async {
      final last = today().isBefore(value) ? value : today();
      final date = await showDatePicker(context: context, initialDate: value, firstDate: DateTime.utc(2000), lastDate: last);
      if (date != null) onChanged(DateTime.utc(date.year, date.month, date.day));
    },
  );
}

class DateRangeChips extends StatelessWidget {
  const DateRangeChips({super.key, required this.from, required this.to, required this.onChanged});
  final DateTime? from, to;
  final void Function(DateTime? from, DateTime? to) onChanged;
  @override
  Widget build(BuildContext context) => InputChip(
    avatar: Icon(Icons.date_range_outlined, size: 18, color: from == null ? AppColors.muted : Colors.white),
    label: Text(from == null ? 'All dates' : '${formatDate(startOfDay(from!))} to ${formatDate(startOfDay(to!))}'),
    selected: from != null,
    deleteIconColor: Colors.white,
    onDeleted: from == null ? null : () => onChanged(null, null),
    onPressed: () async {
      final now = toIst(DateTime.now());
      final today = DateTime(now.year, now.month, now.day);
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: today,
        initialDateRange: from == null ? null : DateTimeRange(start: from!, end: to!),
      );
      if (range != null) onChanged(range.start, range.end);
    },
  );
}
