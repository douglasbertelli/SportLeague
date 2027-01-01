import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/theme/calendar_styles.dart';
import '../../../core/router/routes.dart';
import '../../games/presentation/game_card.dart';
import '../data/availability_repository.dart';

/// Escolha do dia e horário de um amistoso entre os horários livres do time
/// [teamId] (o adversário da plataforma, ou o próprio time contra um time
/// fictício). Fecha devolvendo a data e hora escolhidas.
class SlotPickerPage extends ConsumerStatefulWidget {
  const SlotPickerPage({
    super.key,
    required this.teamId,
    required this.calendarOwner,
    this.ownCalendar = false,
    this.today,
  });

  final String teamId;

  /// "do Real Madrid" / "do seu time", para os textos.
  final String calendarOwner;

  /// O calendário é do time ativo (mandante): sem horários, oferece ir à
  /// Agenda.
  final bool ownCalendar;

  /// Dia de hoje (testes).
  final DateTime? today;

  @override
  ConsumerState<SlotPickerPage> createState() => _SlotPickerPageState();
}

class _SlotPickerPageState extends ConsumerState<SlotPickerPage> {
  late final DateTime _today = DateUtils.dateOnly(
    widget.today ?? DateTime.now(),
  );
  DateTime? _selectedDay;
  DateTime? _focusedDay;

  @override
  Widget build(BuildContext context) {
    final slots = ref.watch(freeSlotsProvider(widget.teamId));
    return Scaffold(
      appBar: AppBar(title: const Text('Escolher dia e horário')),
      body: slots.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton.icon(
            onPressed: () => ref.invalidate(freeSlotsProvider(widget.teamId)),
            icon: const Icon(Icons.refresh),
            label: const Text('Erro ao carregar os horários. Tentar novamente'),
          ),
        ),
        data: (slots) => slots.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Não há horários disponíveis ${widget.calendarOwner} '
                        'nos próximos ${freeSlotsWindow.inDays} dias.',
                        textAlign: TextAlign.center,
                      ),
                      // No calendário do próprio time, dá para cadastrar os
                      // horários e voltar para escolher.
                      if (widget.ownCalendar) ...[
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () async {
                            final added = await context.push<DateTime>(
                              Routes.availability,
                              extra: true,
                            );
                            // Escolheu usar o horário adicionado: volta direto
                            // para o amistoso com ele.
                            if (added != null && context.mounted) {
                              Navigator.of(context).pop(added);
                              return;
                            }
                            ref.invalidate(freeSlotsProvider(widget.teamId));
                          },
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: const Text('Cadastrar horários'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            : _content(context, slots),
      ),
    );
  }

  Widget _content(BuildContext context, List<DateTime> slots) {
    final theme = Theme.of(context);
    List<DateTime> slotsOn(DateTime day) => [
      for (final slot in slots)
        if (DateUtils.isSameDay(slot, day)) slot,
    ];
    final firstDay = DateUtils.dateOnly(slots.first);
    final selectedDay = _selectedDay ?? firstDay;
    final ofDay = slotsOn(selectedDay);

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(
            'Só aparecem os dias com horário livre ${widget.calendarOwner}.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        TableCalendar<DateTime>(
          // Linhas mais baixas que o padrão (52): o calendário ocupa menos tela.
          rowHeight: 40,
          daysOfWeekHeight: 20,
          locale: 'pt_BR',
          firstDay: _today,
          lastDay: _today.add(freeSlotsWindow),
          focusedDay: _focusedDay ?? firstDay,
          startingDayOfWeek: StartingDayOfWeek.monday,
          // Arrastar na vertical rola a tela, não o calendário.
          availableGestures: AvailableGestures.horizontalSwipe,
          availableCalendarFormats: const {CalendarFormat.month: 'Mês'},
          headerStyle: const HeaderStyle(
            formatButtonVisible: false,
            titleCentered: true,
          ),
          daysOfWeekStyle: appDaysOfWeekStyle(theme.colorScheme),
          calendarStyle: CalendarStyle(
            weekendTextStyle: appWeekendTextStyle(theme.colorScheme),
            outsideTextStyle: appOutsideTextStyle(theme.colorScheme),
            cellMargin: const EdgeInsets.all(3),
            markerDecoration: BoxDecoration(
              color: theme.colorScheme.primary,
              shape: BoxShape.circle,
            ),
            selectedDecoration: BoxDecoration(
              color: theme.colorScheme.primary,
              shape: BoxShape.circle,
            ),
            selectedTextStyle: TextStyle(color: theme.colorScheme.onPrimary),
            disabledTextStyle: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
            ),
          ),
          // Só os dias com horário livre podem ser escolhidos.
          enabledDayPredicate: (day) => slotsOn(day).isNotEmpty,
          eventLoader: slotsOn,
          selectedDayPredicate: (day) => isSameDay(day, selectedDay),
          onDaySelected: (selected, focused) => setState(() {
            _selectedDay = DateUtils.dateOnly(selected);
            _focusedDay = focused;
          }),
          onPageChanged: (focused) => _focusedDay = focused,
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'Horários em ${formatGameDay(selectedDay)}',
            style: theme.textTheme.titleSmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final slot in ofDay)
                ActionChip(
                  avatar: const Icon(Icons.schedule, size: 18),
                  label: Text(formatGameTime(slot)),
                  onPressed: () => Navigator.of(context).pop(slot),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
