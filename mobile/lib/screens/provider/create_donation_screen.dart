import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'donation_matching_screen.dart';

/// Create a surplus-food donation from in-stock batches, then go straight to charity matching.
class CreateDonationScreen extends StatefulWidget {
  const CreateDonationScreen({super.key, required this.branch, this.preselected});
  final Json branch;
  final Json? preselected;

  @override
  State<CreateDonationScreen> createState() => _CreateDonationScreenState();
}

class _CreateDonationScreenState extends State<CreateDonationScreen> {
  List<Json> _inventory = [];
  final Map<int, TextEditingController> _selected = {};
  final _notes = TextEditingController(text: t('Surplus food in good condition'));
  int _hours = 6;
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Repo.inventory(widget.branch['branch_id'] as int).then((v) {
      setState(() {
        _inventory = v.where((i) => i['expiry_alert'] != 'expired').toList();
        _loading = false;
        final p = widget.preselected;
        if (p != null) _selected[p['inventory_id'] as int] = TextEditingController(text: '${p['quantity']}');
      });
    });
  }

  Future<void> _save() async {
    if (_selected.isEmpty) return toast(context, t('Choose at least one item'), error: true);
    final items = <Json>[];
    for (final e in _selected.entries) {
      final inv = _inventory.firstWhere((i) => i['inventory_id'] == e.key);
      final q = num.tryParse(e.value.text) ?? 0;
      if (q <= 0 || q > n(inv['quantity'])) {
        return toast(context, tf('Check the quantity of {item} (max {max})', {'item': inv['food_item'], 'max': fmt(n(inv['quantity']))}), error: true);
      }
      items.add({'inventory_id': e.key, 'quantity': q, 'unit': inv['unit']});
    }
    setState(() => _busy = true);
    try {
      final id = await Repo.createDonation(
        branchId: widget.branch['branch_id'] as int,
        deadline: DateTime.now().add(Duration(hours: _hours)),
        notes: _notes.text,
        items: items,
      );
      final donation = (await Repo.donations(widget.branch['branch_id'] as int)).firstWhere((d) => d['donation_id'] == id);
      if (!mounted) return;
      await Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DonationMatchingScreen(donation: donation)));
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Create donation'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.auto_awesome),
            label: Text(tf('Find charities ({n} items)', {'n': _selected.length})),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(t('Pickup window'), style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final h in [2, 4, 6, 12, 24])
                    ChoiceChip(label: Text('$h h'), selected: _hours == h, onSelected: (_) => setState(() => _hours = h)),
                ]),
                const SizedBox(height: 14),
                TextField(controller: _notes, decoration: InputDecoration(labelText: t('Notes for the charity'))),
                SectionTitle(t('Choose surplus items')),
                for (final i in _inventory)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Row(children: [
                        Checkbox(
                          value: _selected.containsKey(i['inventory_id']),
                          onChanged: (v) => setState(() => v == true
                              ? _selected[i['inventory_id'] as int] = TextEditingController(text: '${i['quantity']}')
                              : _selected.remove(i['inventory_id'])),
                        ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${i['food_item']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('${qtyText(i['quantity'], i['unit'])} · ${tf('expires {date}', {'date': fmtDate(i['expiry_date'])})}',
                                style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
                          ]),
                        ),
                        if (_selected.containsKey(i['inventory_id']))
                          SizedBox(
                            width: 90,
                            child: TextField(
                              controller: _selected[i['inventory_id']],
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(isDense: true, suffixText: unitLabel(i['unit'])),
                            ),
                          ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
