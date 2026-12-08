import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flutter/foundation.dart' show immutable;

/// One entry of FLO's chart list: an id and the name FLO gives it (Korean).
@immutable
class ChartMenuItem {
  const ChartMenuItem({required this.id, required this.name});

  final String id;
  final String name;

  FloLink get link => FloLink(FloLinkKind.chart, id);

  @override
  bool operator ==(Object other) =>
      other is ChartMenuItem && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'ChartMenuItem($id, $name)';
}

/// Where the home screen gets the chart list from. FloApi is the real one;
/// tests inject a fake.
abstract interface class ChartMenuSource {
  /// Throws a [FloException] on failure.
  Future<List<ChartMenuItem>> fetchChartMenu();
}
