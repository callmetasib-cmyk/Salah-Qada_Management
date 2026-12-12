import 'package:flutter/material.dart';

import '../prayer/qada_state.dart';

class QadaPrayerSection extends StatelessWidget {
  const QadaPrayerSection({
    super.key,
    required this.prayer,
    required this.items,
    required this.tracker,
  });

  final String prayer;
  final List<QadaItem> items;
  final PrayerTrackerState tracker;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final week = items
        .where((item) => now.difference(item.missedAt).inDays < 7)
        .toList();
    final month = items.where((item) {
      final age = now.difference(item.missedAt).inDays;
      return age >= 7 && age < 31;
    }).toList();
    final older = items
        .where((item) => now.difference(item.missedAt).inDays >= 31)
        .toList();
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          prayer,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Text(
            '${items.length}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        children: [
          _QadaPeriod(title: 'This week', items: week, tracker: tracker),
          _QadaPeriod(title: 'This month', items: month, tracker: tracker),
          _QadaPeriod(title: 'Older', items: older, tracker: tracker),
        ],
      ),
    );
  }
}

class _QadaPeriod extends StatelessWidget {
  const _QadaPeriod({
    required this.title,
    required this.items,
    required this.tracker,
  });

  final String title;
  final List<QadaItem> items;
  final PrayerTrackerState tracker;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text('$title (${items.length})'),
      initiallyExpanded: items.isNotEmpty,
      children: items.isEmpty
          ? [const ListTile(title: Text('None'))]
          : items.map((item) {
              return ListTile(
                leading: const Icon(Icons.history, color: Color(0xFFC53929)),
                title: Text(
                  item.isManual
                      ? 'Date not recorded'
                      : 'Missed on ${item.date}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.isManual)
                      IconButton(
                        tooltip: 'Remove Qada',
                        onPressed: () async {
                          final remove = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Remove Qada?'),
                              content: const Text(
                                'This manually added Qada will be deleted.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Remove'),
                                ),
                              ],
                            ),
                          );
                          if (remove == true) {
                            await tracker.removeManualQada(item);
                          }
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    FilledButton.tonal(
                      onPressed: () => tracker.completeQadaItem(item),
                      child: const Text('Make up'),
                    ),
                  ],
                ),
              );
            }).toList(),
    );
  }
}

class InteractiveQadaPill extends StatefulWidget {
  const InteractiveQadaPill({
    super.key,
    required this.currentPrayer,
    required this.qadaPrayer,
    required this.isDone,
    required this.quota,
    required this.completedToday,
    required this.onComplete,
  });

  final String currentPrayer;
  final String qadaPrayer;
  final bool isDone;
  final int quota;
  final int completedToday;
  final void Function(int count) onComplete;

  @override
  State<InteractiveQadaPill> createState() => _InteractiveQadaPillState();
}

class _InteractiveQadaPillState extends State<InteractiveQadaPill>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
    _scaleAnim = Tween<double>(
      begin: 1.0,
      end: 1.15,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (widget.isDone) return;

    // If quota > 1, show a small bottom sheet / picker dialog allowing the user
    // to choose how many they completed (e.g. 1 out of 5, or all 5).
    final pendingCount = PrayerTrackerState.instance.getPendingCountFor(
      widget.qadaPrayer,
    );
    final remainingForQuota = (widget.quota - widget.completedToday).clamp(
      1,
      pendingCount,
    );

    if (remainingForQuota > 1) {
      final selectedCount = await showDialog<int>(
        context: context,
        builder: (dialogContext) {
          int count = remainingForQuota;
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text('Make up ${widget.qadaPrayer}'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Target for this session: $remainingForQuota ${widget.qadaPrayer}. How many did you pray?',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: count <= 1
                              ? null
                              : () => setDialogState(() => count--),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$count',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: count >= remainingForQuota
                              ? null
                              : () => setDialogState(() => count++),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, count),
                    child: Text('Confirm ($count)'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (selectedCount != null && selectedCount > 0) {
        await _animCtrl.forward();
        await _animCtrl.reverse();
        widget.onComplete(selectedCount);
      }
    } else {
      await _animCtrl.forward();
      await _animCtrl.reverse();
      widget.onComplete(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amberColor = isDark
        ? const Color(0xFFE5A93C)
        : const Color(0xFFB77900);

    // Text formatting: only show text without duplicate check symbol
    // e.g. "Dhuhr (+5)" when pending, or "Dhuhr (5/5)" when done
    String label;
    if (widget.quota > 1) {
      if (widget.isDone) {
        label = '${widget.qadaPrayer} (${widget.quota}/${widget.quota})';
      } else if (widget.completedToday > 0) {
        label =
            '${widget.qadaPrayer} (${widget.completedToday}/${widget.quota})';
      } else {
        label = '${widget.qadaPrayer} (+${widget.quota})';
      }
    } else {
      label = widget.qadaPrayer;
    }

    return ScaleTransition(
      scale: _scaleAnim,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.isDone ? null : _handleTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: widget.isDone
                  ? amberColor.withValues(alpha: 0.22)
                  : amberColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.isDone
                    ? amberColor
                    : amberColor.withValues(alpha: 0.4),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.isDone ? Icons.check : Icons.history,
                  size: 13,
                  color: amberColor,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: amberColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
