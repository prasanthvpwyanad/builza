import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/material_stock.dart';
import 'inventory_sheets.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    final canEdit = session?.user != null && session!.user!.isCustomer == false;
    final canEditItems = session?.user?.canEditStock == true;
    return StreamBuilder<List<MaterialStock>>(
      stream: session?.watchMaterialStock() ??
          Stream.value(const <MaterialStock>[]),
      builder: (context, stockSnap) {
        return StreamBuilder<List<DailyWork>>(
          stream:
              session?.watchDailyWorks() ?? Stream.value(const <DailyWork>[]),
          builder: (context, workSnap) {
            return StreamBuilder<List<MaterialMove>>(
              stream: session?.watchMaterialMoves() ??
                  Stream.value(const <MaterialMove>[]),
              builder: (context, moveSnap) {
                final stock = stockSnap.data ?? const <MaterialStock>[];
                final works = workSnap.data ?? const <DailyWork>[];
                final moves = moveSnap.data ?? const <MaterialMove>[];
                final purchases =
                    moves.where((move) => move.isPurchase).toList();
                final transfers =
                    moves.where((move) => move.isTransfer).toList();
                final error =
                    stockSnap.error ?? workSnap.error ?? moveSnap.error;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    const Text('Material stock', style: AppType.page),
                    const SizedBox(height: 4),
                    Text(
                      canEditItems
                          ? 'Purchases add stock. Daily work deducts the materials used. Transfers move stock between projects. Tap an item to edit it.'
                          : 'Purchases add stock. Daily work deducts the materials used. Transfers move stock between projects.',
                      style:
                          const TextStyle(color: AppColors.muted, height: 1.35),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: canEdit
                              ? () => showMaterialPurchaseSheet(context)
                              : null,
                          icon: const Icon(Icons.add),
                          label: const Text('Add purchase'),
                        ),
                        OutlinedButton.icon(
                          onPressed: canEdit
                              ? () => showDailyWorkSheet(context)
                              : null,
                          icon: const Icon(Icons.assignment_outlined),
                          label: const Text('Daily work'),
                        ),
                        OutlinedButton.icon(
                          onPressed: canEdit
                              ? () => showMaterialTransferSheet(context)
                              : null,
                          icon: const Icon(Icons.swap_horiz_rounded),
                          label: const Text('Transfer'),
                        ),
                      ],
                    ),
                    if (session == null) ...[
                      const SizedBox(height: 12),
                      const Text('Sign in to keep material stock.',
                          style: TextStyle(color: AppColors.muted)),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text('Could not load material stock. $error',
                          style: const TextStyle(color: AppColors.red)),
                    ],
                    const SizedBox(height: 18),
                    ValueListenableBuilder<List<SampleProject>>(
                      valueListenable: activeProjects,
                      builder: (context, projects, _) {
                        if (projects.isEmpty) {
                          return const Text('No projects yet.',
                              style: TextStyle(color: AppColors.muted));
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final project in projects) ...[
                              ProjectStockCard(
                                  project: project,
                                  stock: stock,
                                  showActions: canEdit),
                              const SizedBox(height: 10),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    _SectionTitle(title: 'Purchases', count: purchases.length),
                    const SizedBox(height: 8),
                    if (purchases.isEmpty)
                      const _EmptyNote('No material purchases saved yet.')
                    else
                      for (final move in purchases.take(12))
                        _PurchaseTile(
                          move: move,
                          onTap: canEditItems
                              ? () => showMaterialPurchaseSheet(context,
                                  purchase: move)
                              : null,
                        ),
                    const SizedBox(height: 16),
                    _SectionTitle(title: 'Daily work', count: works.length),
                    const SizedBox(height: 8),
                    if (works.isEmpty)
                      const _EmptyNote('No daily work saved yet.')
                    else
                      for (final work in works.take(12))
                        _DailyWorkTile(
                          work: work,
                          onTap: canEditItems
                              ? () => showDailyWorkSheet(context, work: work)
                              : null,
                        ),
                    const SizedBox(height: 16),
                    _SectionTitle(title: 'Transfers', count: transfers.length),
                    const SizedBox(height: 8),
                    if (transfers.isEmpty)
                      const _EmptyNote('No material transfers yet.')
                    else
                      for (final move in transfers.take(12))
                        _TransferTile(
                          move: move,
                          onTap: canEditItems
                              ? () => showMaterialTransferSheet(context,
                                  transfer: move)
                              : null,
                        ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class ProjectStockCard extends StatelessWidget {
  const ProjectStockCard({
    super.key,
    required this.project,
    required this.stock,
    this.showActions = false,
  });

  final SampleProject project;
  final List<MaterialStock> stock;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    final lines = stock
        .where((item) => item.projectId == project.id && item.quantity > 0)
        .toList()
      ..sort((a, b) =>
          a.materialName.toLowerCase().compareTo(b.materialName.toLowerCase()));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(0xFFE8F1FB),
                  child: Icon(Icons.apartment_rounded,
                      size: 18, color: AppColors.blue),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(project.name, style: AppType.card)),
                Text(
                  lines.isEmpty ? 'Empty' : '${lines.length}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.navy),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              lines.isEmpty
                  ? 'No material stock'
                  : '${lines.length} ${lines.length == 1 ? 'material' : 'materials'} in stock',
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final item in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                          child: Text(item.materialName, style: AppType.list)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F7FC),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${formatQuantity(item.quantity)} ${item.unit}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                              fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (showActions) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(
                      onPressed: () => showMaterialPurchaseSheet(context,
                          projectId: project.id),
                      child: const Text('Purchase')),
                  TextButton(
                      onPressed: () =>
                          showDailyWorkSheet(context, projectId: project.id),
                      child: const Text('Daily work')),
                  TextButton(
                      onPressed: () => showMaterialTransferSheet(context,
                          projectId: project.id),
                      child: const Text('Transfer')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: AppType.section),
        const Spacer(),
        if (count > 0)
          Text(
            '$count',
            style: const TextStyle(
                color: AppColors.muted, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text, style: const TextStyle(color: AppColors.muted)),
    );
  }
}

class _PurchaseTile extends StatelessWidget {
  const _PurchaseTile({required this.move, this.onTap});

  final MaterialMove move;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final vendor = [
      if (move.vendorName.isNotEmpty) move.vendorName,
      if (move.vendorPlace.isNotEmpty) move.vendorPlace,
    ].join(' · ');
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFE6F7F0),
                child: Icon(Icons.south_west, color: AppColors.green),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${move.materialName}  ${formatQuantity(move.quantity)} ${move.unit}',
                      style: AppType.list,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        move.projectName,
                        if (move.date != null)
                          DateFormat('d MMM yyyy').format(move.date!),
                      ].join('  ·  '),
                      style:
                          const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    if (vendor.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(vendor,
                          style: const TextStyle(
                              color: AppColors.ink, fontSize: 13)),
                    ],
                  ],
                ),
              ),
              if (move.amount > 0) ...[
                const SizedBox(width: 8),
                Text(
                  formatInr(move.amount),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: AppColors.navy),
                ),
              ],
              if (onTap != null) ...[
                const SizedBox(width: 6),
                const Icon(Icons.edit_outlined,
                    size: 18, color: AppColors.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyWorkTile extends StatelessWidget {
  const _DailyWorkTile({required this.work, this.onTap});

  final DailyWork work;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFFFF4E5),
                child:
                    Icon(Icons.assignment_outlined, color: Color(0xFFC47B12)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(work.workNote, style: AppType.list),
                    const SizedBox(height: 4),
                    Text(
                      [
                        work.projectName,
                        if (work.date != null)
                          DateFormat('d MMM yyyy').format(work.date!),
                      ].join('  ·  '),
                      style:
                          const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    if (work.materials.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final item in work.materials)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F7FC),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                '${item.materialName} ${formatQuantity(item.quantity)} ${item.unit}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navy),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (work.labours.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final labour in work.labours)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF4E5),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                '${labour.name} · ${labour.isPermanent ? 'Permanent' : 'Temporary'}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFC47B12)),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 6),
                const Icon(Icons.edit_outlined,
                    size: 18, color: AppColors.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TransferTile extends StatelessWidget {
  const _TransferTile({required this.move, this.onTap});

  final MaterialMove move;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFE8F1FB),
                child: Icon(Icons.swap_horiz_rounded, color: AppColors.blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${move.materialName}  ${formatQuantity(move.quantity)} ${move.unit}',
                      style: AppType.list,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${move.fromProjectName}  →  ${move.toProjectName}',
                      style:
                          const TextStyle(color: AppColors.ink, fontSize: 13),
                    ),
                    if (move.date != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('d MMM yyyy').format(move.date!),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 6),
                const Icon(Icons.edit_outlined,
                    size: 18, color: AppColors.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String projectStockSummary(String projectId, List<MaterialStock> stock) {
  final lines = stock
      .where((item) => item.projectId == projectId && item.quantity > 0)
      .toList();
  if (lines.isEmpty) return 'No material stock';
  return lines
      .map((item) =>
          '${item.materialName} ${formatQuantity(item.quantity)} ${item.unit}')
      .join(', ');
}
