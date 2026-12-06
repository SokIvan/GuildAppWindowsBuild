enum CityStyle { full, dot, outline, floating }

class MapDisplaySettings {
  final bool showGrid;
  final bool showLabels;
  final bool showPaths;
  final CityStyle cityStyle;
  final bool labelAbove;
  final bool floatingKeepSquares;
  final double floatingFontScreenSize;   // размер плавающей подписи (снаружи)
  final double floatingCoordScreenSize;  // размер координат внутри квадрата

  const MapDisplaySettings({
    this.showGrid = true,
    this.showLabels = true,
    this.showPaths = true,
    this.cityStyle = CityStyle.full,
    this.labelAbove = false,
    this.floatingKeepSquares = true,
    this.floatingFontScreenSize = 12.0,
    this.floatingCoordScreenSize = 8.0,
  });

  MapDisplaySettings copyWith({
    bool? showGrid,
    bool? showLabels,
    bool? showPaths,
    CityStyle? cityStyle,
    bool? labelAbove,
    bool? floatingKeepSquares,
    double? floatingFontScreenSize,
    double? floatingCoordScreenSize,
  }) =>
      MapDisplaySettings(
        showGrid: showGrid ?? this.showGrid,
        showLabels: showLabels ?? this.showLabels,
        showPaths: showPaths ?? this.showPaths,
        cityStyle: cityStyle ?? this.cityStyle,
        labelAbove: labelAbove ?? this.labelAbove,
        floatingKeepSquares:
            floatingKeepSquares ?? this.floatingKeepSquares,
        floatingFontScreenSize:
            floatingFontScreenSize ?? this.floatingFontScreenSize,
        floatingCoordScreenSize:
            floatingCoordScreenSize ?? this.floatingCoordScreenSize,
      );

  Map<String, dynamic> toJson() => {
        'showGrid': showGrid,
        'showLabels': showLabels,
        'showPaths': showPaths,
        'cityStyle': cityStyle.name,
        'labelAbove': labelAbove,
        'floatingKeepSquares': floatingKeepSquares,
        'floatingFontScreenSize': floatingFontScreenSize,
        'floatingCoordScreenSize': floatingCoordScreenSize,
      };

  factory MapDisplaySettings.fromJson(Map<String, dynamic> j) =>
      MapDisplaySettings(
        showGrid: (j['showGrid'] as bool?) ?? true,
        showLabels: (j['showLabels'] as bool?) ?? true,
        showPaths: (j['showPaths'] as bool?) ?? true,
        cityStyle: CityStyle.values.firstWhere(
          (s) => s.name == j['cityStyle'],
          orElse: () => CityStyle.full,
        ),
        labelAbove: (j['labelAbove'] as bool?) ?? false,
        floatingKeepSquares: (j['floatingKeepSquares'] as bool?) ?? true,
        floatingFontScreenSize:
            (j['floatingFontScreenSize'] as num?)?.toDouble() ?? 12.0,
        floatingCoordScreenSize:
            (j['floatingCoordScreenSize'] as num?)?.toDouble() ?? 8.0,
      );
}