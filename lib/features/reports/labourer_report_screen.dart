import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../data/models/cashbook_entry.dart';
import '../transactions/add_entry_sheet.dart';
import '../transactions/cashbook_entry_tile.dart';
import 'report_math.dart';
import 'report_widgets.dart';

class LabourerReportScreen extends StatelessWidget {
  const LabourerReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    return ReportScaffold(
      title: 'Labourer-wise report',
      child: StreamBuilder<List<CashbookEntry>>(
        stream: session?.watchCashbook() ?? Stream.value(const <CashbookEntry>[]),
        builder: (context, snapshot) {
          final entries = snapshot.data ?? const <CashbookEntry>[];
          final labourers = totalsByLabourer(entries);
          final labourEntries = labourers.expand((row) => row.entries);
          final overall = totalsOf(labourEntries);
          final paidTotal = labourers.fold<int>(0, (sum, row) => sum + row.split.paid);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              TotalsHeader(split: overall, caption: 'PAID TO LABOURERS', paidOnly: true),
              const SizedBox(height: 18),
              const Text('By labourer', style: AppType.section),
              const SizedBox(height: 8),
              if (labourers.isEmpty)
                const Text('No labour entries yet.', style: TextStyle(color: AppColors.muted))
              else
                ...labourers.map((row) {
                  final fraction = paidTotal == 0 ? 0.0 : row.split.paid / paidTotal;
                  return Card(
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(row.name, style: AppType.projectTitle.copyWith(fontSize: 16)),
                          ),
                          Text(formatInr(row.split.paid), style: const TextStyle(fontWeight: FontWeight.w800)),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _subtitle(row),
                              style: const TextStyle(color: AppColors.muted, fontSize: 12),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                minHeight: 2,
                                value: fraction,
                                color: AppColors.line,
                                backgroundColor: AppColors.lineTrack,
                              ),
                            ),
                          ],
                        ),
                      ),
                      children: row.entries
                          .map(
                            (entry) => CashbookEntryTile(
                              entry: entry,
                              onTap: () => openCashbookEntryForEdit(context, entry),
                            ),
                          )
                          .toList(),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  String _subtitle(LabourerTotal row) {
    final count = row.entries.length;
    final payments = count == 1 ? '1 payment' : '$count payments';
    final projects = row.entries
        .map((entry) => entry.projectName.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    if (projects.isEmpty) return payments;
    return '$payments • ${projects.join(', ')}';
  }
}
