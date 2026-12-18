import 'package:flutter/material.dart';

import '../../data/graph_models.dart';
import '../../data/models.dart';
import '../photos/photo_set_page.dart';

/// Opens a cluster: every photo in it as one mosaic, newest first.
Future<void> openCluster(BuildContext context, GraphCluster cluster, List<Photo> photos) {
  return openPhotoSet(context, title: cluster.label, subtitle: '${cluster.size} photos · ${cluster.dateRange(DateTime.now())}', photos: photos);
}
