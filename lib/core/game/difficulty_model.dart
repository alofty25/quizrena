import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// The XGBoost difficulty model, run on the device.
///
/// Trained by tool/difficulty_model/train.py, which exports the boosted
/// trees to [asset]. Predicting walks every tree, adds the leaf values per
/// class and turns the sums into probabilities with softmax, which is what
/// XGBoost does for `multi:softprob`.
///
/// Features, in order: accuracy (0-1), average answer time in seconds,
/// current level (0 easy, 1 medium, 2 hard), rounds played at that level.
class DifficultyModel {
  DifficultyModel._(this.classes, this._baseMargin, this._trees);

  static const String asset = 'assets/models/difficulty_xgb.json';

  /// `easy`, `medium`, `hard`.
  final List<String> classes;
  final List<double> _baseMargin;
  final List<_Node> _trees;

  static Future<DifficultyModel> load([AssetBundle? bundle]) async {
    final String source = await (bundle ?? rootBundle).loadString(asset);
    return DifficultyModel.fromJson(source);
  }

  factory DifficultyModel.fromJson(String source) {
    final Map<String, dynamic> json =
        jsonDecode(source) as Map<String, dynamic>;
    return DifficultyModel._(
      List<String>.from(json['classes'] as List<dynamic>),
      [
        for (final dynamic value in json['base_margin'] as List<dynamic>)
          (value as num).toDouble(),
      ],
      [
        for (final dynamic tree in json['trees'] as List<dynamic>)
          _Node.fromJson(tree as Map<String, dynamic>),
      ],
    );
  }

  /// One probability per class, summing to 1.
  List<double> probabilities(List<double> features) {
    // XGBoost compares in 32-bit floats
    final Float32List x = Float32List.fromList(features);

    final List<double> margins = List<double>.of(_baseMargin);
    for (int i = 0; i < _trees.length; i++) {
      margins[i % classes.length] += _trees[i].predict(x);
    }

    final double top = margins.reduce(max);
    final List<double> exps = [for (final double m in margins) exp(m - top)];
    final double sum = exps.reduce((a, b) => a + b);
    return [for (final double e in exps) e / sum];
  }
}

class _Node {
  _Node.leaf(this.value) : feature = -1, threshold = 0, yes = null, no = null;

  _Node.split(this.feature, this.threshold, this.yes, this.no) : value = 0;

  factory _Node.fromJson(Map<String, dynamic> json) {
    if (json.containsKey('v')) {
      return _Node.leaf((json['v'] as num).toDouble());
    }
    return _Node.split(
      json['f'] as int,
      _float32((json['t'] as num).toDouble()),
      _Node.fromJson(json['y'] as Map<String, dynamic>),
      _Node.fromJson(json['n'] as Map<String, dynamic>),
    );
  }

  final int feature;
  final double threshold;
  final _Node? yes;
  final _Node? no;
  final double value;

  double predict(Float32List x) {
    _Node node = this;
    while (node.feature >= 0) {
      node = x[node.feature] < node.threshold ? node.yes! : node.no!;
    }
    return node.value;
  }

  static double _float32(double value) => Float32List.fromList([value])[0];
}
