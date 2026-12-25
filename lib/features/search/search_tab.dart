import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../photos/photo_set_page.dart';
import '../../core/widgets/pressable.dart';

/// Smart search: describe a photo, get the closest matches.
class SearchTab extends ConsumerStatefulWidget {
  const SearchTab({super.key});

  @override
  ConsumerState<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends ConsumerState<SearchTab> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  var _filters = const SearchFilters();

  /// What was last searched; null before the first search or after clearing.
  String? _query;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(String q) {
    final t = q.trim();
    if (t.isEmpty) {
      // A place on its own still shows its photos.
      if (_filters.place != null) return setState(() => _query = '');
      return _clear();
    }
    _text.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    ref.read(recentSearchesProvider.notifier).add(t);
    setState(() => _query = t);
  }

  void _clear() {
    _text.clear();
    setState(() => _query = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final query = _query;
    final results = query == null ? null : ref.watch(searchResultsProvider((text: query, filters: _filters)));
    final recent = ref.watch(recentSearchesProvider);

    return SafeArea(
      bottom: false,
      child: Pressable(
        // Tapping outside the box puts the keyboard away.
        onTap: () => _focus.unfocus(),
        behavior: HitTestBehavior.translucent,
        // Slivers, so a long list of results builds only what's on screen.
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverList.list(children: [
              const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: SizedBox(height: 48, child: Align(alignment: Alignment.centerLeft, child: PageTitle('search')))),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Text('describe a photo', style: PhloxText.mono(11, color: c.muted)),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ink, width: 1.5))),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _search,
                        cursorColor: c.accent,
                        style: PhloxText.sans(22, color: c.ink, letterSpacing: -0.22),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isCollapsed: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 13),
                          hintText: 'sunset over water',
                          hintStyle: PhloxText.sans(22, color: c.dotLater, letterSpacing: -0.22),
                        ),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: _text,
                      builder: (context, _) => _text.text.isEmpty && query == null
                          ? const SizedBox(width: 44, height: 44)
                          : Semantics(
                              button: true,
                              label: 'clear search',
                              excludeSemantics: true,
                              child: Pressable(
                                behavior: HitTestBehavior.opaque,
                                onTap: _clear,
                                child: SizedBox(width: 44, height: 44, child: Center(child: PhloxIcon(PhloxIconKind.close, size: 18, color: c.muted))),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                child: Wrap(
                  children: [
                    _FilterButton(
                      name: 'when',
                      value: _whenLabel(_filters.when),
                      onTap: () => _pick<SearchWhen>('when', SearchWhen.values, _filters.when, _whenLabel, (v) => setState(() => _filters = _filters.copyWith(when: v))),
                    ),
                    _FilterButton(
                      name: 'where',
                      value: _filters.place?.split(',').first ?? 'any',
                      onTap: _pickPlace,
                    ),
                    _FilterButton(
                      name: 'type',
                      value: _filters.type.name,
                      onTap: () => _pick<SearchType>('type', SearchType.values, _filters.type, (t) => t.name, (v) => setState(() => _filters = _filters.copyWith(type: v))),
                    ),
                  ],
                ),
              ),
              if (results != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Text(
                    switch (results) {
                      AsyncData(:final value) when value.isEmpty => 'no matches',
                      AsyncData(:final value) => '${value.length} ${value.length == 1 ? 'match' : 'matches'} · closest first',
                      AsyncError() => 'search failed',
                      _ => 'searching…',
                    },
                    style: PhloxText.mono(11, color: c.muted),
                  ),
                ),
              ],
            ]),
            if (results?.value case final photos? when photos.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                // No hero here: the same photo may sit in the Photos grid too.
                sliver: PhotoMosaic(photos: photos, hero: false).sliver(),
              ),
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 24),
              sliver: SliverList.list(children: [
                if (recent.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 22, 4, 4),
                    child: Row(
                      children: [
                        Expanded(child: Text('recent', style: PhloxText.sans(15, weight: FontWeight.w500, color: c.ink))),
                        Semantics(
                          button: true,
                          label: 'clear recent searches',
                          excludeSemantics: true,
                          child: Pressable(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => ref.read(recentSearchesProvider.notifier).clear(),
                            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Text('clear', style: PhloxText.mono(12, color: c.muted))),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Stack(
                      children: [
                        Positioned(left: 4, top: 0, bottom: 0, child: SizedBox(width: 1, child: ColoredBox(color: c.thread))),
                        Column(
                          children: [
                            for (final q in recent) _RecentRow(query: q, filters: _filters, onTap: () => _search(q)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }

  static String _whenLabel(SearchWhen w) => switch (w) {
        SearchWhen.any => 'any',
        SearchWhen.thisMonth => 'this month',
        SearchWhen.last3Months => 'last 3 months',
        SearchWhen.thisYear => 'this year',
      };

  /// Places the photos were taken, most photos first.
  void _pickPlace() {
    final photos = ref.read(photosProvider).value ?? const <Photo>[];
    final counts = <String, int>{};
    for (final p in photos) {
      final place = p.place;
      if (place != null) counts[place] = (counts[place] ?? 0) + 1;
    }
    final places = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    if (places.isEmpty) {
      showNote(context, 'no photos with a place yet');
      return;
    }
    _pick<String?>('where', [null, ...places], _filters.place, (p) => p == null ? 'anywhere' : '$p · ${counts[p]}', (v) {
      setState(() => _filters = _filters.copyWith(place: () => v));
      if (_text.text.trim().isEmpty) _search('');
    });
  }

  void _pick<T>(String title, List<T> options, T current, String Function(T) label, ValueChanged<T> onPick) {
    _focus.unfocus();
    final c = PhloxColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: PhloxText.mono(11, color: c.muted)),
              const SizedBox(height: 6),
              for (final o in options)
                SheetOption(
                  text: label(o),
                  selected: o == current,
                  onTap: () {
                    onPick(o);
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.name, required this.value, required this.onTap});

  final String name;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      button: true,
      label: '$name: $value',
      excludeSemantics: true,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$name ', style: TextStyle(color: c.muted)),
                    TextSpan(text: value),
                  ]),
                  style: PhloxText.mono(12, color: c.ink),
                ),
                const SizedBox(width: 3),
                PhloxIcon(PhloxIconKind.caretDown, size: 12, color: c.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentRow extends ConsumerWidget {
  const _RecentRow({required this.query, required this.filters, required this.onTap});

  final String query;
  final SearchFilters filters;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    final n = ref.watch(searchResultsProvider((text: query, filters: filters))).value?.length;
    return Semantics(
      button: true,
      label: 'search $query again',
      excludeSemantics: true,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              SizedBox(width: 24, child: Align(alignment: Alignment.centerLeft, child: Knot(size: 9, color: c.ink))),
              Expanded(child: Text(query, style: PhloxText.sans(15, color: c.ink), maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (n != null) Text('$n', style: PhloxText.mono(11, color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
