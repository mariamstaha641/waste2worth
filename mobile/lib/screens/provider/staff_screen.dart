import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Staff management + add / edit staff.
class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  List<Json> _branches = [];
  int? _branch;
  final _key = GlobalKey<AsyncViewState<List<Json>>>();

  @override
  void initState() {
    super.initState();
    Repo.branches(all: Repo.isAdminCached).then((b) => setState(() {
          _branches = b;
          _branch = b.isEmpty ? null : b.first['branch_id'] as int;
        }));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Staff management'))),
      floatingActionButton: _branch == null
          ? null
          : FloatingActionButton.extended(onPressed: () => _edit(null), icon: const Icon(Icons.person_add), label: Text(t('Add staff'))),
      body: _branch == null
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: BranchPicker(branches: _branches, selected: _branch, onChanged: (v) {
                  setState(() => _branch = v);
                  WidgetsBinding.instance.addPostFrameCallback((_) => _key.currentState?.reload());
                }),
              ),
              Expanded(
                child: AsyncView<List<Json>>(
                  key: _key,
                  load: () => Repo.staff(_branch!),
                  builder: (context, rows, reload) => ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      for (final s in rows)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                                backgroundColor: W2W.surfaceLow,
                                child: Text('${s['full_name']}'.substring(0, 1), style: TextStyle(color: W2W.primary))),
                            title: Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('${s['job_title']} · ${tf('since {date}', {'date': fmtDate(s['hire_date'])})}'
                                '${s['email'] == null ? '' : '\n${s['email']}${s['user_id'] != null ? ' ✓' : ''}'}'),
                            trailing: StatusChip.forStatus(s['employment_status']),
                            onTap: () => _edit(s),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ]),
    );
  }

  Future<void> _edit(Json? s) async {
    final name = TextEditingController(text: s?['full_name']);
    final title = TextEditingController(text: s?['job_title']);
    final salary = TextEditingController(text: s?['salary']?.toString());
    final email = TextEditingController(text: s?['email']);
    String status = s?['employment_status'] ?? 'active';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(s == null ? t('Add staff') : t('Edit staff')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: InputDecoration(labelText: t('Full name'))),
              const SizedBox(height: 10),
              TextField(controller: title, decoration: InputDecoration(labelText: t('Job title'))),
              const SizedBox(height: 10),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: t('Email (optional)'), helperText: t('Links their staff account to this branch'), helperMaxLines: 2),
              ),
              const SizedBox(height: 10),
              TextField(controller: salary, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('Salary (EGP)'))),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: status,
                decoration: InputDecoration(labelText: t('Status')),
                items: [for (final v in ['active', 'on_leave', 'terminated']) DropdownMenuItem(value: v, child: Text(pretty(v)))],
                onChanged: (v) => set(() => status = v!),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(90, 44)), onPressed: () => Navigator.pop(c, true), child: Text(t('Save'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (name.text.trim().isEmpty || title.text.trim().isEmpty) {
      if (mounted) toast(context, t('Name and job title are required'), error: true);
      return;
    }
    final data = {
      'full_name': name.text.trim(),
      'job_title': title.text.trim(),
      'salary': num.tryParse(salary.text),
      'employment_status': status,
      'email': email.text.trim().isEmpty ? null : email.text.trim().toLowerCase(),
    };
    try {
      if (s == null) {
        await Repo.addStaff({...data, 'branch_id': _branch});
      } else {
        await Repo.updateStaff(s['staff_id'] as int, data);
      }
      _key.currentState?.reload();
      if (mounted) toast(context, t('Saved'));
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }
}
