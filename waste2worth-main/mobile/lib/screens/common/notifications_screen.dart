import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Notifications sorted by type (filter chips) and importance (urgent first, colour-coded), grouped by day.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _type = 'all';
  bool _unreadOnly = false;
  final _key = GlobalKey<AsyncViewState<List<Json>>>();

  static IconData icon(String? t) => switch (t) {
        'expiry' => Icons.timer_outlined,
        'waste_spike' => Icons.trending_up,
        'donation' => Icons.volunteer_activism_outlined,
        'delivery' => Icons.local_shipping_outlined,
        _ => Icons.info_outline,
      };

  /// 2 = urgent (act now), 1 = important, 0 = for information
  static int importance(Json r) => switch (r['type']) { 'waste_spike' || 'expiry' => 2, 'donation' || 'delivery' => 1, _ => 0 };

  static Color color(int imp) => switch (imp) { 2 => W2W.error, 1 => W2W.tertiary, _ => W2W.primary };

  static String typeLabel(String t0) => switch (t0) {
        'expiry' => t('Expiry'),
        'waste_spike' => t('Waste'),
        'donation' => t('Donations'),
        'delivery' => t('Delivery'),
        'system' => t('System'),
        _ => t('All'),
      };

  String _dayLabel(DateTime d) {
    final today = DateUtils.dateOnly(DateTime.now());
    final x = DateUtils.dateOnly(d);
    if (x == today) return t('Today');
    if (x == today.subtract(const Duration(days: 1))) return t('Yesterday');
    if (today.difference(x).inDays < 7) return t('This week');
    return t('Earlier');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Notifications')),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Repo.markAllRead();
              _key.currentState?.reload();
            },
            icon: const Icon(Icons.done_all, size: 18),
            label: Text(t('Mark all read')),
          ),
        ],
      ),
      body: AsyncView<List<Json>>(
        key: _key,
        load: Repo.notifications,
        builder: (context, all, reload) {
          if (all.isEmpty) {
            return EmptyState(icon: Icons.notifications_none, title: t("You're all caught up"), message: t('Alerts about expiry, waste spikes and donations show here.'));
          }
          final types = ['all', ...{for (final r in all) '${r['type']}'}];
          final unread = all.where((r) => r['is_read'] != true).length;
          final urgent = all.where((r) => r['is_read'] != true && importance(r) == 2).length;
          final rows = all.where((r) => (_type == 'all' || r['type'] == _type) && (!_unreadOnly || r['is_read'] != true)).toList();
          // urgent unread first, then newest
          rows.sort((a, b) {
            final ua = a['is_read'] != true && importance(a) == 2, ub = b['is_read'] != true && importance(b) == 2;
            if (ua != ub) return ua ? -1 : 1;
            return '${b['created_at']}'.compareTo('${a['created_at']}');
          });
          final groups = <String, List<Json>>{};
          for (final r in rows) {
            final key = r['is_read'] != true && importance(r) == 2 ? t('Needs action') : _dayLabel(DateTime.parse('${r['created_at']}').toLocal());
            groups.putIfAbsent(key, () => []).add(r);
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                Expanded(child: StatCard(icon: Icons.mark_email_unread_outlined, value: '$unread', label: t('Unread'))),
                const SizedBox(width: 12),
                Expanded(child: StatCard(icon: Icons.priority_high, value: '$urgent', label: t('Urgent'), color: W2W.error)),
              ]),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final ty in types)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        avatar: ty == 'all' ? null : Icon(icon(ty), size: 16),
                        label: Text('${typeLabel(ty)} (${all.where((r) => ty == 'all' || r['type'] == ty).length})'),
                        selected: _type == ty,
                        onSelected: (_) => setState(() => _type = ty),
                      ),
                    ),
                ]),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(t('Unread only')),
                value: _unreadOnly,
                onChanged: (v) => setState(() => _unreadOnly = v),
              ),
              if (rows.isEmpty) EmptyHint(icon: Icons.mark_email_read_outlined, title: t('Nothing here'), message: t('No notifications match this filter.')),
              for (final g in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                  child: Text(g.key, style: TextStyle(fontWeight: FontWeight.w800, color: g.key == t('Needs action') ? W2W.error : W2W.onSurfaceVariant)),
                ),
                for (final r in g.value) _NotificationCard(r: r, onRead: reload),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.r, required this.onRead});
  final Json r;
  final Future<void> Function() onRead;

  @override
  Widget build(BuildContext context) {
    final unread = r['is_read'] != true;
    final imp = _NotificationsScreenState.importance(r);
    final c = _NotificationsScreenState.color(imp);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      color: unread ? W2W.card : W2W.cardMuted,
      child: InkWell(
        onTap: unread
            ? () async {
                await Repo.markRead(r['notification_id'] as int);
                onRead();
              }
            : null,
        child: Container(
          decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: unread ? c : Colors.transparent, width: 4))),
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: c.withValues(alpha: unread ? .12 : .06), borderRadius: BorderRadius.circular(10)),
              child: Icon(_NotificationsScreenState.icon(r['type']), color: unread ? c : W2W.onSurfaceVariant, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(t('${r['title']}'), style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w500)),
                  ),
                  if (unread) Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                ]),
                const SizedBox(height: 2),
                Text('${r['body'] ?? ''}', style: TextStyle(fontSize: 13, color: W2W.onSurfaceVariant)),
                const SizedBox(height: 6),
                Row(children: [
                  StatusChip(imp == 2 ? t('Urgent') : (imp == 1 ? t('Important') : t('Info')), color: c),
                  const SizedBox(width: 6),
                  StatusChip(_NotificationsScreenState.typeLabel('${r['type']}'), color: W2W.onSurfaceVariant),
                  const Spacer(),
                  Text(fmtDateTime(r['created_at']), style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
