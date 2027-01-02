import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/design_system/components/zora_dialog.dart';
import '../../../../core/design_system/components/zora_list_row.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/domain/entities/day_range.dart';
import '../../../../core/tv/tv_traversal_policy.dart';
import '../../../library/domain/asset_grouping.dart';
import '../../domain/home_feed.dart';
import '../../domain/home_settings.dart';
import '../view_models/for_you_state.dart';
import '../view_models/for_you_view_model.dart';

/// Whether [showHideStoryDialog] has anything to offer for [story].
bool canHideStory(HomeStory story, ForYouState state) =>
    story.days != null || _personIdOf(story, state) != null;

/// The library's id for the person a birthday story is about.
String? _personIdOf(HomeStory story, ForYouState state) => state.people
    .where(
      (person) =>
          person.id == story.personId || person.name == story.personName,
    )
    .firstOrNull
    ?.id;

/// Offers to keep a story's day, month or year, or its person, off Home.
Future<void> showHideStoryDialog(
  BuildContext context, {
  required ForYouViewModel viewModel,
  required HomeStory story,
  VoidCallback? onCustomize,
}) {
  final days = story.days;
  final person = _personIdOf(story, viewModel.state);
  return showZoraDialog<void>(
    context: context,
    builder: (context) {
      ZoraButton hide(String label, Future<void> Function() action) =>
          ZoraButton(
            label: label,
            onPressed: () {
              Navigator.of(context).pop();
              action();
            },
          );
      return ZoraDialog(
        icon: Icons.visibility_off_outlined,
        title: 'Hide from Home',
        width: 640,
        message:
            'These photos stay in your library and in the other sections. '
            'You can show them again under Settings → Customize Home.',
        actions: [
          ZoraButton(
            label: 'Keep showing',
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
          if (person != null)
            hide(
              'Hide ${story.personName}',
              () => viewModel.setPersonHidden(person, true),
            ),
          if (days != null) ...[
            if (story.kind != HomeStoryKind.month)
              hide('Hide ${formatDays(days)}', () => viewModel.hideDays(days)),
            if (days.from.month == days.to.month &&
                days.from.year == days.to.year)
              hide(
                'Hide all of ${formatMonth(days.from)}',
                () => viewModel.hideDays(
                  DayRange.month(days.from.year, days.from.month),
                ),
              ),
            if (days.from.year == days.to.year)
              hide(
                'Hide all of ${days.from.year}',
                () => viewModel.hideDays(DayRange.year(days.from.year)),
              ),
          ],
          if (onCustomize != null)
            ZoraButton(
              label: 'Customize Home',
              variant: ZoraButtonVariant.quiet,
              onPressed: () {
                Navigator.of(context).pop();
                onCustomize();
              },
            ),
        ],
      );
    },
  );
}

/// `January 2, 2021`, `January 2021`, `2021` or `Jan 2 – Jan 7, 2021`.
String formatDays(DayRange days) {
  final from = days.from;
  if (days.dayCount == 1) return formatLongDate(from);
  if (days == DayRange.month(from.year, from.month)) return formatMonth(from);
  if (days == DayRange.year(from.year)) return '${from.year}';
  return '${formatShortDay(from, days.to)} – '
      '${formatShortDay(days.to, days.to)}, ${days.to.year}';
}

/// Shelves on or off, and the people and dates kept off Home.
Future<void> showCustomizeHomeDialog(
  BuildContext context,
  ForYouViewModel viewModel,
) {
  return showZoraDialog<void>(
    context: context,
    builder: (_) =>
        BlocProvider.value(value: viewModel, child: const _CustomizeHome()),
  );
}

class _CustomizeHome extends StatelessWidget {
  const _CustomizeHome();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<ForYouViewModel>();
    return ZoraDialog(
      title: 'Customize Home',
      message: 'Only changes this TV. Nothing in your library changes.',
      width: 640,
      content: BlocBuilder<ForYouViewModel, ForYouState>(
        builder: (context, state) {
          final settings = state.settings;
          return TvRegion(
            debugLabel: 'customize-home',
            primary: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Space.s8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _Label('Shelves'),
                  for (final shelf in HomeShelfId.values)
                    ZoraSwitchRow(
                      key: ValueKey('customize-${shelf.name}'),
                      autofocus: shelf == HomeShelfId.values.first,
                      title: shelf.label,
                      value: !settings.hiddenShelves.contains(shelf),
                      onChanged: (show) =>
                          viewModel.setShelfHidden(shelf, !show),
                    ),
                  if (settings.hiddenDays.isNotEmpty) ...[
                    const _Label('Hidden dates'),
                    for (final days in settings.hiddenDays)
                      ZoraListRow(
                        key: ValueKey('customize-${days.from}-${days.to}'),
                        leading: Icons.event_busy_outlined,
                        title: formatDays(days),
                        value: 'Show again',
                        onPressed: () => viewModel.showDays(days),
                      ),
                  ],
                  if (state.people.isNotEmpty) ...[
                    const _Label('People'),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s16,
                        vertical: Space.s8,
                      ),
                      child: Text(
                        'Turning someone off hides every photo Immich '
                        'recognises them in. Photos without a recognised '
                        'face can still appear.',
                        style: ZoraType.secondary,
                      ),
                    ),
                    for (final person in state.people)
                      ZoraSwitchRow(
                        key: ValueKey('customize-person-${person.id}'),
                        title: person.name,
                        value: !settings.hiddenPeople.contains(person.id),
                        onChanged: (show) =>
                            viewModel.setPersonHidden(person.id, !show),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        ZoraButton(label: 'Done', onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      Space.s16,
      Space.s16,
      Space.s16,
      Space.s8,
    ),
    child: Text(
      label.toUpperCase(),
      style: ZoraType.overline.copyWith(color: ZoraColors.textMuted),
    ),
  );
}
