import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../data/ingredients.dart' show arabicIngredients;

/// Add a new batch in as few steps as possible: pick the item, type the quantity, check the expiry, save.
/// Batch number, received date and price are filled in for you and sit under "More details" (NFR 3 validation kept).
class AddInventoryScreen extends StatefulWidget {
  const AddInventoryScreen({super.key, required this.branch});
  final Json branch;

  @override
  State<AddInventoryScreen> createState() => _AddInventoryScreenState();
}

class _AddInventoryScreenState extends State<AddInventoryScreen> {
  final _form = GlobalKey<FormState>();
  List<Json> _items = [];
  Json? _item;
  final _qty = TextEditingController();
  final _price = TextEditingController();
  final _batch = TextEditingController(text: _newBatch());
  final _search = TextEditingController();
  final _focus = FocusNode();
  DateTime _received = DateTime.now();
  DateTime _expiry = DateTime.now().add(const Duration(days: 5));
  bool _busy = false;
  bool _tried = false;
  int _added = 0;

  static String _newBatch() => 'B-${DateTime.now().millisecondsSinceEpoch % 1000000}';

  @override
  void initState() {
    super.initState();
    Repo.foodItems().then((v) {
      if (mounted) setState(() => _items = v);
    });
  }

  String _category(Json i) => '${(i['food_category'] as Map?)?['name'] ?? ''}';

  /// Arabic words that mean this item (طماطم → Tomatoes), so the search works in both languages.
  String _arabicNames(Json i) {
    final name = '${i['name']}'.toLowerCase();
    return [for (final e in arabicIngredients.entries) if (e.value.length > 2 && name.contains(e.value)) e.key].join(' ');
  }

  /// A sensible default shelf life per kind of food, so most of the time the date is already right.
  int _defaultDays(Json i) {
    if (i['storage_requirements'] == 'frozen') return 30;
    return switch (_category(i)) {
      'Prepared Food' => 1,
      'Bakery' => 2,
      'Meat' => 3,
      'Dairy' || 'Vegetables' => 5,
      'Fruits' => 7,
      _ => 5,
    };
  }

  void _choose(Json i) {
    setState(() {
      _item = i;
      _search.text = '${i['name']}';
      _expiry = DateUtils.dateOnly(_received).add(Duration(days: _defaultDays(i)));
    });
  }

  Future<void> _pick(bool expiry) async {
    final d = await showDatePicker(
      context: context,
      initialDate: expiry ? _expiry : _received,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => expiry ? _expiry = d : _received = d);
  }

  Future<void> _save({bool another = false}) async {
    setState(() => _tried = true);
    final formOk = _form.currentState!.validate();
    if (_item == null) return toast(context, t('Choose the food item first – start typing its name.'), error: true);
    if (!formOk) return;
    final dateError = _dateError;
    if (dateError != null) return toast(context, dateError, error: true);
    setState(() => _busy = true);
    if (await Repo.batchExists(widget.branch['branch_id'] as int, _batch.text)) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, t('This batch number already exists in this branch. Use another number.'), error: true);
      }
      return;
    }
    final qty = num.parse(_qty.text);
    try {
      await Repo.addInventory({
        'branch_id': widget.branch['branch_id'],
        'food_item_id': _item!['food_item_id'],
        'batch_number': _batch.text.trim(),
        'quantity': qty,
        'unit': _item!['unit'],
        'unit_price': _price.text.isEmpty ? null : num.parse(_price.text),
        'received_date': _received.toIso8601String().substring(0, 10),
        'expiry_date': _expiry.toIso8601String().substring(0, 10),
      });
      if (!mounted) return;
      toast(context, tf('{q} of {item} added to stock', {'q': qtyText(qty, _item!['unit']), 'item': _item!['name']}));
      _added++;
      if (another) {
        // keep the dates, clear the rest, ready for the next batch
        setState(() {
          _item = null;
          _tried = false;
          _search.clear();
          _qty.clear();
          _price.clear();
          _batch.text = _newBatch();
        });
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true, onRetry: () => _save(another: another));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Problems with the dates, shown under the date field and checked before saving.
  String? get _dateError {
    final today = DateUtils.dateOnly(DateTime.now());
    if (DateUtils.dateOnly(_expiry).isBefore(today)) return t('This food has already expired. Record it as waste instead of adding it.');
    if (DateUtils.dateOnly(_expiry).isBefore(DateUtils.dateOnly(_received))) {
      return t('The expiry date is before the received date. Pick a later expiry date.');
    }
    if (DateUtils.dateOnly(_received).isAfter(today)) return t('The received date cannot be in the future.');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final unit = _item == null ? '' : unitLabel(_item!['unit']);
    final dateError = _dateError;
    final qtyValue = num.tryParse(_qty.text.replaceAll(',', '.'));
    final daysLeft = DateUtils.dateOnly(_expiry).difference(DateUtils.dateOnly(DateTime.now())).inDays;
    return Scaffold(
        appBar: AppBar(
          title: Text(t('Add stock')),
          leading: BackButton(onPressed: () => Navigator.pop(context, _added > 0)),
        ),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(widget.branch['name'], style: TextStyle(color: W2W.onSurfaceVariant)),
              const SizedBox(height: 16),
              // 1. item – type to search
              _step('1', t('What did you receive?')),
              RawAutocomplete<Json>(
                textEditingController: _search,
                focusNode: _focus,
                optionsBuilder: (v) {
                  final q = v.text.trim().toLowerCase();
                  if (q.isEmpty) return _items;
                  return _items.where((i) => '${i['name']} ${_category(i)} ${t(_category(i))} ${_arabicNames(i)}'.toLowerCase().contains(q));
                },
                displayStringForOption: (i) => '${i['name']}',
                onSelected: _choose,
                fieldViewBuilder: (context, controller, focus, onSubmit) {
                  return TextField(
                    controller: controller,
                    focusNode: focus,
                    decoration: InputDecoration(
                      hintText: t('Start typing, e.g. Tomatoes'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _item == null ? null : Icon(Icons.check_circle, color: W2W.primary),
                      errorText: _tried && _item == null ? t('Choose an item from the list') : null,
                      helperText: _item == null ? null : '${t(_category(_item!))} · ${unitLabel(_item!['unit'])}',
                    ),
                    onChanged: (_) {
                      if (_item != null) setState(() => _item = null);
                    },
                  );
                },
                optionsViewBuilder: (context, onSelected, options) => Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280, maxWidth: 520),
                      child: ListView(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        children: [
                          for (final i in options)
                            ListTile(
                              leading: CategoryIcon(_category(i)),
                              title: Text('${i['name']}'),
                              subtitle: Text('${t(_category(i))} · ${unitLabel(i['unit'])}'),
                              onTap: () => onSelected(i),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // 2. quantity
              _step('2', t('How much?')),
              TextFormField(
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                decoration: InputDecoration(hintText: '0', suffixText: unit),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final q = num.tryParse((v ?? '').replaceAll(',', '.'));
                  if (q == null || q <= 0) return t('Enter a quantity greater than 0');
                  if (q > 100000) return t('That is too much for one batch – check the number');
                  return null;
                },
              ),
              const SizedBox(height: 20),
              // 3. expiry – suggested from the food type, one tap to change
              _step('3', t('When does it expire?')),
              InkWell(
                onTap: () => _pick(true),
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.event)),
                  child: Row(children: [
                    Expanded(child: Text(fmtDate(_expiry.toIso8601String()), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                    Text(daysLeft <= 0 ? t('Expires today') : tf('{n} days left', {'n': daysLeft}),
                        style: TextStyle(color: W2W.onSurfaceVariant)),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final d in [1, 3, 7, 14, 30])
                  ChoiceChip(
                    label: Text(d == 1 ? t('Tomorrow') : tf('{n} days', {'n': d})),
                    selected: daysLeft == d,
                    onSelected: (_) => setState(() => _expiry = DateUtils.dateOnly(DateTime.now()).add(Duration(days: d))),
                  ),
              ]),
              if (dateError != null || daysLeft <= 1)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    Icon(dateError != null ? Icons.error_outline : Icons.info_outline, size: 16, color: dateError != null ? W2W.error : W2W.tertiary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(dateError ?? t('Expires very soon – consider donating it today.'),
                          style: TextStyle(fontSize: 12, color: dateError != null ? W2W.error : W2W.tertiary, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              const SizedBox(height: 8),
              // optional details
              Card(
                child: ExpansionTile(
                  title: Text(t('More details (optional)'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${t('Batch number')}: ${_batch.text} · ${t('Received')}: ${fmtDate(_received.toIso8601String(), year: false)}',
                      style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    TextFormField(
                      controller: _batch,
                      decoration: InputDecoration(labelText: t('Batch number'), prefixIcon: const Icon(Icons.qr_code)),
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Required') : null,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: t('Unit price'), suffixText: t('EGP'), helperText: t('Used for discount suggestions')),
                      validator: (v) => (v == null || v.isEmpty || (num.tryParse(v) ?? -1) >= 0) ? null : t('Enter a price of 0 or more'),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => _pick(false),
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(labelText: t('Received'), prefixIcon: const Icon(Icons.event_available)),
                        child: Text(fmtDate(_received.toIso8601String())),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // what will be saved – one last look before saving
              if (_item != null && qtyValue != null && qtyValue > 0 && dateError == null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    CategoryIcon(_category(_item!)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(tf('{q} of {item} · expires {date}', {'q': qtyText(qtyValue, _item!['unit']), 'item': _item!['name'], 'date': fmtDate(_expiry.toIso8601String(), year: false)}),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    Icon(Icons.check_circle, color: W2W.primary),
                  ]),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : () => _save(),
                child: _busy
                    ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: W2W.onPrimary))
                    : Text(t('Save batch')),
              ),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: _busy ? null : () => _save(another: true), child: Text(t('Save and add another'))),
            ],
          ),
        ),
    );
  }

  Widget _step(String n, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          CircleAvatar(radius: 12, backgroundColor: W2W.primary, foregroundColor: W2W.onPrimary, child: Text(n, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
      );
}
