import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'dart:math' as math;
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/timeline.dart';
import '../common/profile_screen.dart';
import 'safety_check_screen.dart';

/// Driver home: open delivery jobs, my deliveries, delivery details with status updates & food safety check (FR 6).
class DriverShell extends StatefulWidget {
  const DriverShell({super.key, required this.profile});
  final Json profile;

  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  int _tab = 0;
  int _version = 0;

  void _refresh() => setState(() => _version++);

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DeliveryList(key: ValueKey('open$_version'), open: true, profile: widget.profile, onChanged: _refresh),
      _DeliveryList(key: ValueKey('mine$_version'), open: false, profile: widget.profile, onChanged: _refresh),
      ProfileScreen(profile: widget.profile, embedded: true),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [Image.asset('assets/logo_mark.png', height: 32), const SizedBox(width: 8), Text(t('Deliveries'))]),
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          setState(() => _tab = i);
        },
        destinations: [
          NavigationDestination(icon: Icon(Icons.work_outline), selectedIcon: Icon(Icons.work, color: W2W.primary), label: t('Available')),
          NavigationDestination(icon: Icon(Icons.local_shipping_outlined), selectedIcon: Icon(Icons.local_shipping, color: W2W.primary), label: t('My deliveries')),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: W2W.primary), label: t('Profile')),
        ],
      ),
    );
  }
}

class _DeliveryList extends StatelessWidget {
  const _DeliveryList({super.key, required this.open, required this.profile, required this.onChanged});
  final bool open;
  final Json profile;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Json>>(
      load: open ? Repo.openDeliveries : Repo.myDeliveries,
      builder: (context, rows, reload) {
        if (rows.isEmpty) {
          return EmptyState(
            icon: open ? Icons.work_off_outlined : Icons.local_shipping_outlined,
            title: open ? t('No open jobs') : t('No deliveries yet'),
            message: open ? t('New jobs appear when a charity accepts a donation.') : t('Accept a job from the Available tab.'),
          );
        }
        final active = rows.where((d) => d['status'] != 'delivered' && d['status'] != 'failed').length;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(open ? t('Available jobs') : t('My deliveries'), style: Theme.of(context).textTheme.headlineMedium),
            Text(open ? tf('{n} jobs waiting for a driver', {'n': rows.length}) : tf('{n} in progress · {d} delivered', {'n': active, 'd': rows.length - active}),
                style: TextStyle(color: W2W.onSurfaceVariant)),
            const SizedBox(height: 12),
            for (final d in rows)
              _DeliveryCard(
                d: d,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => DeliveryDetailsScreen(delivery: d, profile: profile)));
                  onChanged();
                },
              ),
          ],
        );
      },
    );
  }
}


/// Short helpers shared by the card and the details screen.
Map _alloc(Json d) => (d['donation_allocation'] ?? {}) as Map;
Map _charity(Json d) => (_alloc(d)['charity_profile'] ?? {}) as Map;
Map _donation(Json d) => (_alloc(d)['donation'] ?? {}) as Map;
Map _branch(Json d) => (_donation(d)['branch'] ?? {}) as Map;

num? _tripKm(Json d) {
  final a = _branch(d), b = _charity(d);
  if ([a['latitude'], a['longitude'], b['latitude'], b['longitude']].contains(null)) return null;
  double r(num v) => v * math.pi / 180;
  final dLat = r(n(b['latitude']) - n(a['latitude'])), dLng = r(n(b['longitude']) - n(a['longitude']));
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(r(n(a['latitude']))) * math.cos(r(n(b['latitude']))) * math.pow(math.sin(dLng / 2), 2);
  return 6371 * 2 * math.asin(math.sqrt(h));
}

/// "in 3 h" / "late by 20 min" for the pickup deadline.
(String, Color) _deadline(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (d == null) return ('-', W2W.onSurfaceVariant);
  final diff = d.difference(DateTime.now());
  String span(Duration x) => x.inHours >= 1 ? tf('{n} h', {'n': x.inHours}) : tf('{n} min', {'n': x.inMinutes.clamp(1, 59)});
  if (diff.isNegative) return (tf('Late by {t}', {'t': span(-diff)}), W2W.error);
  return (tf('Pick up within {t}', {'t': span(diff)}), diff.inHours < 2 ? W2W.tertiary : W2W.primary);
}

Set<String> _cats(Json d) => List<Map>.from(_donation(d)['donation_item'] ?? const [])
    .map((i) => (((i['inventory'] as Map?)?['food_item'] as Map?)?['food_category'] as Map?)?['name'])
    .whereType<String>()
    .toSet();

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({required this.d, required this.onTap});
  final Json d;
  final VoidCallback onTap;

  static const stages = ['scheduled', 'picked_up', 'in_transit', 'delivered'];

  @override
  Widget build(BuildContext context) {
    final charity = _charity(d), branch = _branch(d);
    final km = _tripKm(d);
    final (dl, dlColor) = _deadline(_donation(d)['pickup_deadline']);
    final idx = stages.indexOf('${d['status']}');
    final finished = d['status'] == 'delivered';
    return PressScale(child: Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.qr_code_2, size: 18, color: W2W.onSurfaceVariant),
              const SizedBox(width: 4),
              Text('${d['tracking_number']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              StatusChip.forStatus(d['status']),
            ]),
            const SizedBox(height: 12),
            _stop(Icons.storefront, W2W.primary, t('Pick up'), '${branch['name'] ?? ''}', '${branch['street'] ?? ''}, ${branch['city'] ?? ''}'),
            const Padding(padding: EdgeInsetsDirectional.only(start: 15), child: SizedBox(height: 16, child: VerticalDivider(width: 2, thickness: 2))),
            _stop(Icons.flag_outlined, W2W.tertiary, t('Deliver to'), '${charity['name'] ?? ''}', '${charity['street'] ?? ''}, ${charity['city'] ?? ''}'),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              StatusChip(tf('{qty} kg', {'qty': fmt(n(_alloc(d)['quantity']))}), icon: Icons.scale_outlined),
              if (km != null) StatusChip(tf('{km} km trip', {'km': km.toStringAsFixed(1)}), icon: Icons.route_outlined, color: W2W.onSurfaceVariant),
              if (!finished) StatusChip(dl, icon: Icons.schedule, color: dlColor),
              for (final c in _cats(d)) StatusChip(t(c), color: W2W.onSurfaceVariant),
            ]),
            if (idx >= 0 && d['driver_id'] != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: (idx + 1) / stages.length, minHeight: 6, backgroundColor: W2W.surfaceLow),
              ),
            ],
          ]),
        ),
      ),
    ));
  }

  Widget _stop(IconData icon, Color color, String label, String name, String address) => Row(children: [
        CircleAvatar(radius: 16, backgroundColor: color.withValues(alpha: .12), child: Icon(icon, size: 18, color: color)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(address, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
          ]),
        ),
      ]);
}

class DeliveryDetailsScreen extends StatefulWidget {
  const DeliveryDetailsScreen({super.key, required this.delivery, required this.profile});
  final Json delivery;
  final Json profile;

  @override
  State<DeliveryDetailsScreen> createState() => _DeliveryDetailsScreenState();
}

class _DeliveryDetailsScreenState extends State<DeliveryDetailsScreen> {
  late String _status = widget.delivery['status'];
  late bool _mine = widget.delivery['driver_id'] == Repo.uid;
  List<Json> _checks = [];
  bool _busy = false;

  int get _id => widget.delivery['delivery_id'] as int;
  Json get d => widget.delivery;

  @override
  void initState() {
    super.initState();
    _loadChecks();
  }

  Future<void> _loadChecks() async {
    final c = await Repo.safetyChecks(_id);
    if (mounted) setState(() => _checks = c);
  }

  Future<void> _run(Future<void> Function() f, String ok) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) toast(context, ok);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true, onRetry: () => _run(f, ok));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openMap(Map place) async {
    final q = place['latitude'] != null ? '${place['latitude']},${place['longitude']}' : Uri.encodeComponent('${place['street'] ?? ''} ${place['city'] ?? ''}');
    final ok = await launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=$q'), mode: LaunchMode.externalApplication);
    if (!ok && mounted) toast(context, t('Could not open the map'), error: true);
  }

  bool get _passed => _checks.any((c) => c['compliance_status'] == 'passed');

  List<TimelineStep> get _steps {
    final assigned = _mine || d['driver_id'] != null;
    final failed = _checks.isNotEmpty && !_passed;
    final done = [assigned, _passed, ['picked_up', 'in_transit', 'delivered'].contains(_status), ['in_transit', 'delivered'].contains(_status), _status == 'delivered'];
    final first = done.indexOf(false);
    StepState2 st(int i) => done[i] ? StepState2.done : (i == first ? StepState2.current : StepState2.todo);
    final lastPass = _checks.where((c) => c['compliance_status'] == 'passed').lastOrNull;
    return [
      TimelineStep(icon: Icons.assignment_turned_in_outlined, title: t('Accept the job'), subtitle: assigned ? '${d['driver_name'] ?? widget.profile['first_name']}' : null, state: st(0)),
      TimelineStep(icon: Icons.health_and_safety_outlined, title: t('Food safety check at pickup'),
          subtitle: lastPass != null ? tf('Passed · {temp} °C', {'temp': lastPass['temperature_c']}) : (failed ? t('Last check failed – do not load the food') : t('Check temperature, packaging and food')),
          time: lastPass != null ? fmtDateTime(lastPass['check_time']) : null,
          state: failed && !_passed ? StepState2.failed : st(1)),
      TimelineStep(icon: Icons.inventory_2_outlined, title: t('Pick up the food'), subtitle: '${_branch(d)['name'] ?? ''}', state: st(2)),
      TimelineStep(icon: Icons.local_shipping_outlined, title: t('On the way'), subtitle: t('Keep chilled items below 5 °C during transport'), state: st(3)),
      TimelineStep(icon: Icons.flag_outlined, title: t('Deliver to the charity'), subtitle: '${_charity(d)['name'] ?? ''}', state: st(4)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final charity = _charity(d), branch = _branch(d);
    final items = List<Map>.from(_donation(d)['donation_item'] ?? const []);
    final (dl, dlColor) = _deadline(_donation(d)['pickup_deadline']);
    final km = _tripKm(d);
    final steps = _steps;
    final current = steps.where((s) => s.state == StepState2.current || s.state == StepState2.failed).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text('${d['tracking_number']}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
        children: [
          // mission header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: W2W.brandGradient),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_status == 'delivered' ? t('Mission complete') : t('Your mission'),
                  style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(_status == 'delivered' ? t('Delivered – thank you!') : (current?.title ?? ''),
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _pill(Icons.scale_outlined, tf('{qty} kg', {'qty': fmt(n(_alloc(d)['quantity']))})),
                if (km != null) _pill(Icons.route_outlined, tf('{km} km trip', {'km': km.toStringAsFixed(1)})),
                if (_status != 'delivered') _pill(Icons.schedule, dl, warn: dlColor != W2W.primary),
              ]),
            ]),
          ),
          SectionTitle(t('Route')),
          Card(
            child: Column(children: [
              _place(Icons.storefront, W2W.primary, t('Pick up'), branch),
              const Divider(indent: 16, endIndent: 16),
              _place(Icons.flag_outlined, W2W.tertiary, t('Deliver to'), charity),
            ]),
          ),
          if (items.isNotEmpty) ...[
            SectionTitle(t('What you carry')),
            Card(
              child: Column(children: [
                for (final i in items)
                  ListTile(
                    dense: true,
                    leading: CategoryIcon((((i['inventory'] as Map?)?['food_item'] as Map?)?['food_category'] as Map?)?['name']),
                    title: Text('${((i['inventory'] as Map?)?['food_item'] as Map?)?['name'] ?? ''}'),
                    trailing: Text(qtyText(i['quantity'], i['unit']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
          ],
          SectionTitle(t('Delivery stages')),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: TrackTimeline(steps: steps))),
          if (_checks.isNotEmpty) ...[
            SectionTitle(t('Food safety checks')),
            for (final c in _checks)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(c['compliance_status'] == 'passed' ? Icons.verified : Icons.dangerous,
                      color: c['compliance_status'] == 'passed' ? W2W.primary : W2W.error),
                  title: Text('${pretty(c['compliance_status'])} · ${c['temperature_c']} °C'),
                  subtitle: Text(tf('Packaging {p} · food {f} · {date}',
                      {'p': pretty(c['packaging_condition']), 'f': pretty(c['food_condition']), 'date': fmtDateTime(c['check_time'])})),
                ),
              ),
          ],
        ],
      ),
      bottomSheet: _status == 'delivered' ? null : _actionBar(),
    );
  }

  /// One clear next action at the bottom of the screen.
  Widget? _actionBar() {
    Widget? main;
    Widget? second;
    if (d['driver_id'] == null && !_mine) {
      main = FilledButton.icon(
        onPressed: _busy ? null : () => _run(() async {
              await Repo.claimDelivery(_id, widget.profile);
              setState(() => _mine = true);
            }, t('Job accepted')),
        icon: const Icon(Icons.check),
        label: Text(t('Accept this job')),
      );
    } else if (_mine) {
      if (_status == 'scheduled' && !_passed) {
        main = FilledButton.icon(
          onPressed: _busy ? null : _safetyCheck,
          icon: const Icon(Icons.health_and_safety_outlined),
          label: Text(t('Start food safety check')),
        );
      } else {
        const order = ['scheduled', 'picked_up', 'in_transit', 'delivered'];
        final next = order[order.indexOf(_status) + 1];
        main = FilledButton.icon(
          onPressed: _busy
              ? null
              : () async {
                  if (next == 'delivered' &&
                      !await confirm(context, t('Confirm delivery?'), tf('Confirm that {name} received the food.', {'name': _charity(d)['name'] ?? ''}), ok: t('Delivered'))) {
                    return;
                  }
                  await _run(() async {
                    await Repo.setDeliveryStatus(_id, next);
                    setState(() => _status = next);
                  }, tf('Status: {s}', {'s': pretty(next)}));
                },
          icon: Icon(switch (_status) { 'scheduled' => Icons.inventory_2_outlined, 'picked_up' => Icons.local_shipping_outlined, _ => Icons.flag }),
          label: Text(switch (_status) { 'scheduled' => t('Confirm pickup'), 'picked_up' => t('Start trip'), _ => t('Confirm delivery') }),
        );
        if (_status == 'scheduled') {
          second = TextButton.icon(onPressed: _busy ? null : _safetyCheck, icon: const Icon(Icons.replay, size: 18), label: Text(t('Check again')));
        }
      }
    }
    if (main == null) return null;
    return Container(
      color: W2W.card,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [main, ?second])),
    );
  }

  Widget _pill(IconData icon, String text, {bool warn = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: warn ? W2W.tertiaryContainer : Colors.white24, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: warn ? W2W.tertiary : Colors.white),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(color: warn ? W2W.tertiary : Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      );

  Widget _place(IconData icon, Color color, String label, Map p) => ListTile(
        leading: CircleAvatar(backgroundColor: color.withValues(alpha: .12), child: Icon(icon, color: color)),
        title: Text('${p['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('$label · ${p['street'] ?? ''}, ${p['city'] ?? ''}'),
        trailing: IconButton(tooltip: t('Open map'), icon: Icon(Icons.map_outlined, color: W2W.primary), onPressed: () => _openMap(p)),
      );

  Future<void> _safetyCheck() async {
    final passed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => SafetyCheckScreen(deliveryId: _id, categories: _cats(d))));
    if (passed == null) return;
    await _loadChecks();
    if (mounted) toast(context, passed ? t('Check passed – you can pick up the food') : t('Check failed – do not deliver this food'), error: !passed);
  }
}
