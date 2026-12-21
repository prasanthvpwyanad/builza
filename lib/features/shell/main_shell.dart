import 'package:flutter/material.dart';
import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/builza_mark.dart';
import '../../data/demo/sample_projects.dart';
import '../dashboard/dashboard_screen.dart';
import '../projects/visit_alerts.dart';
import '../dues/dues_screen.dart';
import '../inventory/inventory_screen.dart';
import '../labours/labours_screen.dart';
import '../projects/projects_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/company_settings_screen.dart';
import '../transactions/add_entry_sheet.dart';
import '../transactions/transactions_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showVisitsDue());
  }

  void _showVisitsDue() {
    if (!mounted) return;
    final alerts = projectsNeedingVisit(activeProjects.value, DateTime.now());
    if (alerts.isEmpty) return;
    showVisitSoonDialog(context, alerts);
  }

  final _pages = const [
    DashboardScreen(),
    ProjectsScreen(),
    InventoryScreen(),
    LaboursScreen(),
    TransactionsScreen(),
    DuesScreen(),
    ReportsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            BuilzaMark(),
            SizedBox(width: 10),
            Text('BUILZA', style: TextStyle(fontWeight: FontWeight.w400, letterSpacing: 1.1)),
          ],
        ),
        actions: [
          if (SessionScope.maybeOf(context) != null)
            IconButton(
              tooltip: 'Company',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const CompanySettingsScreen()),
                );
              },
              icon: const Icon(Icons.manage_accounts_outlined),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(child: _pages[_index]),
      floatingActionButton: _index == 4
          ? FloatingActionButton.extended(
              onPressed: () => _showAddEntry(context),
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add entry'),
            )
          : null,
      bottomNavigationBar: _ShellNavBar(
        index: _index,
        onSelect: (value) => setState(() => _index = value),
      ),
    );
  }

  void _showAddEntry(BuildContext context) {
    showCashbookEntrySheet(context);
  }
}

class _ShellNavBar extends StatelessWidget {
  const _ShellNavBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const _items = [
    (Icons.grid_view_rounded, 'Home'),
    (Icons.apartment_rounded, 'Projects'),
    (Icons.inventory_2_outlined, 'Stock'),
    (Icons.engineering_outlined, 'Labour'),
    (Icons.swap_horiz_rounded, 'Cashbook'),
    (Icons.account_balance_wallet_outlined, 'Dues'),
    (Icons.bar_chart_rounded, 'Reports'),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: i == index ? const Color(0xFFD6E6F8) : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _items[i].$1,
                            size: 22,
                            color: i == index ? AppColors.navy : AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _items[i].$2,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontFamily: AppType.family,
                                fontSize: 11,
                                height: 1,
                                fontWeight: i == index ? FontWeight.w600 : FontWeight.w400,
                                color: i == index ? AppColors.navy : AppColors.muted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
