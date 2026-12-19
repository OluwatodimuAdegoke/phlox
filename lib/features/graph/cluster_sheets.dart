import 'package:flutter/material.dart';

import '../../core/icons/tabler_icons.dart';
import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/retry_image.dart';
import '../../data/graph_models.dart';
import '../../data/models.dart';
import 'cluster_icons.dart';

enum ClusterEdit { rename, icon, remove }

/// What to change about a cluster.
Future<ClusterEdit?> askClusterEdit(BuildContext context, GraphCluster cluster) => showPhloxSheet<ClusterEdit>(
      context,
      title: cluster.label,
      builder: (context) {
        final c = PhloxColors.of(context);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetOption(text: 'rename', onTap: () => Navigator.of(context).pop(ClusterEdit.rename)),
            SheetOption(text: 'change icon', onTap: () => Navigator.of(context).pop(ClusterEdit.icon)),
            SheetOption(text: 'remove cluster', note: 'its photos stay, on their own', color: c.danger, onTap: () => Navigator.of(context).pop(ClusterEdit.remove)),
          ],
        );
      },
    );

/// Picks a cluster's icon: one of Tabler's (`ti:NAME`), or one of its
/// photos (`photo:ID`). Returns '' to go back to the automatic icon, or
/// null when cancelled.
Future<String?> pickClusterIcon(BuildContext context, GraphCluster cluster, List<Photo> photos) {
  return showPhloxSheet<String>(
    context,
    title: 'icon for ${cluster.label}',
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.62,
      child: _IconPicker(cluster: cluster, photos: photos),
    ),
  );
}

class _IconPicker extends StatefulWidget {
  const _IconPicker({required this.cluster, required this.photos});

  final GraphCluster cluster;

  /// The cluster's photos, newest first.
  final List<Photo> photos;

  @override
  State<_IconPicker> createState() => _IconPickerState();
}

class _IconPickerState extends State<_IconPicker> {
  final _search = TextEditingController();
  bool _photosTab = false;
  late final String _auto = autoIconName(widget.cluster);

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    disposeAfterSheet(_search);
    super.dispose();
  }

  /// Names that match the search ("ice cream" finds "ice-cream"); the
  /// automatic icon first when there's no search.
  List<String> get _names {
    final q = _search.text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
    if (q.isEmpty) return [_auto, for (final n in tablerIcons.keys) if (n != _auto) n];
    return [for (final n in tablerIcons.keys) if (n.contains(q)) n];
  }

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final own = widget.cluster.icon;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Tab(text: 'icons', on: !_photosTab, onTap: () => setState(() => _photosTab = false)),
            const SizedBox(width: 18),
            _Tab(text: 'a photo', on: _photosTab, onTap: () => setState(() => _photosTab = true)),
          ],
        ),
        const SizedBox(height: 10),
        if (!_photosTab) ...[
          LineField(controller: _search, hint: 'search icons · beach, dog, cake'),
          const SizedBox(height: 12),
          Expanded(child: _glyphs(c, own)),
        ] else
          Expanded(child: _photoGrid(c, own)),
        if (own != null) ...[
          const SizedBox(height: 10),
          OutlineButton(label: 'use automatic icon', onTap: () => Navigator.of(context).pop('')),
        ],
      ],
    );
  }

  Widget _glyphs(PhloxColors c, String? own) {
    final names = _names;
    if (names.isEmpty) return Center(child: Text('no icon called that', style: PhloxText.mono(12, color: c.muted)));
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 56, mainAxisSpacing: 6, crossAxisSpacing: 6),
      itemCount: names.length,
      itemBuilder: (context, i) {
        final name = names[i];
        final picked = own == 'ti:$name' || (own == null && name == _auto);
        return Semantics(
          button: true,
          selected: picked,
          label: name.replaceAll('-', ' '),
          excludeSemantics: true,
          child: Pressable(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(name == _auto && own == null ? null : 'ti:$name'),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: picked ? c.accent : c.line),
              ),
              child: TablerGlyph(tablerIcons[name]!, size: 24, color: picked ? c.accent : c.ink),
            ),
          ),
        );
      },
    );
  }

  Widget _photoGrid(PhloxColors c, String? own) {
    if (widget.photos.isEmpty) return Center(child: Text('no photos here yet', style: PhloxText.mono(12, color: c.muted)));
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 96, mainAxisSpacing: 6, crossAxisSpacing: 6),
      itemCount: widget.photos.length,
      itemBuilder: (context, i) {
        final p = widget.photos[i];
        final picked = own == 'photo:${p.id}';
        return Semantics(
          button: true,
          selected: picked,
          child: Pressable(
            dim: 0.3,
            onTap: () => Navigator.of(context).pop('photo:${p.id}'),
            child: Container(
              padding: EdgeInsets.all(picked ? 3 : 0),
              decoration: BoxDecoration(shape: BoxShape.circle, border: picked ? Border.all(color: c.accent, width: 2) : null),
              child: ClipOval(child: RetryImage(image: ResizeImage(p.image, width: 200, policy: ResizeImagePolicy.fit))),
            ),
          ),
        );
      },
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.text, required this.on, required this.onTap});

  final String text;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(text, style: PhloxText.sans(16, weight: on ? FontWeight.w500 : FontWeight.w400, color: on ? c.ink : c.muted)),
        ),
      ),
    );
  }
}
