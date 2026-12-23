import 'package:flutter/material.dart';

/// The app's 3D pictures. They are drawn by `tools/art/objects.py`, and stand
/// where there is nothing to read yet: the first start, an empty list, the lock.
/// Decoration only, so screen readers are not told about them.
enum Art {
  mail('mail'),
  archive('archive'),
  emptyBox('box'),
  bubble('bubble');

  const Art(this._file);

  final String _file;

  String get asset => 'assets/art/$_file.webp';
}

class ArtPicture extends StatelessWidget {
  final Art art;
  final double size;

  const ArtPicture(this.art, {super.key, required this.size});

  @override
  Widget build(BuildContext context) => Image.asset(
        art.asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
}

/// The padlock, from shut (0) to open (1).
class LockArt extends StatelessWidget {
  static const asset = 'assets/art/lock.webp';
  static const frames = 12;

  final Animation<double> opening;
  final double size;

  const LockArt({super.key, this.opening = const AlwaysStoppedAnimation(0), required this.size});

  /// Where the strip of frames has to lie to show the one for [t].
  static Alignment frameAt(double t) {
    final frame = (t.clamp(0.0, 1.0) * (frames - 1)).round();
    return Alignment(-1 + 2 * frame / (frames - 1), 0);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: opening,
        builder: (_, _) => Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.fitHeight,
          alignment: frameAt(opening.value),
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      );
}
