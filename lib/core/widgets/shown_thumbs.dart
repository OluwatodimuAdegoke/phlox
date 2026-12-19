import 'package:flutter/painting.dart';

/// The thumbnail each photo was last shown with in a grid, by photo id.
///
/// Flutter caches a picture per size, so the viewer asking for its own size
/// starts from nothing. Showing the grid's copy first means a tapped photo
/// is on screen at once, sharpening when the bigger one arrives.
class ShownThumbs {
  ShownThumbs._();

  static const _keep = 400;
  static final _byId = <String, ImageProvider>{};

  static void note(String id, ImageProvider image) {
    _byId.remove(id);
    _byId[id] = image;
    if (_byId.length > _keep) _byId.remove(_byId.keys.first);
  }

  static ImageProvider? of(String id) => _byId[id];
}
