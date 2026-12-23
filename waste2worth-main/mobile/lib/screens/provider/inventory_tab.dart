import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'add_inventory_screen.dart';
import 'create_donation_screen.dart';
import '../common/chef_screen.dart';

/// Inventory overview + expiry alerts (FR 1) with quick "record waste" and "donate" actions.
class InventoryTab extends StatefulWidget {
  const InventoryTab({super.key, required this.branch, required this.profile, this.filterRequest});
  final Json branch;
  final Json profile;
  /// Home screen sets this to jump straight to the batches that need action.
  final ValueNotifier<String?>? filterRequest;

  @override
  State<InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends State<InventoryTab> {
  final _key = GlobalKey<AsyncViewState<List<Json>>>();
  String _filter = 'all';
  String _search = '';
  String? _category;
  String _sort = 'expiry';

  int get _branchId => widget.branch['branch_id'] as int;

  @override
  void initState() {
    super.initState();
    widget.filterRequest?.addListener(_applyRequest);
    Repo.changes.addListener(_onChanged);
  }

  void _onChanged() => _key.currentState?.reload();

  @override
  void dispose() {
    widget.filterRequest?.removeListener(_applyRequest);
    Repo.changes.removeListener(_onChanged);
    super.dispose();
  }

  void _applyRequest() {
    final f = widget.filterRequest?.value;
    if (f != null) {
      setState(() => _filter = f);
      widget.filterRequest!.value = null;
    }
  }

  Future<void> _addStock() async {
    final added = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AddInventoryScreen(branch: widget.branch)));
    if (added == true) _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addStock,
        icon: const Icon(Icons.add),
        label: Text(t('Add stock')),
      ),
      body: AsyncView<List<Json>>(
        key: _key,
        load: () async {
          final r = await Future.wait([Repo.inventory(_branchId), Repo.inventoryAi(_branchId)]);
          final ai = r[1] as Map<int, Json>;
          return [for (final i in r[0] as List<Json>) {...i, 'ai': ai[i['inventory_id']]}];
        },
        builder: (context, all, reload) {
          bool match(Json i, String f) => switch (f) {
                'all' => true,
                'action' => i['expiry_alert'] == 'expired' || i['expiry_alert'] == 'critical',
                'ai' => (i['ai'] as Json?)?['ai_waste_risk'] == 'High',
                _ => i['expiry_alert'] == f,
              };
          int count(String f) => all.where((i) => match(i, f)).length;
          final cats = all.map((i) => '${i['category']}').toSet().toList()..sort();
          int risk(Json i) => switch ('${(i['ai'] as Json?)?['ai_waste_risk']}') { 'High' => 0, 'Medium' => 1, _ => 2 };
          final items = all.where((i) {
            final okFilter = match(i, _filter);
            final okCat = _category == null || i['category'] == _category;
            final okSearch = _search.isEmpty ||
                '${i['food_item']} ${i['batch_number']} ${i['category']} ${t('${i['category']}')}'.toLowerCase().contains(_search.toLowerCase());
            return okFilter && okCat && okSearch;
          }).toList()
            ..sort((a, b) => switch (_sort) {
                  'risk' => risk(a).compareTo(risk(b)) != 0 ? risk(a).compareTo(risk(b)) : '${a['expiry_date']}'.compareTo('${b['expiry_date']}'),
                  'qty' => n(b['quantity']).compareTo(n(a['quantity'])),
                  'name' => '${a['food_item']}'.compareTo('${b['food_item']}'),
                  _ => '${a['expiry_date']}'.compareTo('${b['expiry_date']}'),
                });
          final totalKg = all.where((i) => i['unit'] == 'kg').fold<num>(0, (s, i) => s + n(i['quantity']));
          // header widgets first, then the cards – built lazily as they scroll into view (up to 200 batches)
          final header = <Widget>[
              Text(t('Inventory'), style: Theme.of(context).textTheme.headlineMedium),
              Text(t('Take action before food goes to waste.'), style: TextStyle(color: W2W.onSurfaceVariant)),
              const SizedBox(height: 12),
              // summary – each number is also a filter
              Row(children: [
                _Mini(icon: Icons.inventory_2_outlined, value: '${all.length}', label: t('Batches'), onTap: () => setState(() => _filter = 'all')),
                _Mini(icon: Icons.scale_outlined, value: fmt(totalKg), label: t('kg in stock')),
                _Mini(icon: Icons.notification_important_outlined, value: '${count('action')}', label: t('Need action'), color: W2W.error,
                    onTap: () => setState(() => _filter = 'action')),
                _Mini(icon: Icons.auto_awesome, value: '${count('ai')}', label: t('AI high risk'), color: W2W.tertiary,
                    onTap: () => setState(() => _filter = 'ai')),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(hintText: t('Search item, batch or category'), prefixIcon: Icon(Icons.search), isDense: true),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: t('Sort'),
                  initialValue: _sort,
                  onSelected: (v) => setState(() => _sort = v),
                  itemBuilder: (_) => [
                    for (final o in [('expiry', t('Expiry – soonest first')), ('risk', t('AI waste risk – highest first')), ('qty', t('Quantity – largest first')), ('name', t('Name A–Z'))])
                      PopupMenuItem(value: o.$1, child: Row(children: [
                        Icon(_sort == o.$1 ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18, color: W2W.primary),
                        const SizedBox(width: 8),
                        Text(o.$2),
                      ])),
                  ],
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(color: W2W.card, border: Border.all(color: W2W.outline), borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.sort, color: W2W.primary),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final f in ['all', 'action', 'warning', 'ai', 'ok'])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text('${switch (f) { 'ok' => t('Fresh'), 'action' => t('Needs action'), 'warning' => t('Use soon'), 'ai' => t('AI high risk'), _ => t('All') }} (${count(f)})'),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final c in cats)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: FilterChip(
                        avatar: Icon(CategoryIcon.iconFor(c), size: 16, color: W2W.primary),
                        label: Text(t(c), style: const TextStyle(fontSize: 12)),
                        selected: _category == c,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (v) => setState(() => _category = v ? c : null),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              if (all.isEmpty)
                EmptyHint(
                  icon: Icons.inventory_2_outlined,
                  title: t('No stock yet'),
                  message: t('No stock yet. Add your first batch to start tracking expiry dates.'),
                  action: FilledButton.icon(onPressed: _addStock, icon: const Icon(Icons.add), label: Text(t('Add stock'))),
                )
              else if (items.isEmpty)
                EmptyHint(icon: Icons.search_off, title: t('No items here'), message: t('Nothing matches this filter or search.'), action: TextButton(onPressed: () => setState(() { _filter = 'all'; _category = null; }), child: Text(t('Clear filters')))),
          ];
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: header.length + items.length,
            itemBuilder: (context, k) => k < header.length
                ? header[k]
                : _InventoryCard(key: ValueKey(items[k - header.length]['inventory_id']), item: items[k - header.length], branch: widget.branch, onChanged: reload),
          );
        },
      ),
    );
  }
}

class _InventoryCard extends StatelessWidget {
  const _InventoryCard({super.key, required this.item, required this.branch, required this.onChanged});
  final Json item;
  final Json branch;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final alert = item['expiry_alert'] as String;
    final days = n(item['days_to_expiry']).toInt();
    // red only for a real alert (expired / last day), amber for "use soon", green otherwise
    final color = switch (alert) { 'expired' || 'critical' => W2W.error, 'warning' => W2W.tertiary, _ => W2W.primary };
    final dayText = days < 0 ? t('Expired') : (days == 0 ? t('Expires today') : tf('{n} days left', {'n': days}));
    final ai = item['ai'] as Json?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: color, width: 4))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // 1. name + status
                Row(children: [
                  CategoryIcon(item['category']),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${item['food_item']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
                  StatusChip(dayText, color: color),
                  PopupMenuButton<String>(
                    tooltip: t('More actions'),
                    icon: Icon(Icons.more_vert, color: W2W.onSurfaceVariant),
                    onSelected: (v) => switch (v) {
                      'discount' => _discount(context),
                      'chef' => Navigator.push(context, MaterialPageRoute(builder: (_) => ChefScreen(canUseInventory: true, startWith: '${item['food_item']}'))),
                      _ => _adjust(context),
                    },
                    itemBuilder: (_) => [
                      if (alert != 'expired') PopupMenuItem(value: 'discount', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const Icon(Icons.local_offer_outlined), title: Text(t('Start a discount')))),
                      if (alert != 'expired') PopupMenuItem(value: 'chef', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const Icon(Icons.soup_kitchen_outlined), title: Text(t('Recipes with this item')))),
                      PopupMenuItem(value: 'adjust', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const Icon(Icons.edit_note), title: Text(t('Correct the quantity')))),
                    ],
                  ),
                ]),
                const SizedBox(height: 12),
                // 2. quantity | expiry – always in the same order and place
                Row(children: [
                  Expanded(child: _Fact(label: t('Quantity'), value: qtyText(item['quantity'], item['unit']))),
                  Expanded(child: _Fact(label: t('Expires'), value: fmtDate(item['expiry_date']), color: alert == 'ok' ? null : color)),
                ]),
              ]),
            ),
            // 3. small details: batch, dates, price, AI – folded by default
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                dense: true,
                tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Row(children: [
                  if (ai != null) ...[
                    Icon(Icons.auto_awesome, size: 14, color: _riskColor(ai)),
                    const SizedBox(width: 4),
                    Text(tf('AI risk: {level}', {'level': t('${ai['ai_waste_risk']}')}), style: TextStyle(fontSize: 12, color: _riskColor(ai), fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                  ],
                  Text(t('Details'), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
                ]),
                children: [
                  _detail(t('Batch number'), '${item['batch_number']}'),
                  if (item['received_date'] != null) _detail(t('Received'), fmtDate(item['received_date'])),
                  if (item['unit_price'] != null) _detail(t('Unit price'), '${fmt(n(item['unit_price']))} ${t('EGP')}'),
                  if (ai != null) ...[
                    _detail(t('AI waste risk'), t('${ai['ai_waste_risk']}')),
                    _detail(t('Expected leftover'), qtyText(ai['expected_leftover'], item['unit'])),
                  ],
                ],
              ),
            ),
            // 4. actions – Donate is the main decision (dark green), waste is secondary
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: alert == 'expired'
                        ? OutlinedButton.styleFrom(foregroundColor: W2W.error, side: BorderSide(color: W2W.error))
                        : null,
                    onPressed: () => _recordWaste(context),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(t('Record waste')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: alert == 'expired'
                      ? Tooltip(
                          message: t('Expired food cannot be donated'),
                          child: OutlinedButton.icon(
                            onPressed: () => toast(context, t('This food has expired, so it cannot be donated. Record it as waste instead.'), error: true),
                            icon: const Icon(Icons.block, size: 18),
                            label: Text(t('Donate')),
                          ),
                        )
                      : FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => CreateDonationScreen(branch: branch, preselected: item)));
                            onChanged();
                          },
                          icon: const Icon(Icons.volunteer_activism, size: 18),
                          label: Text(t('Donate')),
                        ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  static Color _riskColor(Json ai) => switch ('${ai['ai_waste_risk']}') { 'High' => W2W.error, 'Medium' => W2W.tertiary, _ => W2W.primary };

  Widget _detail(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: W2W.onSurfaceVariant))),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      );

  Future<void> _discount(BuildContext context) async {
    final msg = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _DiscountSheet(item: item));
    if (msg != null && context.mounted) toast(context, msg);
  }

  Future<void> _adjust(BuildContext context) async {
    final r = await inputSheet(
      context,
      title: t('Correct the quantity'),
      subtitle: tf('{item} · batch {b}', {'item': item['food_item'], 'b': item['batch_number']}),
      fields: [
        SheetField(t('Counted quantity'),
            initial: fmt(n(item['quantity'])).replaceAll(',', ''),
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            suffix: unitLabel(item['unit']),
            icon: Icons.inventory_2_outlined,
            validator: (v) => (num.tryParse(v.replaceAll(',', '.')) ?? -1) < 0 ? t('Enter a quantity of 0 or more') : null),
      ],
      help: t('Use this after a stock count. To throw food away, use "Record waste" so it counts in the reports.'),
    );
    final v = r == null ? null : num.parse(r.first.replaceAll(',', '.'));
    if (v == null) return;
    try {
      await Repo.setInventoryQuantity(item['inventory_id'] as int, v);
      if (context.mounted) toast(context, tf('Quantity updated to {q}', {'q': qtyText(v, item['unit'])}));
      onChanged();
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }

  Future<void> _recordWaste(BuildContext context) async {
    final msg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RecordWasteSheet(item: item),
    );
    if (msg != null) {
      if (context.mounted) toast(context, msg);
      onChanged();
    }
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
        SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color ?? W2W.onSurface)),
      ]);
}

/// Record waste in under 2 minutes (NFR 5 usability target).
class RecordWasteSheet extends StatefulWidget {
  const RecordWasteSheet({super.key, required this.item});
  final Json item;

  @override
  State<RecordWasteSheet> createState() => _RecordWasteSheetState();
}

class _RecordWasteSheetState extends State<RecordWasteSheet> {
  final _qty = TextEditingController();
  final _notes = TextEditingController();
  String _reason = 'expired';
  bool _busy = false;

  static final reasons = ['expired', 'overproduction', 'low_demand', 'storage_issue', 'spoiled', 'damaged', 'other'];

  Future<void> _save() async {
    final q = num.tryParse(_qty.text);
    if (q == null || q <= 0) return toast(context, t('Enter a quantity greater than 0'), error: true);
    if (q > n(widget.item['quantity'])) return toast(context, t('Quantity is more than what is in stock'), error: true);
    setState(() => _busy = true);
    try {
      await Repo.recordWaste({
        'inventory_id': widget.item['inventory_id'],
        'quantity': q,
        'waste_reason': _reason,
        'notes': _notes.text.isEmpty ? null : _notes.text,
        'waste_date': DateTime.now().toIso8601String().substring(0, 10),
      });
      final left = n(widget.item['quantity']) - q;
      await db.from('inventory').update({'quantity': left}).eq('inventory_id', widget.item['inventory_id']);
      Repo.changed();
      if (mounted) {
        Navigator.pop(context, tf('{q} of {item} recorded as waste – {left} left', {
          'q': qtyText(q, widget.item['unit']), 'item': widget.item['food_item'], 'left': qtyText(left, widget.item['unit'])}));
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true, onRetry: _save);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Record waste'), style: Theme.of(context).textTheme.headlineSmall),
        Text('${widget.item['food_item']} · ${tf('{qty} in stock', {'qty': qtyText(widget.item['quantity'], widget.item['unit'])})}',
            style: TextStyle(color: W2W.onSurfaceVariant)),
        SizedBox(height: 16),
        TextField(
          controller: _qty,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: t('Quantity wasted'), suffixText: unitLabel(widget.item['unit'])),
        ),
        SizedBox(height: 8),
        // one tap for the common amounts
        Wrap(spacing: 6, children: [
          for (final f in [0.25, 0.5, 1.0])
            ActionChip(
              label: Text(f == 1.0 ? t('All of it') : (f == 0.5 ? t('Half') : t('Quarter'))),
              onPressed: () => _qty.text = fmt(n(widget.item['quantity']) * f).replaceAll(',', ''),
            ),
        ]),
        SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in reasons)
            ChoiceChip(label: Text(pretty(r)), selected: _reason == r, onSelected: (_) => setState(() => _reason = r)),
        ]),
        SizedBox(height: 12),
        TextField(controller: _notes, decoration: InputDecoration(labelText: t('Notes (optional)'))),
        SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: W2W.onPrimary)) : Text(t('Save')),
        ),
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.icon, required this.value, required this.label, this.color, this.onTap});
  final IconData icon;
  final String value;
  final String label;
  final Color? color;
  Color get _c => color ?? W2W.primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Material(
            color: _c.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                child: Column(children: [
                  Icon(icon, size: 18, color: _c),
                  const SizedBox(height: 4),
                  Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _c)),
                  Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: W2W.onSurfaceVariant)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Start a discount from the inventory card. The suggested % follows the same rule as the database (suggest_discounts).
class _DiscountSheet extends StatefulWidget {
  const _DiscountSheet({required this.item});
  final Json item;

  @override
  State<_DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<_DiscountSheet> {
  late final _price = TextEditingController(text: widget.item['unit_price'] == null ? '' : fmt(n(widget.item['unit_price'])).replaceAll(',', ''));
  late int _pct = suggestedPercent(widget.item);
  bool _busy = false;

  static int suggestedPercent(Json i) {
    final days = n(i['days_to_expiry']);
    if (days <= 1) return 50;
    if (days <= 2) return 30;
    if ((i['ai'] as Json?)?['ai_waste_risk'] == 'High') return 25;
    return 15;
  }

  @override
  Widget build(BuildContext context) {
    final price = num.tryParse(_price.text.replaceAll(',', '.'));
    final newPrice = price == null ? null : price * (100 - _pct) / 100;
    final reason = discountReason(widget.item);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Start a discount'), style: Theme.of(context).textTheme.headlineSmall),
        Text('${widget.item['food_item']} · ${qtyText(widget.item['quantity'], widget.item['unit'])}', style: TextStyle(color: W2W.onSurfaceVariant)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(12)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.auto_awesome, size: 18, color: W2W.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(tf('Suggested {p}%: {reason}', {'p': suggestedPercent(widget.item), 'reason': reason}), style: const TextStyle(fontSize: 13))),
          ]),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 8, children: [
          for (final p in [15, 25, 30, 50]) ChoiceChip(label: Text('-$p%'), selected: _pct == p, onSelected: (_) => setState(() => _pct = p)),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: t('Normal price per unit'), suffixText: t('EGP')),
          onChanged: (_) => setState(() {}),
        ),
        if (newPrice != null) ...[
          const SizedBox(height: 10),
          Text(tf('New price: {p} EGP until {date}', {'p': fmt(newPrice), 'date': fmtDate(widget.item['expiry_date'], year: false)}),
              style: TextStyle(fontWeight: FontWeight.w700, color: W2W.primary)),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () async {
                  if (price == null || price <= 0) return toast(context, t('Enter a price greater than 0'), error: true);
                  setState(() => _busy = true);
                  try {
                    await Repo.createDiscount(inventoryId: widget.item['inventory_id'] as int, percentage: _pct, price: price, endDate: '${widget.item['expiry_date']}');
                    if (context.mounted) Navigator.pop(context, tf('{p}% discount started on {item}', {'p': _pct, 'item': widget.item['food_item']}));
                  } catch (e) {
                    if (context.mounted) toast(context, errorText(e), error: true);
                  } finally {
                    if (mounted) setState(() => _busy = false);
                  }
                },
          icon: const Icon(Icons.local_offer_outlined),
          label: Text(t('Start discount')),
        ),
      ]),
    );
  }
}

/// Plain-language reason for a discount (same rule as the database function suggest_discounts).
String discountReason(Map i) {
  final days = n(i['days_to_expiry'] ?? (DateTime.tryParse('${i['expiry_date']}')?.difference(DateUtils.dateOnly(DateTime.now())).inDays ?? 9));
  final ai = (i['ai'] as Map?)?['ai_waste_risk'];
  if (days <= 1) return t('expires within a day – a big discount sells it today');
  if (days <= 2) return t('expires in 2 days');
  if (ai == 'High') return t('the AI expects a lot of it to be left over before it expires');
  return t('expires within 4 days');
}
