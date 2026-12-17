import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

/// One difference between the two pictures, in 0–1 picture coordinates.
/// Produced by `tool/spot_difference/analyze_pack.py` from the answer keys.
class PuzzleDifference {
  const PuzzleDifference({required this.x, required this.y, required this.r, required this.hardness});

  factory PuzzleDifference.fromJson(Map<String, dynamic> j) => PuzzleDifference(
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        r: (j['r'] as num).toDouble(),
        hardness: (j['hardness'] as num?)?.toDouble() ?? 0.5,
      );

  final double x;
  final double y;

  /// Radius as a fraction of the picture's width.
  final double r;

  /// 0 = easy to see (big, high-contrast change), 1 = hard (small, subtle, busy area).
  final double hardness;
}

class PhotoPuzzle {
  const PhotoPuzzle({
    required this.id,
    required this.width,
    required this.height,
    required this.difficulty,
    required this.differences,
  });

  factory PhotoPuzzle.fromJson(Map<String, dynamic> j) => PhotoPuzzle(
        id: j['id'] as String,
        width: (j['width'] as num).toInt(),
        height: (j['height'] as num).toInt(),
        difficulty: (j['difficulty'] as num?)?.toDouble() ?? 0.5,
        differences: [
          for (final d in j['differences'] as List) PuzzleDifference.fromJson(d as Map<String, dynamic>),
        ],
      );

  final String id;
  final int width;
  final int height;

  /// 0–1, from the image analysis (size, contrast and clutter of the changes).
  final double difficulty;
  final List<PuzzleDifference> differences;

  double get aspectRatio => width / height;
  String get originalAsset => 'assets/spot_difference/images/${id}_a.jpg';
  String get changedAsset => 'assets/spot_difference/images/${id}_b.jpg';

  /// Index of the unfound difference at a tap (0–1 coordinates), or null.
  /// [tolerance] widens the target (1 = exactly the circle in the answer key).
  int? hitTest(double tx, double ty, Set<int> found, double tolerance) {
    int? best;
    var bestDist = double.infinity;
    for (var i = 0; i < differences.length; i++) {
      if (found.contains(i)) continue;
      final d = differences[i];
      // Measure in width units so circles stay round on non-square pictures.
      final dist = sqrt(pow(tx - d.x, 2) + pow((ty - d.y) / aspectRatio, 2));
      // Small circles get a minimum target so they are fair to tap.
      final radius = max(d.r, 0.045) * tolerance;
      if (dist <= radius && dist < bestDist) {
        best = i;
        bestDist = dist;
      }
    }
    return best;
  }
}

/// Loads the puzzles whose pictures are actually bundled. The pictures are
/// not in git (licensing), so a fresh checkout has none: the game then falls
/// back to the built-in picture grid.
abstract class PuzzlePackLoader {
  Future<List<PhotoPuzzle>> load();
}

class AssetPuzzlePackLoader implements PuzzlePackLoader {
  AssetPuzzlePackLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  Future<List<PhotoPuzzle>>? _cached;

  @override
  Future<List<PhotoPuzzle>> load() => _cached ??= _load();

  Future<List<PhotoPuzzle>> _load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
      final assets = manifest.listAssets().toSet();
      final json = jsonDecode(await _bundle.loadString('assets/spot_difference/puzzles.json')) as Map<String, dynamic>;
      return [
        for (final p in json['puzzles'] as List) PhotoPuzzle.fromJson(p as Map<String, dynamic>),
      ].where((p) => assets.contains(p.originalAsset) && assets.contains(p.changedAsset)).toList();
    } catch (_) {
      return const [];
    }
  }
}
