import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/layout/split_view.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/list_skeleton.dart';
import '../../../core/widgets/motion.dart';
import '../../chat/providers/chat_provider.dart';
import '../providers/organizations_provider.dart';

final _orgReportsProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>((ref, orgId) {
  return ref.watch(chatServiceProvider).watchReports(orgId);
});

/// Fahnen-Symbol in der Kopfzeile der Organisation (nur Admin/Moderator):
/// Zahl der offenen Meldungen, öffnet [OrgReportsScreen].
class OrgReportsButton extends ConsumerWidget {
  const OrgReportsButton({super.key, required this.orgId});
  final String orgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count =
        ref.watch(organizationProvider(orgId)).value?.pendingReportsCount ?? 0;
    return IconButton(
      tooltip: AppLocalizations.of(context).tabReports,
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: const Icon(Icons.flag_outlined),
      ),
      onPressed: () => context.push('/org/$orgId/reports'),
    );
  }
}

/// `/org/:orgId/reports` — gemeldete Nachrichten. Eigene Seite statt Tab:
/// aus dem gemeldeten Chat führt „Zurück“ wieder hierher. Lesen darf die
/// Meldungen nur die Aufsicht (Doc-ACL), nicht erst diese Seite prüft das.
class OrgReportsScreen extends StatelessWidget {
  const OrgReportsScreen({super.key, required this.orgId});
  final String orgId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppLocalizations.of(context).tabReports)),
        body: _ReportsList(orgId: orgId),
      );
}

class _ReportsList extends ConsumerStatefulWidget {
  final String orgId;
  const _ReportsList({required this.orgId});

  @override
  ConsumerState<_ReportsList> createState() => _ReportsListState();
}

class _ReportsListState extends ConsumerState<_ReportsList> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final reportsAsync = ref.watch(_orgReportsProvider(widget.orgId));

    return FadeSwitcher(child: reportsAsync.when(
      loading: () => const ListSkeleton(),
      error: (e, _) => Center(child: Text(l.errorMessage(e.toString()))),
      data: (allReports) {
        final pending =
            allReports.where((r) => r['status'] == 'pending').toList();
        final archived =
            allReports.where((r) => r['status'] == 'reviewed').toList();
        final visible = _showArchived ? allReports : pending;

        return Column(
          children: [
            // Toggle-Leiste
            if (archived.isNotEmpty)
              InkWell(
                onTap: () => setState(() => _showArchived = !_showArchived),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        _showArchived
                            ? Icons.visibility_off_outlined
                            : Icons.archive_outlined,
                        size: 16,
                        color: context.colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _showArchived
                            ? l.hideArchived
                            : l.showArchived(archived.length),
                        style:
                            TextStyle(fontSize: 12, color: context.colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: visible.isEmpty
                  ? EmptyState(
                      icon: Icons.flag_outlined,
                      message:
                          _showArchived ? l.noReports : l.noPendingReports,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final report = visible[i];
                        final isPending = report['status'] == 'pending';
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isPending
                                ? context.colors.error.withAlpha(30)
                                : context.colors.onSurfaceVariant.withAlpha(30),
                            child: Icon(
                              isPending
                                  ? Icons.flag_outlined
                                  : Icons.archive_outlined,
                              color:
                                  isPending ? context.colors.error : context.colors.onSurfaceVariant,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            report['messageSenderName'] as String? ?? '?',
                            style: TextStyle(
                              fontWeight: isPending
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isPending ? null : context.colors.onSurfaceVariant,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                report['messageText'] as String? ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isPending ? null : context.colors.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                isPending ? l.reportPending : l.reportReviewed,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isPending ? context.colors.error : context.colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (action) async {
                              if (action == 'reviewed') {
                                await ref
                                    .read(chatServiceProvider)
                                    .markReportReviewed(
                                        report['id'] as String, widget.orgId);
                              } else if (action == 'delete_msg') {
                                await _deleteMessage(context, report);
                              }
                            },
                            itemBuilder: (_) => [
                              if (isPending)
                                PopupMenuItem(
                                  value: 'reviewed',
                                  child: ListTile(
                                    leading: Icon(
                                        Icons.check_circle_outline,
                                        color: context.appColors.success),
                                    title: Text(l.markReviewed),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'delete_msg',
                                child: ListTile(
                                  leading: Icon(Icons.delete_outline,
                                      color: context.colors.error),
                                  title: Text(l.deleteMessage,
                                      style: TextStyle(color: context.colors.error)),
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ],
                          ),
                          onTap: () {
                            final convId = report['convId'] as String?;
                            if (convId != null) openChat(context, convId);
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    ));
  }

  Future<void> _deleteMessage(
      BuildContext context, Map<String, dynamic> report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final ld = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(ld.deleteMessage),
          content: Text(ld.deleteMessageContent),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ld.cancel)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ld.delete),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    final convId = report['convId'] as String?;
    final msgId = report['msgId'] as String?;
    final reportId = report['id'] as String;

    if (convId != null && msgId != null) {
      await ref.read(chatServiceProvider).moderateSoftDeleteMessage(convId, msgId);
    }
    await ref.read(chatServiceProvider).markReportReviewed(reportId, widget.orgId);
  }
}
