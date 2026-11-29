import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/firebase_providers.dart';
import '../../app/providers.dart';
import '../../app/public_review_providers.dart';
import '../../domain/models/movie.dart';
import '../../domain/models/public_review.dart';
import '../localization/app_strings.dart';
import '../state/diary_controller.dart';

class PublicReviewSection extends ConsumerStatefulWidget {
  const PublicReviewSection({
    super.key,
    required this.movie,
    this.onDraftChanged,
    this.headingKey,
  });
  final Movie movie;
  final ValueChanged<bool>? onDraftChanged;
  final Key? headingKey;
  @override
  ConsumerState<PublicReviewSection> createState() =>
      PublicReviewSectionState();
}

class PublicReviewSectionState extends ConsumerState<PublicReviewSection> {
  final _text = TextEditingController();
  int? _score;
  bool _busy = false;
  String? _error;
  bool get isSaving => _busy;
  bool get hasChanges => _score != null || _text.text.isNotEmpty;
  void _changed() {
    setState(() => _error = null);
    widget.onDraftChanged?.call(hasChanges);
  }

  Future<bool> save() async {
    final user = ref.read(authStateProvider).value;
    final repository = ref.read(publicReviewRepositoryProvider);
    if (_busy || !hasChanges || user == null || repository == null) {
      return false;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final profile = ref.read(profileRepositoryProvider).profile;
      await repository.publish(
        widget.movie,
        PublicReview(
          uid: user.uid,
          name: profile.name.isEmpty ? user.displayName ?? '' : profile.name,
          avatar: profile.avatar,
          text: _text.text.trim(),
          score: _score,
        ),
      );
      if (!mounted) return true;
      // Cloud publication is authoritative; a failed local mirror must not invite a duplicate publish.
      try {
        await ref
            .read(diaryProvider.notifier)
            .update(
              widget.movie,
              updateScore: true,
              score: _score,
              review: _text.text.trim(),
            );
      } catch (_) {
        /* The next sync restores the local copy from Firestore. */
      }
      if (!mounted) return true;
      _text.clear();
      _score = null;
      widget.onDraftChanged?.call(false);
      ref.invalidate(publicReviewsProvider(widget.movie.id));
      return true;
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Не удалось опубликовать. Текст сохранён в форме.',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(PublicReview review) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Удалить отзыв и оценку?'.tr(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Отмена'.tr(context)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Удалить'.tr(context)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(publicReviewRepositoryProvider)!
          .remove(widget.movie.id, review.uid);
      if (!mounted) return;
      try {
        await ref
            .read(diaryProvider.notifier)
            .update(widget.movie, updateScore: true, score: null, review: '');
      } catch (_) {
        /* Restored by the next cloud sync. */
      }
      if (mounted) ref.invalidate(publicReviewsProvider(widget.movie.id));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Не удалось удалить отзыв. Попробуй ещё раз.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    final repository = ref.watch(publicReviewRepositoryProvider);
    final reviews = ref.watch(publicReviewsProvider(widget.movie.id));
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          key: widget.headingKey,
          'Отзывы и оценки'.tr(context),
          style: type.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'Впечатления тех, кто уже посмотрел'.tr(context),
          style: type.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!.tr(context),
              style: TextStyle(color: colors.error),
            ),
          ),
        if (repository == null)
          Text('Отзывы станут доступны после подключения сервиса.'.tr(context))
        else
          reviews.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => TextButton.icon(
              onPressed: () =>
                  ref.invalidate(publicReviewsProvider(widget.movie.id)),
              icon: const Icon(Icons.refresh),
              label: Text('Не удалось загрузить отзывы. Повторить'.tr(context)),
            ),
            data: (entries) {
              final own = entries
                  .where((entry) => entry.uid == user?.uid)
                  .firstOrNull;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (user == null)
                    OutlinedButton.icon(
                      key: const ValueKey('sign-in-to-review'),
                      onPressed: () => context.push(
                        '/sign-in?from=${Uri.encodeComponent('/movie/${widget.movie.id}?focusDiary=true')}',
                      ),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text('Войти, чтобы оставить отзыв'.tr(context)),
                    )
                  else if (own == null)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Твоё впечатление'.tr(context),
                            style: type.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Отзыв и оценка будут видны всем пользователям.'.tr(
                              context,
                            ),
                            style: type.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(child: Text('Моя оценка'.tr(context))),
                              Text(
                                _score == null ? '— / 10' : '$_score/10',
                                key: const ValueKey('personal-score'),
                                style: type.titleLarge?.copyWith(
                                  color: colors.primary,
                                ),
                              ),
                            ],
                          ),
                          LayoutBuilder(
                            builder: (context, constraints) => Wrap(
                              children: [
                                for (var value = 1; value <= 10; value++)
                                  SizedBox(
                                    width:
                                        constraints.maxWidth /
                                        (constraints.maxWidth < 480 ? 5 : 10),
                                    height: 48,
                                    child: IconButton(
                                      key: ValueKey('rating-star-$value'),
                                      tooltip: '$value/10',
                                      onPressed: _busy
                                          ? null
                                          : () {
                                              _score = value;
                                              _changed();
                                            },
                                      icon: Icon(
                                        value <= (_score ?? 0)
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        color: value <= (_score ?? 0)
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_score != null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: _busy
                                    ? null
                                    : () {
                                        _score = null;
                                        _changed();
                                      },
                                child: Text('Убрать оценку'.tr(context)),
                              ),
                            ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const ValueKey('review-text'),
                            controller: _text,
                            readOnly: _busy,
                            minLines: 3,
                            maxLines: 12,
                            maxLength: 10000,
                            onChanged: (_) => _changed(),
                            decoration: InputDecoration(
                              hintText: 'Что ты думаешь об этом фильме?'.tr(
                                context,
                              ),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            key: const ValueKey('save-diary'),
                            onPressed: _busy || !hasChanges ? null : save,
                            icon: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                            label: Text(
                              (_busy ? 'Публикуем…' : 'Опубликовать отзыв').tr(
                                context,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  if (entries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'Пока нет отзывов. Поделись первым впечатлением.'.tr(
                          context,
                        ),
                      ),
                    ),
                  for (final entry in entries)
                    Padding(
                      key: ValueKey('public-review-${entry.uid}'),
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundImage: entry.avatar == null
                                    ? null
                                    : MemoryImage(entry.avatar!),
                                child: entry.avatar == null
                                    ? const Icon(Icons.person_outline)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.name.isEmpty
                                          ? 'Пользователь'.tr(context)
                                          : entry.name,
                                      style: type.titleMedium,
                                    ),
                                    if (entry.uid == user?.uid)
                                      Text(
                                        'Твой отзыв'.tr(context),
                                        style: type.labelSmall?.copyWith(
                                          color: colors.secondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (entry.uid == user?.uid)
                                IconButton(
                                  key: const ValueKey('delete-own-review'),
                                  tooltip: 'Удалить отзыв'.tr(context),
                                  onPressed: _busy
                                      ? null
                                      : () => _delete(entry),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (entry.score != null)
                            Row(
                              children: [
                                for (var i = 1; i <= 5; i++)
                                  Icon(
                                    entry.score! >= i * 2
                                        ? Icons.star_rounded
                                        : entry.score! == i * 2 - 1
                                        ? Icons.star_half_rounded
                                        : Icons.star_outline_rounded,
                                    color: colors.primary,
                                    size: 20,
                                  ),
                                const SizedBox(width: 8),
                                Text(
                                  '${entry.score}/10',
                                  style: type.labelLarge,
                                ),
                              ],
                            ),
                          if (entry.text.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                entry.text,
                                style: type.bodyLarge?.copyWith(height: 1.6),
                              ),
                            ),
                          if (entry.createdAt != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(entry.createdAt!.toLocal()),
                                style: type.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),
                          Divider(color: colors.outlineVariant),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}
