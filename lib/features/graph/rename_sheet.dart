import 'package:flutter/material.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/graph_models.dart';

/// Asks for a cluster's new name. Returns '' to go back to the automatic
/// name, or null when cancelled.
Future<String?> askClusterName(BuildContext context, GraphCluster cluster) async {
  final text = TextEditingController(text: cluster.label);
  text.selection = TextSelection(baseOffset: 0, extentOffset: cluster.label.length);
  final auto = cluster.autoLabel;
  final name = await showThreadSheet<String>(
    context,
    title: 'rename cluster',
    builder: (context) {
      final c = ThreadColors.of(context);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LineField(controller: text, autofocus: true, hint: 'lake trip', onSubmitted: (v) => Navigator.of(context).pop(v.trim())),
          const SizedBox(height: 6),
          Text('the name stays as photos are added', style: ThreadText.mono(11, color: c.muted)),
          const SizedBox(height: 18),
          PrimaryButton(label: 'save', onTap: () => Navigator.of(context).pop(text.text.trim())),
          if (auto != null) ...[
            const SizedBox(height: 10),
            OutlineButton(label: 'use automatic name · $auto', onTap: () => Navigator.of(context).pop('')),
          ],
        ],
      );
    },
  );
  disposeAfterSheet(text);
  if (name == null) return null;
  // Saving an unchanged name does nothing.
  if (name.isNotEmpty && name == cluster.label) return null;
  if (name.isEmpty && auto == null) return null;
  return name;
}
