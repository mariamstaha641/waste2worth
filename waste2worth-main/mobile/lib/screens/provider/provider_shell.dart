import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../common/notifications_screen.dart';
import '../common/profile_screen.dart';
import '../common/chef_screen.dart';
import 'dashboard_tab.dart';
import 'inventory_tab.dart';
import 'donations_tab.dart';
import 'reports_tab.dart';
import 'organization_setup_screen.dart';

/// Home for food providers, staff and admins: bottom navigation + branch selector.
class ProviderShell extends StatefulWidget {
  const ProviderShell({super.key, required this.profile});
  final Json profile;

  @override
  State<ProviderShell> createState() => _ProviderShellState();
}

class _ProviderShellState extends State<ProviderShell> {
  int _tab = 0;
  List<Json> _branches = [];
  int? _branch;
  String? _error;
  bool _loaded = false;
  bool get _isAdmin => Repo.roleOf(widget.profile) == 'admin';

  @override
  void initState() {
    super.initState();
    _loadBranches();
  }

  Future<void> _loadBranches() async {
    try {
      final b = await Repo.branches(all: _isAdmin);
      if (!mounted) return;
      setState(() {
        _branches = b;
        _branch = b.isNotEmpty ? b.first['branch_id'] as int : null;
        _error = null;
        _loaded = true;
      });
    } catch (e) {
      setState(() => _error = errorText(e));
    }
  }

  final _inventoryFilter = ValueNotifier<String?>(null);

  // the unread count is asked again only after a data change, not on every rebuild (tab switch, branch switch…)
  int _unreadVersion = -1;
  Future<int>? _unreadFuture;
  Future<int> _unread() {
    if (_unreadVersion != Repo.changes.value || _unreadFuture == null) {
      _unreadVersion = Repo.changes.value;
      _unreadFuture = Repo.unreadCount();
    }
    return _unreadFuture!;
  }

  void goTo(int tab) => setState(() => _tab = tab);

  /// Home → Inventory, showing only the batches that need action now.
  void showNeedsAction() {
    _inventoryFilter.value = 'action';
    goTo(1);
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(body: EmptyState(icon: Icons.cloud_off, title: t('Could not load branches'), message: _error,
          action: TextButton(onPressed: _loadBranches, child: Text(t('Try again')))));
    }
    if (!_loaded) return const Scaffold(body: SkeletonList());
    if (_branch == null) {
      // a brand-new account: a staff member waits to be added by the manager, an owner sets up the organization
      if (Repo.roleOf(widget.profile) == 'staff') {
        return Scaffold(
          body: SafeArea(
            child: EmptyState(
              icon: Icons.badge_outlined,
              title: t('Waiting for your manager'),
              message: tf('Ask your manager to add you in Staff management with the email {email}. Then press Refresh.', {'email': widget.profile['email']}),
              action: Column(children: [
                FilledButton.icon(onPressed: _loadBranches, icon: const Icon(Icons.refresh), label: Text(t('Refresh'))),
                TextButton(onPressed: Repo.signOut, child: Text(t('Sign out'))),
              ]),
            ),
          ),
        );
      }
      return OrganizationSetupScreen(profile: widget.profile, onDone: _loadBranches);
    }
    final branch = _branches.firstWhere((b) => b['branch_id'] == _branch);
    final tabs = [
      DashboardTab(key: ValueKey('d$_branch'), profile: widget.profile, branch: branch, onNavigate: goTo, onNeedsAction: showNeedsAction),
      InventoryTab(key: ValueKey('i$_branch'), branch: branch, profile: widget.profile, filterRequest: _inventoryFilter),
      DonationsTab(key: ValueKey('o$_branch'), branch: branch),
      ReportsTab(key: ValueKey('r$_branch'), branch: branch),
      ProfileScreen(profile: widget.profile, embedded: true),
    ];
    return Scaffold(
      appBar: _tab == 4
          ? AppBar(title: Text(t('Profile')))
          : AppBar(
              titleSpacing: 12,
              title: Row(children: [
                Image.asset('assets/logo_mark.png', height: 34),
                const SizedBox(width: 8),
                Expanded(
                  child: BranchPicker(branches: _branches, selected: _branch, onChanged: (v) => setState(() => _branch = v)),
                ),
              ]),
              actions: [
                IconButton(
                  tooltip: t('Ask the chef'),
                  icon: const Icon(Icons.soup_kitchen_outlined),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChefScreen(canUseInventory: true))),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: Repo.changes,
                  builder: (context, _, _) => FutureBuilder<int>(
                    future: _unread(),
                    builder: (context, snap) => IconButton(
                      tooltip: t('Notifications'),
                      icon: Badge(
                        isLabelVisible: (snap.data ?? 0) > 0,
                        label: Text('${snap.data ?? 0}'),
                        child: const Icon(Icons.notifications_outlined),
                      ),
                      onPressed: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                        Repo.changed();
                      },
                    ),
                  ),
                ),
              ],
            ),
      body: IndexedStack(index: _tab, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          goTo(i);
        },
        destinations: [
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded, color: W2W.primary), label: t('Home')),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2, color: W2W.primary), label: t('Inventory')),
          NavigationDestination(icon: Icon(Icons.volunteer_activism_outlined), selectedIcon: Icon(Icons.volunteer_activism, color: W2W.primary), label: t('Donations')),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights, color: W2W.primary), label: t('Reports')),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: W2W.primary), label: t('Profile')),
        ],
      ),
    );
  }
}
