part of '../learn_module.dart';

class _CurriculumModuleCard extends StatelessWidget {
  const _CurriculumModuleCard({
    required this.index,
    required this.module,
    required this.expanded,
    required this.onToggle,
    required this.onLessonTap,
  });

  final int index;
  final JsonMap module;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<JsonMap> onLessonTap;

  @override
  Widget build(BuildContext context) {
    final lessons = LearnRepository.list(module['lessons'])
        .map(LearnRepository.map)
        .toList(growable: false);
    final completed = lessons.where((lesson) {
      final progress = LearnRepository.map(lesson['progress']);
      return LearnRepository.text(progress['status']).toUpperCase() ==
          'COMPLETED';
    }).length;
    final percent = lessons.isEmpty
        ? 0
        : ((completed / lessons.length) * 100).round();
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: TradeXRadii.card,
        border: Border.all(color: context.palette.gold.withValues(alpha: .62)),
        boxShadow: TradeXElevation.surface(
          brightness: Theme.of(context).brightness,
          palette: context.palette,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            key: ValueKey(
              'curriculum-module-${LearnRepository.text(module['uuid'])}',
            ),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: context.palette.goldSoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.layers_outlined,
                      color: context.palette.goldText,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${(index + 1).toString().padLeft(2, '0')}. ${LearnRepository.text(module['title'], 'Module')}',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: context.palette.primaryText,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          lessons.isEmpty
                              ? 'No lessons published yet'
                              : '${lessons.length} ${lessons.length == 1 ? 'Lesson' : 'Lessons'} · $percent% Complete',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: context.palette.secondaryText),
                        ),
                        if (lessons.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          LinearProgressIndicator(
                            value: percent / 100,
                            minHeight: 5,
                            color: context.palette.gold,
                            backgroundColor: context.palette.border,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: context.palette.primaryText,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: expanded && lessons.isNotEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: context.palette.surfaceRaised,
                      border: Border(
                        top: BorderSide(color: context.palette.border),
                      ),
                    ),
                    child: Column(
                      children: [
                        for (
                          var lessonIndex = 0;
                          lessonIndex < lessons.length;
                          lessonIndex++
                        ) ...[
                          _CurriculumLessonRow(
                            index: lessonIndex,
                            lesson: lessons[lessonIndex],
                            onTap: () => onLessonTap(lessons[lessonIndex]),
                          ),
                          if (lessonIndex != lessons.length - 1)
                            Divider(
                              height: 1,
                              indent: 54,
                              color: context.palette.border,
                            ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _CurriculumLessonRow extends StatelessWidget {
  const _CurriculumLessonRow({
    required this.index,
    required this.lesson,
    required this.onTap,
  });

  final int index;
  final JsonMap lesson;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final progress = LearnRepository.map(lesson['progress']);
    final status = LearnRepository.text(
      progress['status'],
      'NOT_STARTED',
    ).toUpperCase();
    final completed = status == 'COMPLETED';
    final inProgress = status == 'IN_PROGRESS';
    final locked = LearnRepository.flag(lesson['is_locked']);
    return InkWell(
      key: ValueKey(
        'curriculum-lesson-${LearnRepository.text(lesson['uuid'])}',
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(
          children: [
            Icon(
              locked
                  ? Icons.lock_outline_rounded
                  : completed
                  ? Icons.check_circle_rounded
                  : Icons.play_circle_outline_rounded,
              color: completed
                  ? context.palette.success
                  : context.palette.goldText,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${index + 1}. ${LearnRepository.text(lesson['title'], 'Lesson')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.palette.primaryText,
                  fontWeight: inProgress || completed
                      ? FontWeight.w800
                      : FontWeight.w600,
                ),
              ),
            ),
            if (completed)
              Text(
                'Completed',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: context.palette.success,
                  fontWeight: FontWeight.w800,
                ),
              )
            else if (inProgress)
              Text(
                'Continue',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: context.palette.goldText,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.lesson, required this.onTap});
  final JsonMap lesson;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final locked = LearnRepository.flag(lesson['is_locked']);
    final progress = LearnRepository.map(lesson['progress']);
    final thumbnail = _thumbnailValue(lesson);
    return _PremiumCard(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: thumbnail.isNotEmpty
            ? CourseThumbnail(
                thumbnailPath: thumbnail,
                width: 72,
                height: 58,
                showPlay: !locked,
              )
            : Icon(
                locked
                    ? Icons.lock
                    : LearnRepository.text(progress['status']) == 'COMPLETED'
                    ? Icons.check_circle
                    : Icons.play_circle_outline,
                color: locked
                    ? _gold
                    : LearnRepository.text(progress['status']) == 'COMPLETED'
                    ? TradeXColors.success
                    : Theme.of(context).colorScheme.onSurface,
              ),
        title: Text(LearnRepository.text(lesson['title'], 'Lesson')),
        subtitle: Text(
          LearnRepository.flag(lesson['is_preview'])
              ? 'FREE preview'
              : 'Protected lesson',
        ),
        onTap: onTap,
      ),
    );
  }
}

String _thumbnailValue(JsonMap item) {
  final url = LearnRepository.text(item['thumbnail_url']);
  return url.isNotEmpty ? url : LearnRepository.text(item['thumbnail_path']);
}

class _ProgressSummary extends StatelessWidget {
  const _ProgressSummary({
    required this.completed,
    required this.total,
    required this.percent,
  });
  final int completed, total, percent;
  @override
  Widget build(BuildContext context) => _PremiumCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Overall Learning Progress',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: percent.clamp(0, 100) / 100,
          minHeight: 8,
          color: _gold,
          backgroundColor: TradeXColors.border,
        ),
        const SizedBox(height: 8),
        Text(
          '$percent% • $completed of $total lessons completed',
          style: const TextStyle(color: TradeXColors.secondaryText),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      border: Border.all(color: _gold),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: _gold,
        fontSize: 10,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: TradeXColors.secondaryText),
      ),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, color: _gold, size: 42),
          const SizedBox(height: 10),
          const Text('Learning is unavailable right now.'),
          const SizedBox(height: 6),
          Text(
            message,
            maxLines: 3,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: TradeXColors.secondaryText,
              fontSize: 12,
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
