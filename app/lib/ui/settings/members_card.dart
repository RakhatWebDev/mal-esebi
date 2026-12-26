import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/confirm_dialog.dart';
import '../common/farm_data.dart';
import '../common/theme.dart';
import '../onboarding/server_request.dart';
import 'section_card.dart';

/// Who has access to the farm. The owner can take it away.
class MembersCard extends ConsumerWidget {
  const MembersCard({super.key, required this.me});

  final String me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(membersProvider).value ?? const [];
    final isOwner = ref.watch(myRoleProvider) == MemberRole.owner;
    return SectionCard(
      title: AppLocalizations.of(context).settingsMembers,
      children: [
        for (final member in members)
          _Member(
            member,
            key: ValueKey(member.userId),
            canRemove: isOwner && member.userId != me,
          ),
      ],
    );
  }
}

class _Member extends ConsumerStatefulWidget {
  const _Member(this.member, {super.key, required this.canRemove});

  final FarmMember member;
  final bool canRemove;

  @override
  ConsumerState<_Member> createState() => _MemberState();
}

class _MemberState extends ConsumerState<_Member> with ServerRequest {
  Future<void> _remove(String name) async {
    final l10n = AppLocalizations.of(context);
    final sure = await confirm(
      context,
      question: l10n.memberRemoveConfirm(name),
      action: l10n.memberRemove,
    );
    if (!sure || !mounted) return;
    await ask((farm) => farm.removeMember(widget.member.userId), (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final FarmMember(:displayName, :createdAt) = widget.member;
    final role = l10n.memberRole(widget.member.role.code);
    // The day tells apart workers who gave no name.
    final day = CalendarDate.onFarm(createdAt);
    final since = l10n.memberSince(
      DateFormat(
        'd MMMM y',
        l10n.localeName,
      ).format(DateTime(day.year, day.month, day.day)),
    );
    final details = displayName == null ? since : '$role, $since';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayName ?? role,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(details, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        if (widget.canRemove)
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
            ),
            onPressed: busy
                ? null
                : () => _remove(displayName ?? '$role, $since'),
            child: Text(l10n.memberRemove, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}
