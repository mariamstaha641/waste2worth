import 'dart:async';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../config.dart';
import '../../data/repo.dart';
import '../../data/export.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'add_inventory_screen.dart';
import 'create_donation_screen.dart';
import '../common/chef_screen.dart';

/// In-app dashboard for food providers: today's numbers, what the AI recommends and why,
/// the 7-day demand forecast, waste analytics, expiry timeline, impact and recent activity.
/// Everything is for the branch chosen in the app bar and the period chosen here (day / week / month),
/// and it reloads by itself after any change made in the app.
class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key, required this.profile, required this.branch, required this.onNavigate, required this.onNeedsAction});
  final Json profile;
  final Json branch;
  final ValueChanged<int> onNavigate;
  final VoidCallback onNeedsAction;

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

/// Approximate kg of food in one meal, used only to show rescued food as meals.
const _kgPerMeal = 0.42;

class _DashboardTabState extends State<DashboardTab> {
  final _key = GlobalKey<AsyncViewState<Json>>();
  int _days = 7;
  Timer? _timer;

  int get _branchId => widget.branch['branch_id'] as int;

  @override
  void initState() {
    super.initState();
    Repo.changes.addListener(_reload);
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => _reload());
  }

  @override
  void dispose() {
    Repo.changes.removeListener(_reload);
    _timer?.cancel();
    super.dispose();
  }

  void _reload() => _key.currentState?.reload();

  Future<Json> _load() async {
    final weatherF = Repo.weather(n(widget.branch['latitude']), n(widget.branch['longitude']));
    final r = await Future.wait([
      Repo.dashboard(_branchId, _days),
      Repo.inventory(_branchId),
      Repo.inventoryAi(_branchId),
      Repo.wasteSpikes(),
      Repo.discounts(_branchId),
      weatherF,
    ]);
    final weather = r[5] as List<Json>?;
    final forecast = await Repo.forecastWeek(_branchId, weather?.map((w) => '${w['weather']}').toList());
    return {
      'd': r[0],
      'inv': r[1],
      'ai': r[2],
      'spikes': (r[3] as List<Json>).where((s) => s['branch_id'] == _branchId).toList(),
      'discounts': r[4],
      'weather': weather,
      'forecast': forecast,
    };
  }

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12 ? t('Good morning') : (h < 18 ? t('Good afternoon') : t('Good evening'));
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<Json>(
      key: _key,
      load: _load,
      builder: (context, data, reload) {
        final d = data['d'] as Json;
        final k = d['kpis'] as Json;
        final inv = List<Json>.from(data['inv']);
        final ai = data['ai'] as Map<int, Json>;
        final weather = data['weather'] as List<Json>?;
        final needAction = inv.where((i) => i['expiry_alert'] == 'critical' || i['expiry_alert'] == 'expired').length;
        final spikes = List<Json>.from(data['spikes']);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _header(context, weather),
            const SizedBox(height: 14),
            _periodBar(context, data),
            const SizedBox(height: 12),
            _kpiGrid(k),
            if (needAction > 0 || spikes.isNotEmpty) ...[
              const SizedBox(height: 12),
              _ActionBanner(
                text: needAction > 0
                    ? tf('{n} batches expire within 2 days or have expired', {'n': needAction})
                    : tf('Waste was unusually high on {date}', {'date': fmtDate(spikes.first['waste_date'], year: false)}),
                detail: spikes.isNotEmpty && needAction > 0
                    ? tf('Waste was unusually high on {date}', {'date': fmtDate(spikes.first['waste_date'], year: false)})
                    : null,
                button: needAction > 0 ? t('Take action') : t('View reports'),
                onTap: needAction > 0 ? widget.onNeedsAction : () => widget.onNavigate(3),
              ),
            ],
            const SizedBox(height: 16),
            _quickActions(context),
            SectionTitle(t('AI action center'), trailing: Icon(Icons.auto_awesome, color: W2W.primary, size: 20)),
            _AiActionCenter(
              inv: inv,
              ai: ai,
              discounts: List<Json>.from(data['discounts']),
              forecast: data['forecast'] as Json,
              spikes: spikes,
              branch: widget.branch,
              onDiscounts: () => widget.onNavigate(3),
            ),
            SectionTitle(t('Expected demand – next 7 days')),
            _ForecastChart(forecast: data['forecast'] as Json, weather: weather),
            SectionTitle(tf('Waste over time · {period}', {'period': _periodLabel(_days)})),
            _WasteTrend(series: List<Json>.from(d['waste_series']), total: n(k['waste_kg']), prev: n(k['waste_prev_kg'])),
            SectionTitle(t('Waste by category')),
            _CategoryDonut(rows: List<Json>.from(d['waste_by_category'])),
            SectionTitle(t('Expiry timeline'), trailing: TextButton(onPressed: () => widget.onNavigate(1), child: Text(t('View all')))),
            _ExpiryTimeline(inv: inv, onTap: () => widget.onNavigate(1)),
            SectionTitle(t('Environmental impact')),
            _Impact(k: k),
            SectionTitle(t('Recent activity')),
            _Activity(rows: List<Json>.from(d['activity'])),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------- header
  Widget _header(BuildContext context, List<Json>? weather) {
    final today = weather?.isNotEmpty == true ? weather!.first : null;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$_greeting${isAr ? '،' : ','} ${widget.profile['first_name']}', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 2),
          Text(
              {(widget.branch['organization'] as Map?)?['name'] ?? '', widget.branch['name'] ?? ''}.where((x) => '$x'.isNotEmpty).join(' · '),
              style: TextStyle(color: W2W.onSurfaceVariant, fontWeight: FontWeight.w600)),
          Text(_todayText(), style: TextStyle(color: W2W.onSurfaceVariant, fontSize: 13)),
        ]),
      ),
      if (today != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(_weatherIcon('${today['weather']}'), size: 18, color: W2W.primary),
            const SizedBox(width: 4),
            Text('${n(today['temp']).round()}°', style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
    ]);
  }

  String _todayText() {
    final now = DateTime.now();
    const ar = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];
    const en = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return '${(isAr ? ar : en)[now.weekday - 1]} ${fmtDate(now.toIso8601String())}';
  }

  // ---------------------------------------------------------------- period + export
  Widget _periodBar(BuildContext context, Json data) {
    return Row(children: [
      Expanded(
        child: SegmentedButton<int>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(selectedBackgroundColor: W2W.primary, selectedForegroundColor: W2W.onPrimary, visualDensity: VisualDensity.compact),
          segments: [
            ButtonSegment(value: 1, label: Text(t('Today'))),
            ButtonSegment(value: 7, label: Text(t('Week'))),
            ButtonSegment(value: 30, label: Text(t('Month'))),
          ],
          selected: {_days},
          onSelectionChanged: (v) {
            setState(() => _days = v.first);
            _reload();
          },
        ),
      ),
      const SizedBox(width: 8),
      IconButton.filledTonal(
        tooltip: t('Export report'),
        onPressed: () => _export(context, data),
        icon: const Icon(Icons.file_download_outlined),
      ),
    ]);
  }

  Future<void> _export(BuildContext context, Json data) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(tf('Export report · {period}', {'period': _periodLabel(_days)}), style: Theme.of(c).textTheme.titleLarge),
          ),
          ListTile(leading: const Icon(Icons.delete_outline), title: Text(t('Waste records')), onTap: () => Navigator.pop(c, 'waste')),
          ListTile(leading: const Icon(Icons.inventory_2_outlined), title: Text(t('Current stock')), onTap: () => Navigator.pop(c, 'stock')),
          ListTile(leading: const Icon(Icons.volunteer_activism_outlined), title: Text(t('Donations')), onTap: () => Navigator.pop(c, 'donations')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == null || !context.mounted) return;
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final branch = '${widget.branch['name']}'.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    try {
      switch (choice) {
        case 'waste':
          final from = DateUtils.dateOnly(DateTime.now()).subtract(Duration(days: _days - 1));
          final rows = await Repo.wasteRecords(_branchId, from);
          await exportCsv('waste_${branch}_$stamp.csv', [t('Date'), t('Item'), t('Category'), t('Batch number'), t('Quantity'), t('Unit'), t('Reason'), t('Notes')], [
            for (final r in rows)
              [
                r['waste_date'],
                ((r['inventory'] as Map)['food_item'] as Map)['name'],
                t('${(((r['inventory'] as Map)['food_item'] as Map)['food_category'] as Map)['name']}'),
                (r['inventory'] as Map)['batch_number'],
                r['quantity'],
                unitLabel((r['inventory'] as Map)['unit']),
                pretty(r['waste_reason']),
                r['notes'],
              ]
          ]);
        case 'stock':
          final inv = List<Json>.from(data['inv']);
          final ai = data['ai'] as Map<int, Json>;
          await exportCsv('stock_${branch}_$stamp.csv', [t('Item'), t('Category'), t('Batch number'), t('Quantity'), t('Unit'), t('Expires'), t('Days left'), t('AI waste risk')], [
            for (final i in inv)
              [i['food_item'], t('${i['category']}'), i['batch_number'], i['quantity'], unitLabel(i['unit']), i['expiry_date'], i['days_to_expiry'], t('${ai[i['inventory_id']]?['ai_waste_risk'] ?? ''}')]
          ]);
        case 'donations':
          final rows = await Repo.donations(_branchId);
          await exportCsv('donations_${branch}_$stamp.csv', [t('Donation'), t('Date'), t('Status'), t('Items'), t('Charity')], [
            for (final r in rows)
              [
                'DON-${r['donation_id']}',
                '${r['donation_date']}'.substring(0, 10),
                pretty(r['status']),
                [for (final i in List.from(r['donation_item'] ?? [])) '${((i['inventory'] as Map?)?['food_item'] as Map?)?['name']} ${i['quantity']} ${unitLabel(i['unit'])}'].join(' + '),
                [for (final a in List.from(r['donation_allocation'] ?? [])) (a['charity_profile'] as Map?)?['name']].join(', '),
              ]
          ]);
      }
      if (context.mounted) toast(context, t('Report exported'));
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }

  // ---------------------------------------------------------------- KPI cards
  Widget _kpiGrid(Json k) {
    final period = _periodLabel(_days);
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.7,
      children: [
        _Kpi(
          icon: Icons.inventory_2_outlined,
          label: t('Stock on hand'),
          value: fmt(n(k['stock_qty'])),
          unit: t('kg'),
          sub: tf('{n} batches', {'n': k['stock_batches']}),
          onTap: () => widget.onNavigate(1),
        ),
        _Kpi(
          icon: Icons.delete_outline,
          label: tf('Waste · {period}', {'period': period}),
          value: fmt(n(k['waste_kg'])),
          unit: t('kg'),
          change: _change(n(k['waste_kg']), n(k['waste_prev_kg'])),
          lowerIsBetter: true,
          onTap: () => widget.onNavigate(3),
        ),
        _Kpi(
          icon: Icons.volunteer_activism_outlined,
          label: tf('Donations · {period}', {'period': period}),
          value: '${k['donations']}',
          sub: t('created in this period'),
          onTap: () => widget.onNavigate(2),
        ),
        _Kpi(
          icon: Icons.recycling,
          label: tf('Food rescued · {period}', {'period': period}),
          value: fmt(n(k['rescued_kg'])),
          unit: t('kg'),
          change: _change(n(k['rescued_kg']), n(k['rescued_prev_kg'])),
          onTap: () => widget.onNavigate(2),
        ),
      ],
    );
  }

  num? _change(num now, num prev) => prev == 0 ? null : (now - prev) / prev * 100;

  Widget _quickActions(BuildContext context) => Row(children: [
        _quick(Icons.add, t('Add stock'), () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddInventoryScreen(branch: widget.branch))), filled: true),
        _quick(Icons.delete_outline, t('Record waste'), () => widget.onNavigate(1)),
        _quick(Icons.volunteer_activism_outlined, t('Donate'),
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateDonationScreen(branch: widget.branch)))),
        _quick(Icons.soup_kitchen_outlined, t('Ask the chef'),
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChefScreen(canUseInventory: true)))),
      ]);

  Widget _quick(IconData icon, String label, VoidCallback onTap, {bool filled = false}) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: filled ? W2W.primary : W2W.surfaceLow,
                child: Icon(icon, color: filled ? W2W.onPrimary : W2W.primary),
              ),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

String _periodLabel(int days) => switch (days) { 1 => t('today'), 7 => t('last 7 days'), _ => t('last 30 days') };

IconData _weatherIcon(String w) => switch (w) {
      'Rainy' => Icons.water_drop_outlined,
      'Cloudy' => Icons.cloud_outlined,
      'Hot' => Icons.local_fire_department_outlined,
      _ => Icons.wb_sunny_outlined,
    };

String _weekday(String iso) {
  final d = DateTime.parse(iso);
  const ar = ['اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت', 'حد'];
  const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return (isAr ? ar : en)[d.weekday - 1];
}

// ==================================================================== widgets

class _Kpi extends StatelessWidget {
  const _Kpi({required this.icon, required this.label, required this.value, this.unit, this.sub, this.change, this.lowerIsBetter = false, this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final String? unit;
  final String? sub;
  final num? change;
  final bool lowerIsBetter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final good = change == null ? null : (lowerIsBetter ? change! <= 0 : change! >= 0);
    final c = good == null ? W2W.onSurfaceVariant : (good ? W2W.primary : W2W.error);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 18, color: W2W.primary),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(label, maxLines: 2, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant, fontWeight: FontWeight.w600))),
            ]),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(TextSpan(children: [
                TextSpan(text: value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: W2W.onSurface)),
                if (unit != null) TextSpan(text: ' $unit', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: W2W.onSurfaceVariant)),
              ])),
            ),
            if (change != null)
              Row(children: [
                Icon(change! >= 0 ? Icons.arrow_upward : Icons.arrow_downward, size: 14, color: c),
                Flexible(
                  child: Text(tf('{p}% vs previous period', {'p': change!.abs().round()}),
                      overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
                ),
              ])
            else if (sub != null)
              Text(sub!, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}

class _ActionBanner extends StatelessWidget {
  const _ActionBanner({required this.text, required this.button, required this.onTap, this.detail});
  final String text;
  final String? detail;
  final String button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
        decoration: BoxDecoration(color: W2W.errorContainer, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(Icons.warning_amber_rounded, color: W2W.error),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (detail != null) Text(detail!, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
            ]),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: W2W.error, minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)),
            onPressed: onTap,
            child: Text(button),
          ),
        ]),
      );
}

// ---------------------------------------------------------------- AI action center

class _Rec {
  _Rec({required this.icon, required this.color, required this.title, required this.why, this.action, this.onAction, this.priority = 0});
  final IconData icon;
  final Color color;
  final String title;
  final String why;
  final String? action;
  final VoidCallback? onAction;
  final int priority;
}

class _AiActionCenter extends StatelessWidget {
  const _AiActionCenter({required this.inv, required this.ai, required this.discounts, required this.forecast, required this.spikes, required this.branch, required this.onDiscounts});
  final List<Json> inv;
  final Map<int, Json> ai;
  final List<Json> discounts;
  final Json forecast;
  final List<Json> spikes;
  final Json branch;
  final VoidCallback onDiscounts;

  @override
  Widget build(BuildContext context) {
    final recs = <_Rec>[];
    void donate(Json item) => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateDonationScreen(branch: branch, preselected: item)));

    // 1. food about to expire → donate today
    final urgent = inv.where((i) => i['expiry_alert'] == 'critical').toList()..sort((a, b) => n(a['days_to_expiry']).compareTo(n(b['days_to_expiry'])));
    for (final i in urgent.take(2)) {
      final a = ai[i['inventory_id']];
      final days = n(i['days_to_expiry']).toInt();
      recs.add(_Rec(
        icon: Icons.volunteer_activism,
        color: W2W.error,
        priority: 3,
        title: tf('Donate {item} today', {'item': i['food_item']}),
        why: '${days == 0 ? t('It expires today.') : tf('It expires in {n} days.', {'n': days})} '
            '${a == null ? '' : tf('The models expect about {left} of the {qty} to stay unsold.', {'left': qtyText(a['expected_leftover'], i['unit']), 'qty': qtyText(i['quantity'], i['unit'])})}',
        action: t('Donate'),
        onAction: () => donate(i),
      ));
    }
    // 2. high AI waste risk (not already urgent) → donate or discount
    final risky = inv.where((i) => i['expiry_alert'] != 'critical' && i['expiry_alert'] != 'expired' && ai[i['inventory_id']]?['ai_waste_risk'] == 'High').toList();
    for (final i in risky.take(2)) {
      final a = ai[i['inventory_id']]!;
      recs.add(_Rec(
        icon: Icons.trending_down,
        color: W2W.tertiary,
        priority: 2,
        title: tf('High waste risk: {item}', {'item': i['food_item']}),
        why: tf('Stock {qty}, expected sales about {sold} before expiry ({days} days), so about {left} would be left.', {
          'qty': qtyText(i['quantity'], i['unit']),
          'sold': qtyText(a['expected_sold'], i['unit']),
          'days': i['days_to_expiry'],
          'left': qtyText(a['expected_leftover'], i['unit']),
          'acc': (deployedClassifierAccuracy * 100).toStringAsFixed(1),
        }),
        action: t('Donate'),
        onAction: () => donate(i),
      ));
    }
    // 3. discounts waiting for a decision
    final suggested = discounts.where((d) => d['status'] == 'suggested').length;
    if (suggested > 0) {
      recs.add(_Rec(
        icon: Icons.sell_outlined,
        color: W2W.primary,
        priority: 1,
        title: tf('{n} discount suggestions waiting', {'n': suggested}),
        why: t('Items that expire within 4 days, or that the AI marks as high risk, get a 15–50% discount so they sell before they are wasted.'),
        action: t('Review'),
        onAction: onDiscounts,
      ));
    }
    // 4. tomorrow's preparation from the demand forecast
    final days = List<Json>.from(forecast['days'] ?? []);
    if (days.length > 1) {
      final tm = days[1];
      final total = n(tm['total']), normal = n(tm['normal']);
      final diff = normal == 0 ? 0 : ((total - normal) / normal * 100).round();
      final promos = List.from(tm['promo_categories'] ?? []);
      recs.add(_Rec(
        icon: Icons.restaurant_menu,
        color: W2W.primary,
        priority: 1,
        title: tf('Prepare about {n} units tomorrow', {'n': fmt(total.round())}),
        why: [
          tf('Forecast for {day}: {w}.', {'day': _weekday('${tm['date']}'), 'w': t('weather:${tm['weather']}')}),
          if (diff != 0) tf('That is {p}% {dir} than a normal sunny day without offers.', {'p': diff.abs(), 'dir': diff > 0 ? t('more') : t('less')}),
          if (promos.isNotEmpty) tf('Discounts running on: {c}.', {'c': promos.map((c) => t('$c')).join('، ')}),
        ].join(' '),
      ));
    }
    // 5. waste spike
    if (spikes.isNotEmpty) {
      final s = spikes.first;
      recs.add(_Rec(
        icon: Icons.warning_amber_rounded,
        color: W2W.error,
        priority: 2,
        title: t('Check storage and preparation'),
        why: tf('{kg} kg were wasted on {date}; the usual limit for this branch is {limit} kg (30-day average + 2 standard deviations).', {
          'kg': fmt(n(s['wasted'])), 'date': fmtDate(s['waste_date'], year: false), 'limit': fmt(n(s['threshold']))}),
      ));
    }
    recs.sort((a, b) => b.priority.compareTo(a.priority));

    if (recs.isEmpty) {
      return Card(child: ListTile(leading: Icon(Icons.check_circle, color: W2W.primary), title: Text(t('Nothing needs your attention right now'))));
    }
    return Card(
      child: Column(children: [
        for (var i = 0; i < recs.length && i < 5; i++) ...[
          if (i > 0) const Divider(height: 1),
          _RecTile(rec: recs[i]),
        ],
      ]),
    );
  }
}

class _RecTile extends StatelessWidget {
  const _RecTile({required this.rec});
  final _Rec rec;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: CircleAvatar(backgroundColor: rec.color.withValues(alpha: .12), child: Icon(rec.icon, color: rec.color, size: 20)),
          title: Text(rec.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: Text(t('Why? Tap to see the reason'), style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
          trailing: rec.action == null
              ? null
              : FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 14)),
                  onPressed: rec.onAction,
                  child: Text(rec.action!),
                ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(10)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lightbulb_outline, size: 16, color: W2W.primary),
                const SizedBox(width: 6),
                Expanded(child: Text(rec.why, style: const TextStyle(fontSize: 13))),
              ]),
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------- forecast chart

class _ForecastChart extends StatefulWidget {
  const _ForecastChart({required this.forecast, required this.weather});
  final Json forecast;
  final List<Json>? weather;

  @override
  State<_ForecastChart> createState() => _ForecastChartState();
}

class _ForecastChartState extends State<_ForecastChart> {
  int? _touched;

  @override
  Widget build(BuildContext context) {
    final days = List<Json>.from(widget.forecast['days'] ?? []);
    // a new branch: no stock recorded yet, so there is nothing of its own to forecast
    if (days.isEmpty || widget.forecast['ready'] == false) {
      return Card(
        child: EmptyHint(
          icon: Icons.insights_outlined,
          title: t('The forecast starts with your first stock'),
          message: t('The AI forecasts only the kinds of food your branch works with. Add your stock and record waste, and the 7-day forecast will appear here.'),
        ),
      );
    }
    final historyDays = n(widget.forecast['history_days']).toInt();
    final maxY = days.map((d) => math.max(n(d['total']), n(d['normal'])).toDouble()).reduce(math.max) * 1.25;
    final normal = n(days.first['normal']).toDouble();
    final sel = _touched == null ? null : days[_touched!];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 190,
            child: BarChart(BarChartData(
              maxY: maxY,
              minY: 0,
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              extraLinesData: ExtraLinesData(horizontalLines: [
                HorizontalLine(
                  y: normal,
                  color: W2W.onSurfaceVariant.withValues(alpha: .6),
                  strokeWidth: 1,
                  dashArray: [5, 4],
                  label: HorizontalLineLabel(
                    show: true,
                    alignment: Alignment.topRight,
                    style: TextStyle(fontSize: 10, color: W2W.onSurfaceVariant),
                    labelResolver: (_) => t('normal day'),
                  ),
                ),
              ]),
              barTouchData: BarTouchData(
                touchCallback: (e, r) {
                  if (e.isInterestedForInteractions && r?.spot != null) setState(() => _touched = r!.spot!.touchedBarGroupIndex);
                },
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => W2W.onSurface,
                  getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                    '${_weekday('${days[g.x]['date']}')}\n${fmt(rod.toY.round())} ${t('units')}',
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 36, getTitlesWidget: (v, m) => v == m.max ? const SizedBox() : Text(fmt(v), style: const TextStyle(fontSize: 10)))),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    getTitlesWidget: (v, m) {
                      final d = days[v.toInt()];
                      return Column(mainAxisSize: MainAxisSize.min, children: [
                        const SizedBox(height: 4),
                        Icon(_weatherIcon('${d['weather']}'), size: 14, color: W2W.onSurfaceVariant),
                        Text(v.toInt() == 0 ? t('Today') : _weekday('${d['date']}'), style: const TextStyle(fontSize: 10)),
                      ]);
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < days.length; i++)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: n(days[i]['total']).toDouble(),
                      width: 22,
                      borderRadius: BorderRadius.circular(6),
                      color: i == _touched ? W2W.primary : (i == 0 ? W2W.primary.withValues(alpha: .85) : W2W.primaryContainer),
                    ),
                  ]),
              ],
            )),
          ),
          const SizedBox(height: 8),
          // be honest about how much of the branch's own data the estimate rests on
          if (historyDays < 14)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: W2W.tertiaryContainer.withValues(alpha: .35), borderRadius: BorderRadius.circular(10)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, size: 18, color: W2W.tertiary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tf('Early estimate: based on {n} days of your stock and the general pattern for your type of place. It gets more accurate as you use the app.', {'n': historyDays}),
                    style: TextStyle(fontSize: 12, color: W2W.onSurface),
                  ),
                ),
              ]),
            ),
          if (sel != null)
            _explain(sel)
          else
            Text(
              widget.weather == null
                  ? t('Tap a day to see why it is higher or lower. (Weather forecast not available – a normal sunny day is assumed.)')
                  : t('Tap a day to see why it is higher or lower. Uses the weather forecast for your branch and any approved discounts.'),
              style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant),
            ),
        ]),
      ),
    );
  }

  Widget _explain(Json d) {
    final total = n(d['total']), normal = n(d['normal']);
    final diff = normal == 0 ? 0 : ((total - normal) / normal * 100).round();
    final promos = List.from(d['promo_categories'] ?? []);
    final cats = List<Json>.from(d['categories'] ?? []);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${_weekday('${d['date']}')} · ${fmtDate(d['date'], year: false)} · ${fmt(total.round())} ${t('units')}', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text([
          tf('Weather: {w}.', {'w': t('weather:${d['weather']}')}),
          if (diff == 0) t('Same as a normal sunny day without offers.') else tf('{p}% {dir} than a normal sunny day without offers.', {'p': diff.abs(), 'dir': diff > 0 ? t('more') : t('less')}),
          if (promos.isNotEmpty) tf('Discounts running on: {c} (raise demand).', {'c': promos.map((c) => t('$c')).join('، ')}),
        ].join(' '), style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Text(cats.map((c) => '${t('${c['category']}')} ${fmt(n(c['qty']).round())}').join(' · '), style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- waste over time

class _WasteTrend extends StatelessWidget {
  const _WasteTrend({required this.series, required this.total, required this.prev});
  final List<Json> series;
  final num total;
  final num prev;

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) return Card(child: ListTile(title: Text(t('No waste recorded yet'))));
    final spots = [for (var i = 0; i < series.length; i++) FlSpot(i.toDouble(), n(series[i]['kg']).toDouble())];
    final maxY = math.max(spots.map((s) => s.y).reduce(math.max) * 1.25, 1.0);
    final change = prev == 0 ? null : ((total - prev) / prev * 100).round();
    final step = (series.length / 6).ceil().clamp(1, 10);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8, bottom: 8),
            child: Text(
              change == null
                  ? tf('{kg} kg wasted', {'kg': fmt(total)})
                  : tf('{kg} kg wasted · {p}% {dir} than the previous period', {'kg': fmt(total), 'p': change.abs(), 'dir': change > 0 ? t('more') : t('less')}),
              style: TextStyle(fontWeight: FontWeight.w700, color: change == null ? W2W.onSurface : (change > 0 ? W2W.error : W2W.primary)),
            ),
          ),
          SizedBox(
            height: 170,
            child: LineChart(LineChartData(
              minY: 0,
              maxY: maxY,
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => W2W.onSurface,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem('${fmtDate(series[s.x.toInt()]['date'], year: false)}\n${fmt(s.y)} ${t('kg')}',
                          const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                  ],
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 34, getTitlesWidget: (v, m) => v == m.max ? const SizedBox() : Text(fmt(v), style: const TextStyle(fontSize: 10)))),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (v, m) {
                      final i = v.toInt();
                      if (i < 0 || i >= series.length || (series.length - 1 - i) % step != 0) return const SizedBox();
                      return Padding(padding: const EdgeInsets.only(top: 4), child: Text(fmtDate(series[i]['date'], year: false), style: const TextStyle(fontSize: 10)));
                    },
                  ),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: W2W.tertiary,
                  barWidth: 3,
                  dotData: FlDotData(show: series.length <= 14),
                  belowBarData: BarAreaData(show: true, color: W2W.tertiary.withValues(alpha: .12)),
                ),
              ],
            )),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- waste by category (donut)

class _CategoryDonut extends StatefulWidget {
  const _CategoryDonut({required this.rows});
  final List<Json> rows;

  @override
  State<_CategoryDonut> createState() => _CategoryDonutState();
}

class _CategoryDonutState extends State<_CategoryDonut> {
  int _touched = -1;
  static const _colors = [Color(0xFF156A5C), Color(0xFF8E4E18), Color(0xFF4FA38F), Color(0xFFE09A57), Color(0xFF8CD8C6), Color(0xFF6B7B77)];

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    if (rows.isEmpty) return Card(child: ListTile(title: Text(t('No waste in this period'))));
    final total = rows.fold<num>(0, (s, r) => s + n(r['kg']));
    final sel = _touched >= 0 && _touched < rows.length ? rows[_touched] : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          SizedBox(
            width: 140,
            height: 140,
            child: Stack(alignment: Alignment.center, children: [
              PieChart(PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 42,
                pieTouchData: PieTouchData(touchCallback: (e, r) {
                  if (e.isInterestedForInteractions) setState(() => _touched = r?.touchedSection?.touchedSectionIndex ?? -1);
                }),
                sections: [
                  for (var i = 0; i < rows.length; i++)
                    PieChartSectionData(
                      value: n(rows[i]['kg']).toDouble(),
                      color: _colors[i % _colors.length],
                      radius: i == _touched ? 26 : 20,
                      showTitle: false,
                    ),
                ],
              )),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(fmt(sel == null ? total : n(sel['kg'])), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text(sel == null ? t('kg total') : t('${sel['category']}'), style: TextStyle(fontSize: 10, color: W2W.onSurfaceVariant)),
              ]),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < rows.length; i++)
                InkWell(
                  onTap: () => setState(() => _touched = _touched == i ? -1 : i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: _colors[i % _colors.length], borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 6),
                      Expanded(child: Text(t('${rows[i]['category']}'), style: TextStyle(fontSize: 12, fontWeight: i == _touched ? FontWeight.w800 : FontWeight.w500))),
                      Text('${(n(rows[i]['kg']) / total * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              if (sel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(tf('{kg} kg wasted · {co2} kg CO₂e', {'kg': fmt(n(sel['kg'])), 'co2': fmt(n(sel['co2']))}),
                      style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- expiry timeline

class _ExpiryTimeline extends StatelessWidget {
  const _ExpiryTimeline({required this.inv, required this.onTap});
  final List<Json> inv;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final expired = inv.where((i) => n(i['days_to_expiry']) < 0).length;
    final items = inv.where((i) => n(i['days_to_expiry']) >= 0 && n(i['days_to_expiry']) <= 7).toList()
      ..sort((a, b) => n(a['days_to_expiry']).compareTo(n(b['days_to_expiry'])));
    final expiredRow = expired == 0
        ? null
        : ListTile(
            dense: true,
            leading: Icon(Icons.delete_sweep_outlined, color: W2W.error),
            title: Text(tf('{n} batches already expired – record them as waste', {'n': expired}), style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          );
    if (items.isEmpty) {
      return Card(
        child: Column(children: [
          ListTile(leading: Icon(Icons.check_circle, color: W2W.primary), title: Text(t('Nothing expires in the next 7 days'))),
          ?expiredRow,
        ]),
      );
    }
    final groups = <String, List<Json>>{};
    for (final i in items.take(10)) {
      final d = n(i['days_to_expiry']).toInt();
      final g = d == 0 ? t('Today') : (d == 1 ? t('Tomorrow') : (d <= 3 ? t('In 2–3 days') : t('This week')));
      groups.putIfAbsent(g, () => []).add(i);
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (expiredRow != null) ...[expiredRow, const Divider()],
          for (final e in groups.entries) ...[
            Text(e.key, style: TextStyle(fontWeight: FontWeight.w800, color: _groupColor(e.value.first), fontSize: 13)),
            for (final i in e.value)
              InkWell(
                onTap: onTap,
                child: IntrinsicHeight(
                  child: Row(children: [
                    SizedBox(
                      width: 18,
                      child: Column(children: [
                        Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 9), decoration: BoxDecoration(color: _groupColor(i), shape: BoxShape.circle)),
                        Expanded(child: Container(width: 2, color: W2W.outline.withValues(alpha: .5))),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          Expanded(child: Text('${i['food_item']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text(qtyText(i['quantity'], i['unit']), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
                          const SizedBox(width: 8),
                          Text(fmtDate(i['expiry_date'], year: false), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 6),
          ],
        ]),
      ),
    );
  }

  Color _groupColor(Json i) => switch (i['expiry_alert']) { 'expired' || 'critical' => W2W.error, 'warning' => W2W.tertiary, _ => W2W.primary };
}

// ---------------------------------------------------------------- impact

class _Impact extends StatelessWidget {
  const _Impact({required this.k});
  final Json k;

  @override
  Widget build(BuildContext context) {
    final rescued = n(k['rescued_kg']), co2 = n(k['co2_avoided_kg']);
    Widget tile(IconData icon, String value, String label) => Expanded(
          child: Column(children: [
            Icon(icon, color: W2W.primary),
            const SizedBox(height: 4),
            FittedBox(child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
          ]),
        );
    return Card(
      color: W2W.surfaceLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Row(children: [
            tile(Icons.recycling, '${fmt(rescued)} ${t('kg')}', t('food rescued')),
            tile(Icons.restaurant, '≈ ${fmt((rescued / _kgPerMeal).round())}', t('meals')),
            tile(Icons.eco_outlined, '${fmt(co2)} ${t('kg')}', t('CO₂e avoided')),
          ]),
          const Divider(height: 22),
          Text(
            tf('Since the start: {kg} kg rescued and {co2} kg CO₂e avoided by this branch. Meals and CO₂e are estimates (about 0.42 kg per meal; CO₂e factor per food category).',
                {'kg': fmt(n(k['rescued_all_kg'])), 'co2': fmt(n(k['co2_avoided_all_kg']))}),
            style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- recent activity

class _Activity extends StatelessWidget {
  const _Activity({required this.rows});
  final List<Json> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Card(child: ListTile(title: Text(t('No activity yet'))));
    return Card(
      child: Column(children: [
        for (final r in rows)
          ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: W2W.surfaceLow,
              child: Icon(
                switch (r['type']) { 'waste' => Icons.delete_outline, 'stock' => Icons.add_box_outlined, _ => Icons.volunteer_activism_outlined },
                size: 16,
                color: r['type'] == 'waste' ? W2W.tertiary : W2W.primary,
              ),
            ),
            title: Text(
              switch (r['type']) {
                'waste' => tf('Waste recorded: {item}', {'item': r['title']}),
                'stock' => tf('Stock added: {item}', {'item': r['title']}),
                _ => tf('Donation {id}', {'id': r['title']}),
              },
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text([
              qtyText(r['qty'], r['unit']),
              if (r['status'] != null) pretty('${r['status']}'),
              fmtDate(r['at'], year: false),
            ].join(' · ')),
          ),
      ]),
    );
  }
}
