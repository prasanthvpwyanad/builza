import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/models/permanent_labour.dart';
import 'labour_sheet.dart';

class LaboursScreen extends StatelessWidget {
  const LaboursScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    final canEdit = session?.user != null && session!.user!.isCustomer == false;
    return StreamBuilder<List<PermanentLabour>>(
      stream: session?.watchPermanentLabours() ?? Stream.value(const <PermanentLabour>[]),
      builder: (context, snapshot) {
        final labours = snapshot.data ?? const <PermanentLabour>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            const Text('Permanent labours', style: AppType.page),
            const SizedBox(height: 4),
            const Text(
              'Keep each labourer’s name, mobile number and address.',
              style: TextStyle(color: AppColors.muted, height: 1.35),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: canEdit ? () => showLabourSheet(context) : null,
              icon: const Icon(Icons.add),
              label: const Text('Add labour'),
            ),
            if (session == null) ...[
              const SizedBox(height: 12),
              const Text('Sign in to keep permanent labours.', style: TextStyle(color: AppColors.muted)),
            ],
            if (snapshot.hasError) ...[
              const SizedBox(height: 12),
              Text('Could not load labours. ${snapshot.error}', style: const TextStyle(color: AppColors.red)),
            ],
            const SizedBox(height: 16),
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (labours.isEmpty)
              const Text('No permanent labours saved yet.', style: TextStyle(color: AppColors.muted))
            else
              for (final labour in labours) _LabourCard(labour: labour, canEdit: canEdit),
          ],
        );
      },
    );
  }
}

class _LabourCard extends StatelessWidget {
  const _LabourCard({required this.labour, required this.canEdit});

  final PermanentLabour labour;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: canEdit ? () => showLabourSheet(context, labour: labour) : null,
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE8F1FB),
          child: Icon(Icons.engineering_outlined, color: AppColors.blue),
        ),
        title: Text(labour.name, style: AppType.list),
        subtitle: Text('${labour.mobile}\n${labour.address}'),
        isThreeLine: true,
        trailing: IconButton(
          tooltip: 'Call',
          onPressed: () => _call(context, labour.mobile),
          icon: const Icon(Icons.call_outlined, color: AppColors.blue),
        ),
      ),
    );
  }

  Future<void> _call(BuildContext context, String mobile) async {
    final uri = Uri(scheme: 'tel', path: digitsOnly(mobile));
    final opened = await launchUrl(uri);
    if (!opened && context.mounted) {
      await showResultAlert(context, 'Could not open the phone dialer.');
    }
  }
}
