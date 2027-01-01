import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../reports/domain/content_report.dart';
import '../data/block_repository.dart';

/// Confirma e bloqueia a pessoa por trás de [target]. `true` se bloqueou.
/// [name] é o nome dela ou, num time, o do time.
Future<bool> confirmAndBlock(
  BuildContext context,
  WidgetRef ref, {
  required ReportTarget target,
  required String targetId,
  required String name,
}) async {
  final isTeam = target == ReportTarget.team;
  final repository = ref.read(blockRepositoryProvider);
  final confirmed = await confirmAction(
    context,
    title: isTeam ? 'Bloquear quem administra o $name?' : 'Bloquear $name?',
    message:
        'Vocês não poderão mais se convidar, seguir nem marcar amistosos. '
        '${isTeam ? 'Os times' : 'O perfil e os times'} dessa pessoa somem '
        'das suas buscas, e os recados dela, do mural. Ela não é avisada, e '
        'os jogos que já existem continuam. Para desfazer, abra Perfil › '
        'Pessoas bloqueadas.',
    confirmLabel: 'Bloquear',
    confirmIcon: Icons.block,
    cancelLabel: 'Cancelar',
  );
  if (!confirmed || !context.mounted) return false;
  try {
    await repository.block(target, targetId);
    if (context.mounted) {
      ref.invalidate(blockedPeopleProvider);
      showErrorSnackBar(context, 'Pessoa bloqueada.');
    }
    return true;
  } catch (error) {
    if (context.mounted) {
      showErrorSnackBar(context, friendlyErrorMessage(error));
    }
    return false;
  }
}
