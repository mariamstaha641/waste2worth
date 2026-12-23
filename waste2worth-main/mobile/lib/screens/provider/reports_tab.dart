import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import 'package:intl/intl.dart';
import '../../config.dart';
import '../../data/export.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'inventory_tab.dart' show discountReason;

/// Reports: waste analysis (FR 2, FR 7), demand forecast (FR 2), smart discounts (FR 4).
class ReportsTab extends StatelessWidget {
  const ReportsTab({super.key, required this.branch});
  final Json branch;

  @override
  Widget build(BuildContext context) {
    final id = branch['branch_id'] as int;
    return DefaultTabController(
      length: 3,
      child: Column(children: [
        TabBar(tabs: [Tab(text: t('Waste analysis')), Tab(text: t('Forecast')), Tab(text: t('Discounts'))]),
        Expanded(
          child: TabBarView(children: [
            _WasteAnalysis(branchId: id),
            _Forecast(branchId: id),
            _Discounts(branchId: id),
          ]),
        ),
      ]),
    );
  }
}

List<Color> get _palette => [W2W.primary, W2W.tertiary, Color(0xFF4F9D8C), Color(0xFFE08E45), Color(0xFF8CD8C6), Color(0xFF6F7976), W2W.error, Color(0xFF2E7D32)];

class _WasteAnalysis extends StatefulWidget {
  const _WasteAnalysis({required this.branchId});
  final int branchId;

  @override
  State<_WasteAnalysis> createState() => _WasteAnalysisState();
}

class _WasteAnalysisState extends State<_WasteAnalysis> {
  int _days = 30;
  String? _cat;
  final _key = GlobalKey<AsyncViewState<List<Json>>>();

  static String _catOf(Json r) => '${(((r['inventory'] as Map)['food_item'] as Map)['food_category'] as Map)['name']}';

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Json>>(
      key: _key,
      // twice the period, so the previous period can be compared
      load: () => Repo.wasteRecords(widget.branchId, DateTime.now().subtract(Duration(days: _days * 2 - 1))),
      builder: (context, all, reload) {
        final today = DateUtils.dateOnly(DateTime.now());
        final from = today.subtract(Duration(days: _days - 1));
        DateTime day(Json r) => DateTime.parse('${r['waste_date']}');
        final cats = all.map(_catOf).toSet().toList()..sort();
        final inCat = all.where((r) => _cat == null || _catOf(r) == _cat).toList();
        final rows = inCat.where((r) => !day(r).isBefore(from)).toList();
        final prev = inCat.where((r) => day(r).isBefore(from)).toList();
        final total = rows.fold<num>(0, (s, r) => s + n(r['quantity']));
        final prevTotal = prev.fold<num>(0, (s, r) => s + n(r['quantity']));
        final change = prevTotal == 0 ? null : (total - prevTotal) / prevTotal * 100;
        final byReason = <String, num>{}, byCat = <String, num>{}, byDay = <int, num>{};
        for (final r in rows) {
          byReason.update(r['waste_reason'] as String, (v) => v + n(r['quantity']), ifAbsent: () => n(r['quantity']));
          byCat.update(_catOf(r), (v) => v + n(r['quantity']), ifAbsent: () => n(r['quantity']));
          final i = day(r).difference(from).inDays;
          byDay.update(i, (v) => v + n(r['quantity']), ifAbsent: () => n(r['quantity']));
        }
        final entries = byReason.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final catEntries = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final maxDay = byDay.values.fold<num>(0, (m, v) => v > m ? v : m);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // filters
            Row(children: [
              Expanded(
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [for (final d in [7, 30, 90]) ButtonSegment(value: d, label: Text(tf('{n} days', {'n': d})))],
                  selected: {_days},
                  onSelectionChanged: (v) {
                    setState(() => _days = v.first);
                    _key.currentState?.reload();
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: t('Export CSV'),
                onPressed: rows.isEmpty
                    ? null
                    : () => exportCsv('waste_${_days}d.csv', [t('Date'), t('Item'), t('Category'), t('Reason'), t('Quantity'), t('Unit')], [
                          for (final r in rows)
                            [r['waste_date'], ((r['inventory'] as Map)['food_item'] as Map)['name'], t(_catOf(r)), pretty(r['waste_reason']), r['quantity'], (r['inventory'] as Map)['unit']]
                        ]),
                icon: const Icon(Icons.download_outlined),
              ),
            ]),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(label: Text(t('All categories')), selected: _cat == null, onSelected: (_) => setState(() => _cat = null)),
                ),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      avatar: Icon(CategoryIcon.iconFor(c), size: 16),
                      label: Text(t(c)),
                      selected: _cat == c,
                      onSelected: (v) => setState(() => _cat = v ? c : null),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: StatCard(
                  icon: Icons.delete_outline,
                  value: '${fmt(total)} ${t('kg')}',
                  label: tf('Wasted in {n} days', {'n': _days}),
                  color: W2W.error,
                  badge: change == null ? null : '${change > 0 ? '▲' : '▼'} ${change.abs().round()}%',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  icon: Icons.search,
                  value: entries.isEmpty ? '-' : pretty(entries.first.key),
                  label: t('Top root cause'),
                  color: W2W.tertiary,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: StatCard(icon: Icons.calendar_today_outlined, value: '${fmt(total / _days)} ${t('kg')}', label: t('Average per day'))),
              const SizedBox(width: 12),
              Expanded(child: StatCard(icon: Icons.receipt_long_outlined, value: '${rows.length}', label: t('Waste records'), color: W2W.onSurfaceVariant)),
            ]),
            if (rows.isEmpty)
              EmptyHint(icon: Icons.eco_outlined, title: t('No waste in this period'), message: t('Great job – nothing was thrown away. Try a longer period to compare.'))
            else ...[
              SectionTitle(t('Waste per day'), trailing: Text(t('kg'), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant))),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
                  child: SizedBox(
                    height: 180,
                    child: BarChart(BarChartData(
                      maxY: (maxDay * 1.2).toDouble().clamp(1, double.infinity),
                      gridData: const FlGridData(drawVerticalLine: false),
                      borderData: FlBorderData(show: false),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipItem: (g, _, rod, _) => BarTooltipItem(
                            '${fmtDate(from.add(Duration(days: g.x)).toIso8601String(), year: false)}\n${fmt(rod.toY)} ${t('kg')}',
                            const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 36,
                            getTitlesWidget: (v, m) => v == m.max ? const SizedBox() : Text(fmt(v), style: const TextStyle(fontSize: 10)))),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 22,
                            // bar charts draw a title for every bar, so only keep every few days (counted back from today)
                            getTitlesWidget: (v, m) {
                              final i = v.toInt(), step = _days <= 7 ? 1 : (_days <= 30 ? 7 : 15);
                              if ((_days - 1 - i) % step != 0) return const SizedBox();
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(DateFormat('d/M').format(from.add(Duration(days: i))), style: const TextStyle(fontSize: 10)),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < _days; i++)
                          BarChartGroupData(x: i, barRods: [
                            BarChartRodData(
                              toY: (byDay[i] ?? 0).toDouble(),
                              width: _days <= 7 ? 18 : (_days <= 30 ? 6 : 2.5),
                              color: (byDay[i] ?? 0) == maxDay && maxDay > 0 ? W2W.error : W2W.primary,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                            ),
                          ]),
                      ],
                    )),
                  ),
                ),
              ),
              SectionTitle(t('Waste by reason')),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    SizedBox(
                      height: 140,
                      width: 140,
                      child: PieChart(PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 32,
                        sections: [
                          for (final (i, e) in entries.indexed)
                            PieChartSectionData(
                              value: e.value.toDouble(),
                              color: _palette[i % _palette.length],
                              radius: 36,
                              title: e.value / total >= .08 ? '${(e.value / total * 100).round()}%' : '',
                              titleStyle: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                        ],
                      )),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final (i, e) in entries.indexed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(children: [
                              Container(width: 10, height: 10, decoration: BoxDecoration(color: _palette[i % _palette.length], borderRadius: BorderRadius.circular(3))),
                              const SizedBox(width: 6),
                              Expanded(child: Text(pretty(e.key), style: const TextStyle(fontSize: 13))),
                              Text('${fmt(e.value)} ${t('kg')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ]),
                          ),
                      ]),
                    ),
                  ]),
                ),
              ),
              SectionTitle(t('Waste by category')),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    for (final e in catEntries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Icon(CategoryIcon.iconFor(e.key), size: 18, color: W2W.primary),
                          const SizedBox(width: 8),
                          SizedBox(width: 90, child: Text(t(e.key), style: const TextStyle(fontSize: 13))),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(value: e.value / catEntries.first.value, minHeight: 10, backgroundColor: W2W.surfaceLow,
                                  color: e == catEntries.first ? W2W.error : W2W.primary),
                            ),
                          ),
                          SizedBox(width: 64, child: Text('${fmt(e.value)} ${t('kg')}', textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                        ]),
                      ),
                  ]),
                ),
              ),
              SectionTitle(t('Recent waste records')),
              for (final r in rows.take(20))
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CategoryIcon(_catOf(r)),
                    title: Text('${((r['inventory'] as Map)['food_item'] as Map)['name']}'),
                    subtitle: Text('${fmtDate(r['waste_date'])} · ${pretty(r['waste_reason'])}'),
                    trailing: Text(qtyText(r['quantity'], (r['inventory'] as Map)['unit']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _Forecast extends StatelessWidget {
  const _Forecast({required this.branchId});
  final int branchId;

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Json>>(
      load: () => Repo.forecasts(branchId),
      builder: (context, rows, reload) {
        if (rows.isEmpty) {
          return EmptyState(
            icon: Icons.query_stats,
            title: t('The forecast starts with your first stock'),
            message: t('The AI forecasts only the kinds of food your branch works with. Add your stock and record waste, and the 7-day forecast will appear here.'),
          );
        }
        final latestModel = rows.map((r) => r['model_version'] as String).reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
        final data = rows.where((r) => r['model_version'] == latestModel).toList();
        final days = <String, List<num>>{};
        for (final r in data) {
          final d = r['forecast_date'] as String;
          final v = days.putIfAbsent(d, () => [0, 0, 0]);
          v[0] += n(r['predicted_quantity']);
          if (r['actual_quantity'] != null) {
            v[1] += n(r['actual_quantity']);
            v[2] = 1;
          }
        }
        final keys = days.keys.toList()..sort();
        final today = DateTime.now().toIso8601String().substring(0, 10);
        final next = data.where((r) => (r['forecast_date'] as String).compareTo(today) >= 0).toList();
        final byCat = <String, num>{};
        for (final r in next) {
          final c = ((r['food_item'] as Map)['food_category'] as Map)['name'] as String;
          byCat.update(c, (v) => v + n(r['predicted_quantity']), ifAbsent: () => n(r['predicted_quantity']));
        }
        final avgConf = data.fold<num>(0, (s, r) => s + n(r['confidence_level'])) / data.length;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(children: [
              Text(t('SMART LOGISTICS'), style: TextStyle(color: W2W.primary, fontWeight: FontWeight.w700)),
              const Spacer(),
            ]),
            Text(t('Predict demand and plan your stock smarter.'), style: TextStyle(color: W2W.onSurfaceVariant)),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                child: Text(tf('Decision Tree running inside the database · test error {e}%', {'e': deployedForecastMape}),
                    style: TextStyle(fontSize: 12, color: W2W.primary)),
              ),
              TextButton.icon(
                onPressed: () async {
                  try {
                    await Repo.refreshForecasts();
                    if (context.mounted) toast(context, t('Forecast updated'));
                    reload();
                  } catch (e) {
                    if (context.mounted) toast(context, errorText(e), error: true);
                  }
                },
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(t('Refresh forecast')),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: StatCard(icon: Icons.trending_up, value: fmt(next.fold<num>(0, (s, r) => s + n(r['predicted_quantity']))), label: t('Predicted (next days)'))),
              const SizedBox(width: 12),
              Expanded(
                  child: StatCard(
                      icon: Icons.verified, value: '${(100 - deployedForecastMape).toStringAsFixed(1)}%', label: t('Model accuracy (test set)'), color: W2W.tertiary)),
            ]),
            SectionTitle(t('Demand velocity')),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 20, 20, 8),
                child: SizedBox(
                  height: 220,
                  child: LineChart(LineChartData(
                    minY: 0,
                    gridData: const FlGridData(drawVerticalLine: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: true, reservedSize: 44, getTitlesWidget: (v, m) => Text(fmt(v), style: const TextStyle(fontSize: 10)))),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 3,
                          getTitlesWidget: (v, m) {
                            final i = v.toInt();
                            if (i < 0 || i >= keys.length) return const SizedBox();
                            return Text(DateFormat('d/M').format(DateTime.parse(keys[i])), style: const TextStyle(fontSize: 10));
                          },
                        ),
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [for (var i = 0; i < keys.length; i++) FlSpot(i.toDouble(), days[keys[i]]![0].toDouble())],
                        isCurved: true,
                        color: W2W.primary,
                        barWidth: 3,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(show: true, color: W2W.primary.withValues(alpha: .1)),
                      ),
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < keys.length; i++)
                            if (days[keys[i]]![2] == 1) FlSpot(i.toDouble(), days[keys[i]]![1].toDouble()),
                        ],
                        isCurved: true,
                        color: W2W.tertiary,
                        barWidth: 2,
                        dashArray: [6, 4],
                        dotData: const FlDotData(show: false),
                      ),
                    ],
                  )),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.circle, size: 10, color: W2W.primary), Text(t(' Predicted   ')),
                Icon(Icons.circle, size: 10, color: W2W.tertiary), Text(t(' Actual')),
              ]),
            ),
            SectionTitle(t('Category forecast'), trailing: Text(tf('avg. confidence {n}%', {'n': (avgConf * 100).toStringAsFixed(0)}), style: const TextStyle(fontSize: 12))),
            for (final e in (byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CategoryIcon(e.key),
                  title: Text(t(e.key), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(tf('Prepare about {n} units / day', {'n': fmt(e.value / (next.map((r) => r['forecast_date']).toSet().length.clamp(1, 99)))})),
                  trailing: Text(fmt(e.value), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Discounts extends StatefulWidget {
  const _Discounts({required this.branchId});
  final int branchId;

  @override
  State<_Discounts> createState() => _DiscountsState();
}

class _DiscountsState extends State<_Discounts> {
  final _key = GlobalKey<AsyncViewState<List<Json>>>();

  Future<List<Json>> _load() async {
    final r = await Future.wait([Repo.discounts(widget.branchId), Repo.inventoryAi(widget.branchId)]);
    final ai = r[1] as Map<int, Json>;
    return [for (final d in r[0] as List<Json>) {...d, 'ai': ai[d['inventory_id']]}];
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Json>>(
      key: _key,
      load: _load,
      builder: (context, rows, reload) {
        final suggested = rows.where((r) => r['status'] == 'suggested').toList();
        final running = rows.where((r) => r['status'] == 'approved').toList();
        num value(Json r) => n(r['discounted_price']) * n((r['inventory'] as Map)['quantity']);
        final recover = rows.fold<num>(0, (s, r) => s + value(r));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: W2W.surfaceLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.local_offer, color: W2W.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t('Smart discount suggestions'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                  ]),
                  const SizedBox(height: 6),
                  Text(t('The system looks at the expiry date and the AI waste risk of every batch and suggests a discount so it sells before it becomes waste.'),
                      style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    StatusChip(t('≤ 1 day → 50%'), color: W2W.error),
                    StatusChip(t('2 days → 30%'), color: W2W.tertiary),
                    StatusChip(t('AI high risk → 25%'), color: W2W.tertiary),
                    StatusChip(t('≤ 4 days → 15%')),
                  ]),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final count = await Repo.suggestDiscounts();
                        if (context.mounted) toast(context, tf('{n} new suggestions', {'n': count}));
                        reload();
                      } catch (e) {
                        if (context.mounted) toast(context, errorText(e), error: true);
                      }
                    },
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(t('Scan inventory now')),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: StatCard(icon: Icons.pending_actions, value: '${suggested.length}', label: t('Waiting for your decision'), color: W2W.tertiary)),
              const SizedBox(width: 12),
              Expanded(child: StatCard(icon: Icons.sell_outlined, value: '${fmt(recover)} ${t('EGP')}', label: t('Value you can still recover'))),
            ]),
            if (rows.isEmpty)
              EmptyHint(icon: Icons.local_offer_outlined, title: t('No discount suggestions right now'), message: t('Press "Scan inventory now" after adding stock – items close to expiry get a suggestion.')),
            if (suggested.isNotEmpty) SectionTitle(tf('Suggested ({n})', {'n': suggested.length})),
            for (final r in suggested) _DiscountCard(r: r, onChanged: reload),
            if (running.isNotEmpty) SectionTitle(tf('Running now ({n})', {'n': running.length})),
            for (final r in running) _DiscountCard(r: r, onChanged: reload),
          ],
        );
      },
    );
  }
}

class _DiscountCard extends StatelessWidget {
  const _DiscountCard({required this.r, required this.onChanged});
  final Json r;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final inv = r['inventory'] as Map;
    final pct = n(r['percentage']);
    final days = DateTime.tryParse('${inv['expiry_date']}')?.difference(DateUtils.dateOnly(DateTime.now())).inDays ?? 0;
    final reason = discountReason({...inv, 'ai': r['ai']});
    final risk = (r['ai'] as Map?)?['ai_waste_risk'];
    final suggested = r['status'] == 'suggested';
    final value = n(r['discounted_price']) * n(inv['quantity']);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: (pct >= 30 ? W2W.error : W2W.tertiary).withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
              child: Text('-${fmt(pct)}%', style: TextStyle(fontWeight: FontWeight.w800, color: pct >= 30 ? W2W.error : W2W.tertiary)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${inv['food_item']['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('${qtyText(inv['quantity'], inv['unit'])} · ${days <= 0 ? t('Expires today') : tf('{n} days left', {'n': days})}',
                    style: TextStyle(color: W2W.onSurfaceVariant, fontSize: 13)),
              ]),
            ),
            if (!suggested) StatusChip(t('Running'), icon: Icons.play_arrow_rounded),
          ]),
          const SizedBox(height: 10),
          // why
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.lightbulb_outline, size: 16, color: W2W.primary),
                const SizedBox(width: 6),
                Text(t('Why this discount?'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
              const SizedBox(height: 4),
              Text(tf('Because it {reason}.', {'reason': reason}), style: const TextStyle(fontSize: 13)),
              if (risk != null)
                Text(tf('AI waste risk: {level}', {'level': t('$risk')}), style: TextStyle(fontSize: 12,
                    color: risk == 'High' ? W2W.error : (risk == 'Medium' ? W2W.tertiary : W2W.primary), fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Text('${fmt(n(r['original_price']))} ${t('EGP')}', style: TextStyle(decoration: TextDecoration.lineThrough, color: W2W.onSurfaceVariant)),
            Icon(Icons.arrow_forward, size: 16, color: W2W.onSurfaceVariant),
            Text(' ${fmt(n(r['discounted_price']))} ${t('EGP')}', style: TextStyle(fontWeight: FontWeight.w800, color: W2W.primary, fontSize: 16)),
            const Spacer(),
            Text(tf('≈ {v} EGP recovered', {'v': fmt(value)}), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
          ]),
          if (suggested) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [
              for (final p in [15, 25, 30, 50])
                ChoiceChip(
                  label: Text('-$p%'),
                  selected: pct.round() == p,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) async {
                    await Repo.setDiscountPercentage(r['discount_id'] as int, p);
                    onChanged();
                  },
                ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await Repo.setDiscountStatus(r['discount_id'] as int, 'rejected');
                    if (context.mounted) toast(context, t('Suggestion rejected'));
                    onChanged();
                  },
                  child: Text(t('Reject')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () async {
                    await Repo.setDiscountStatus(r['discount_id'] as int, 'approved');
                    if (context.mounted) toast(context, t('Discount approved'));
                    onChanged();
                  },
                  child: Text(t('Approve')),
                ),
              ),
            ]),
          ] else
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () async {
                  if (!await confirm(context, t('Stop this discount?'), t('The item goes back to its normal price.'), ok: t('Stop'))) return;
                  await Repo.setDiscountStatus(r['discount_id'] as int, 'expired');
                  onChanged();
                },
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: Text(t('Stop discount')),
              ),
            ),
        ]),
      ),
    );
  }
}
