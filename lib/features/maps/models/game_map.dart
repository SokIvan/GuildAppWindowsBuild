class MapCity {
  final String id;
  final int x, y;
  final String type;
  final String? label;
  final String? color;
  final String? textColor;
  final bool isCustom;

  MapCity({
    required this.id,
    required this.x,
    required this.y,
    required this.type,
    this.label,
    this.color,
    this.textColor,
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'type': type,
        'label': label,
        'color': color,
        'textColor': textColor,
        'isCustom': isCustom,
      };

  factory MapCity.fromJson(Map<String, dynamic> j) => MapCity(
        id: j['id'] as String,
        x: j['x'] as int,
        y: j['y'] as int,
        type: j['type'] as String,
        label: j['label'] as String?,
        color: j['color'] as String?,
        textColor: j['textColor'] as String?,
        isCustom: (j['isCustom'] as bool?) ?? false,
      );

  MapCity copyWith({
    String? label,
    String? color,
    String? textColor,
    bool clearColor = false,
    bool clearTextColor = false,
  }) =>
      MapCity(
        id: id,
        x: x,
        y: y,
        type: type,
        label: label ?? this.label,
        color: clearColor ? null : (color ?? this.color),
        textColor: clearTextColor ? null : (textColor ?? this.textColor),
        isCustom: isCustom,
      );
}

class MapPoint {
  final int x, y;
  const MapPoint({required this.x, required this.y});
  Map<String, dynamic> toJson() => {'x': x, 'y': y};
  factory MapPoint.fromJson(Map<String, dynamic> j) =>
      MapPoint(x: j['x'] as int, y: j['y'] as int);
}

class PaintedCell {
  final int x, y;
  final String color;
  final bool protected;

  PaintedCell({
    required this.x,
    required this.y,
    required this.color,
    this.protected = false,
  });

  String get key => '$x:$y';

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'color': color,
        'protected': protected,
      };

  factory PaintedCell.fromJson(Map<String, dynamic> j) => PaintedCell(
        x: j['x'] as int,
        y: j['y'] as int,
        color: j['color'] as String,
        protected: (j['protected'] as bool?) ?? false,
      );
}

class MapPath {
  final String id;
  final List<MapPoint> points;
  final String color;
  final bool hasArrow;

  MapPath({
    required this.id,
    required this.points,
    required this.color,
    this.hasArrow = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'points': points.map((p) => p.toJson()).toList(),
        'color': color,
        'hasArrow': hasArrow,
      };

  factory MapPath.fromJson(Map<String, dynamic> j) => MapPath(
        id: j['id'] as String,
        points: (j['points'] as List)
            .map((e) => MapPoint.fromJson(e as Map<String, dynamic>))
            .toList(),
        color: j['color'] as String,
        hasArrow: (j['hasArrow'] as bool?) ?? false,
      );
}

class GameMap {
  final String id;
  final String name;
  final int size;
  final List<MapCity> cities;
  final List<PaintedCell> cells;
  final List<MapPath> paths;

  GameMap({
    required this.id,
    required this.name,
    required this.size,
    this.cities = const [],
    this.cells = const [],
    this.paths = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'cities': cities.map((c) => c.toJson()).toList(),
        'cells': cells.map((c) => c.toJson()).toList(),
        'paths': paths.map((p) => p.toJson()).toList(),
      };

  factory GameMap.fromJson(Map<String, dynamic> j) => GameMap(
        id: j['id'] as String,
        name: j['name'] as String,
        size: j['size'] as int,
        cities: (j['cities'] as List?)
                ?.map((e) => MapCity.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        cells: (j['cells'] as List?)
                ?.map((e) => PaintedCell.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        paths: (j['paths'] as List?)
                ?.map((e) => MapPath.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );
}