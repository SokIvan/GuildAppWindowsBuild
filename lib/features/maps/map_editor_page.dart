import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_notifier.dart';
import '../shell/app_drawer.dart';
import 'models/game_map.dart';
import 'models/map_display_settings.dart';
import 'personal_map_storage.dart';
import 'widgets/map_painter.dart';
import 'map_export.dart';

enum MapMode { global, personal }
enum MapTool { pan, paintCell, paintProtected, addCity, colorCity, drawPath, eraser }

const kCellSize = 10.0;
const kPresetColors = [
  '#F44336', '#E91E63', '#9C27B0', '#673AB7',
  '#3F51B5', '#2196F3', '#03A9F4', '#00BCD4',
  '#009688', '#4CAF50', '#8BC34A', '#CDDC39',
  '#FFEB3B', '#FFC107', '#FF9800', '#FF5722',
  '#795548', '#9E9E9E', '#607B8B', '#000000',
];

class MapEditorPage extends ConsumerStatefulWidget {
  final String mapId;
  const MapEditorPage({super.key, required this.mapId});

  @override
  ConsumerState<MapEditorPage> createState() => _MapEditorPageState();
}

class _MapEditorPageState extends ConsumerState<MapEditorPage> {
  final _transform = TransformationController();
  final _uuid = const Uuid();
  final _storage = PersonalMapStorage();

  MapMode _mode = MapMode.global;
  MapTool _tool = MapTool.pan;
  String _selectedColor = kPresetColors[0];
  GameMap? _globalMap;
  GameMap? _personalMap;
  List<MapPoint> _tempPath = [];
  MapDisplaySettings _display = const MapDisplaySettings();
  bool _initialZoomSet = false;
  bool _loading = true;
  String? _error;
  Size _viewportSize = Size.zero;

  GameMap? get _currentMap =>
      _mode == MapMode.global ? _globalMap : _personalMap;

  bool get _isAdmin => ref.read(authProvider).user?.isAdmin ?? false;
  bool get _canEdit =>
      _mode == MapMode.personal || (_mode == MapMode.global && _isAdmin);

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransformChanged);
    _load();
  }

  @override
  void dispose() {
    _transform.removeListener(_onTransformChanged);
    _transform.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final json = await api.getJson('/maps/${widget.mapId}');
      final global = GameMap.fromJson(json);
      final personal = await _storage.load(widget.mapId) ??
          GameMap.fromJson(global.toJson());
      final display = await _storage.loadDisplay();
      setState(() {
        _globalMap = global;
        _personalMap = personal;
        _display = display;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _persistPersonal() async {
    if (_personalMap != null) await _storage.save(_personalMap!);
  }

  Future<void> _saveGlobal() async {
    if (_globalMap == null) return;
    try {
      final api = ref.read(apiClientProvider);
      await api.putJson('/maps/${_globalMap!.id}', _globalMap!.toJson());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось сохранить: $e')),
        );
      }
    }
  }

  double get _currentScale => _transform.value.getMaxScaleOnAxis();

  void _zoom(double factor) {
    if (_viewportSize.width == 0) return;
    final m = _transform.value.clone();
    final currentScale = m.getMaxScaleOnAxis();
    final newScale = (currentScale * factor).clamp(0.1, 5.0);
    if ((newScale - currentScale).abs() < 0.001) return;

    final cx = _viewportSize.width / 2;
    final cy = _viewportSize.height / 2;
    final tx = m.storage[12];
    final ty = m.storage[13];
    final cxChild = (cx - tx) / currentScale;
    final cyChild = (cy - ty) / currentScale;
    final newTx = cx - cxChild * newScale;
    final newTy = cy - cyChild * newScale;

    _transform.value = Matrix4.identity()
      ..translate(newTx, newTy)
      ..scale(newScale);
  }

  void _resetZoom() {
    if (_viewportSize.width == 0 || _currentMap == null) return;
    final mapSize = _currentMap!.size * kCellSize;
    final scale = math.min(
          _viewportSize.width / mapSize,
          _viewportSize.height / mapSize,
        ) *
        0.95;
    final tx = (_viewportSize.width - mapSize * scale) / 2;
    final ty = (_viewportSize.height - mapSize * scale) / 2;
    _transform.value = Matrix4.identity()
      ..translate(tx, ty)
      ..scale(scale);
  }

  void _setInitialZoom(Size viewport, GameMap map) {
    _viewportSize = viewport;
    if (_initialZoomSet) return;
    _initialZoomSet = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final mapSize = map.size * kCellSize;
      final scale = math.min(
            viewport.width / mapSize,
            viewport.height / mapSize,
          ) *
          0.95;
      final tx = (viewport.width - mapSize * scale) / 2;
      final ty = (viewport.height - mapSize * scale) / 2;
      _transform.value = Matrix4.identity()
        ..translate(tx, ty)
        ..scale(scale);
    });
  }

  void _setMode(MapMode mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _tool = MapTool.pan;
      _tempPath = [];
    });
    if (mode == MapMode.global) _load();
  }

  void _onTap(TapUpDetails details) {
    final map = _currentMap;
    if (map == null) return;
    final x = (details.localPosition.dx / kCellSize).floor();
    final y = (details.localPosition.dy / kCellSize).floor();
    if (x < 0 || y < 0 || x >= map.size || y >= map.size) return;

    switch (_tool) {
      case MapTool.pan:
        return;
      case MapTool.paintCell:
        _paintCell(x, y, protected: false);
        break;
      case MapTool.paintProtected:
        _paintCell(x, y, protected: true);
        break;
      case MapTool.addCity:
        _addCity(x, y);
        break;
      case MapTool.colorCity:
        _colorCityAt(x, y);
        break;
      case MapTool.drawPath:
        _appendPathPoint(x, y);
        break;
      case MapTool.eraser:
        _erase(x, y);
        break;
    }
  }

  bool _requireEdit() {
    if (!_canEdit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_mode == MapMode.global
              ? 'Редактировать общую карту могут только администраторы'
              : 'Редактирование доступно только в личном режиме'),
        ),
      );
      return false;
    }
    return true;
  }

  void _replaceMap(GameMap map) {
    if (_mode == MapMode.global) {
      setState(() => _globalMap = map);
      _saveGlobal();
    } else {
      setState(() => _personalMap = map);
      _persistPersonal();
    }
  }

  void _paintCell(int x, int y, {required bool protected}) {
    if (!_requireEdit()) return;
    final map = _currentMap!;
    final cells = [...map.cells];
    final idx = cells.indexWhere((c) => c.x == x && c.y == y);
    final newCell = PaintedCell(
      x: x,
      y: y,
      color: _selectedColor,
      protected: protected,
    );
    if (idx < 0) {
      cells.add(newCell);
    } else {
      cells[idx] = newCell;
    }
    _replaceMap(GameMap(
      id: map.id,
      name: map.name,
      size: map.size,
      cities: map.cities,
      cells: cells,
      paths: map.paths,
    ));
  }

  void _erase(int x, int y) {
    if (!_requireEdit()) return;
    final map = _currentMap!;

    final cellsIdx = map.cells.indexWhere((c) => c.x == x && c.y == y);
    if (cellsIdx >= 0) {
      final cells = [...map.cells]..removeAt(cellsIdx);
      _replaceMap(GameMap(
        id: map.id, name: map.name, size: map.size,
        cities: map.cities, cells: cells, paths: map.paths,
      ));
      return;
    }

    final cityIdx = map.cities.indexWhere(
      (c) => c.isCustom && x >= c.x && x < c.x + 3 && y >= c.y && y < c.y + 3,
    );
    if (cityIdx >= 0) {
      final cities = [...map.cities]..removeAt(cityIdx);
      _replaceMap(GameMap(
        id: map.id, name: map.name, size: map.size,
        cities: cities, cells: map.cells, paths: map.paths,
      ));
      return;
    }

    final pathIdx = map.paths.indexWhere((p) => _pathHit(p, x, y));
    if (pathIdx >= 0) {
      final paths = [...map.paths]..removeAt(pathIdx);
      _replaceMap(GameMap(
        id: map.id, name: map.name, size: map.size,
        cities: map.cities, cells: map.cells, paths: paths,
      ));
      return;
    }
  }

  bool _pathHit(MapPath path, int x, int y) {
    final cx = x * kCellSize + kCellSize / 2;
    final cy = y * kCellSize + kCellSize / 2;
    for (var i = 0; i < path.points.length - 1; i++) {
      final a = path.points[i];
      final b = path.points[i + 1];
      final ax = a.x * kCellSize + kCellSize / 2;
      final ay = a.y * kCellSize + kCellSize / 2;
      final bx = b.x * kCellSize + kCellSize / 2;
      final by = b.y * kCellSize + kCellSize / 2;
      if (_distPointToSegment(cx, cy, ax, ay, bx, by) < kCellSize) {
        return true;
      }
    }
    return false;
  }

  double _distPointToSegment(
      double px, double py, double ax, double ay, double bx, double by) {
    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    if (len2 == 0) return math.sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay));
    var t = ((px - ax) * dx + (py - ay) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final x = ax + t * dx;
    final y = ay + t * dy;
    return math.sqrt((px - x) * (px - x) + (py - y) * (py - y));
  }

  Future<void> _clearAll() async {
    if (!_requireEdit()) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Очистить всё?'),
        content: const Text(
          'Будут удалены все закрашенные клетки, пути и добавленные вручную '
          'города. Исходные города останутся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Очистить'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final map = _currentMap!;
    _replaceMap(GameMap(
      id: map.id,
      name: map.name,
      size: map.size,
      cities: map.cities.where((c) => !c.isCustom).toList(),
      cells: const [],
      paths: const [],
    ));
  }

  Future<void> _addCity(int x, int y) async {
    if (!_requireEdit()) return;
    final label = await _askLabel();
    if (label == null) return;
    final type = await _askType();
    if (type == null) return;
    final fillColor = await _askColor(title: 'Цвет города');
    // null = отмена. Пустая строка = без цвета. Нам нужен отдельный путь:
    // если пользователь отменил выбор цвета — прерываем создание города.
    if (fillColor == null) return;
    final textColor = await _askColor(
      title: 'Цвет текста',
      allowNone: true,
      noneColor: '#000000',
    );
    if (textColor == null) return;

    final map = _currentMap!;
    final city = MapCity(
      id: _uuid.v4(),
      x: x.clamp(1, map.size - 2),
      y: y.clamp(1, map.size - 2),
      type: type,
      label: label.isEmpty ? null : label,
      color: fillColor.isEmpty ? null : fillColor,
      textColor: textColor.isEmpty ? null : textColor,
      isCustom: true,
    );
    _replaceMap(GameMap(
      id: map.id, name: map.name, size: map.size,
      cities: [...map.cities, city], cells: map.cells, paths: map.paths,
    ));
  }

  Future<void> _colorCityAt(int x, int y) async {
    if (!_requireEdit()) return;
    final map = _currentMap!;
    MapCity? found;
    for (final c in map.cities) {
      if (x >= c.x && x < c.x + 3 && y >= c.y && y < c.y + 3) {
        found = c;
        break;
      }
    }
    if (found == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Кликните на город')),
      );
      return;
    }
    final color = await _askColor(title: 'Цвет города');
    if (color == null) return;
    final textColor =
        await _askColor(title: 'Цвет текста', allowNone: true);
    if (textColor == null) return;

    final idx = map.cities.indexWhere((c) => c.id == found!.id);
    final updated = [...map.cities];
    updated[idx] = updated[idx].copyWith(
      color: color.isEmpty ? null : color,
      clearColor: color.isEmpty,
      textColor: textColor.isEmpty ? null : textColor,
      clearTextColor: textColor.isEmpty,
    );
    _replaceMap(GameMap(
      id: map.id, name: map.name, size: map.size,
      cities: updated, cells: map.cells, paths: map.paths,
    ));
  }

  void _appendPathPoint(int x, int y) {
    if (!_requireEdit()) return;
    setState(() {
      _tempPath = [..._tempPath, MapPoint(x: x, y: y)];
    });
  }

  void _finishPath({bool withArrow = false}) {
    if (_tempPath.length < 2) {
      setState(() => _tempPath = []);
      return;
    }
    final map = _currentMap!;
    final path = MapPath(
      id: _uuid.v4(),
      points: _tempPath,
      color: _selectedColor,
      hasArrow: withArrow,
    );
    _tempPath = [];
    _replaceMap(GameMap(
      id: map.id, name: map.name, size: map.size,
      cities: map.cities, cells: map.cells,
      paths: [...map.paths, path],
    ));
  }

  Future<String?> _askLabel() async {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Название города'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Имя гильдии или пусто'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<String?> _askType() async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Тип'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'village'),
            child: const Text('Посёлок'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'city'),
            child: const Text('Город'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'capital'),
            child: const Text('Столица'),
          ),
        ],
      ),
    );
  }

  Future<String?> _askColor({
    String title = 'Выбрать цвет',
    bool allowNone = false,
    String? noneColor,
  }) async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text(title),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (allowNone)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () =>
                          Navigator.pop(ctx, noneColor ?? ''),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.textPrimary,
                      ),
                      child: Text(noneColor != null
                          ? 'По умолчанию ($noneColor)'
                          : 'Без цвета (прозрачный)'),
                    ),
                  ),
                ),
              GridView.count(
                crossAxisCount: 5,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                shrinkWrap: true,
                children: kPresetColors.map((hex) {
                  final c =
                      Color(int.parse('FF${hex.substring(1)}', radix: 16));
                  return GestureDetector(
                    onTap: () => Navigator.pop(ctx, hex),
                    child: Container(
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white24),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
        ],
      ),
    );
  }

  Future<void> _openDisplaySettings() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          MapDisplaySettings s = _display;
          Future<void> update(MapDisplaySettings next) async {
            s = next;
            setLocal(() {});
            setState(() => _display = next);
            await _storage.saveDisplay(next);
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Отображение карты',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Показывать сетку'),
                    value: s.showGrid,
                    onChanged: (v) => update(s.copyWith(showGrid: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Показывать подписи городов'),
                    value: s.showLabels,
                    onChanged: (v) => update(s.copyWith(showLabels: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Показывать пути'),
                    value: s.showPaths,
                    onChanged: (v) => update(s.copyWith(showPaths: v)),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Стиль городов',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _styleChip(s, CityStyle.full, 'Полный', update),
                      _styleChip(s, CityStyle.dot, 'Точки', update),
                      _styleChip(s, CityStyle.outline, 'Контур', update),
                      _styleChip(s, CityStyle.floating, 'Плавающие подписи',
                          update),
                    ],
                  ),
                if (s.cityStyle == CityStyle.floating) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: const Text('Оставлять квадраты городов'),
                      subtitle: const Text(
                        'Выключено — города будут отображаться точками',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: s.floatingKeepSquares,
                      onChanged: (v) => update(s.copyWith(floatingKeepSquares: v)),
                    ),
                    SwitchListTile(
                      title: const Text('Подписи над городом'),
                      subtitle: const Text(
                        'Иначе — под городом',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: s.labelAbove,
                      onChanged: (v) => update(s.copyWith(labelAbove: v)),
                    ),
                    const SizedBox(height: 8),
                    if (s.floatingKeepSquares)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text('Размер координат: ',
                                    style: TextStyle(color: AppTheme.textSecondary)),
                                Text(
                                  '${s.floatingCoordScreenSize.toStringAsFixed(0)} px',
                                  style: const TextStyle(
                                      color: AppTheme.textPrimary,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            Slider(
                              min: 5,
                              max: 18,
                              divisions: 13,
                              value: s.floatingCoordScreenSize.clamp(5, 18),
                              label: s.floatingCoordScreenSize.toStringAsFixed(0),
                              onChanged: (v) =>
                                  update(s.copyWith(floatingCoordScreenSize: v)),
                            ),
                            const Text(
                              'Размер цифр координат внутри квадрата. На экране не зависит '
                              'от зума.',
                              style: TextStyle(
                                  color: AppTheme.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text('Размер подписи: ',
                                  style: TextStyle(color: AppTheme.textSecondary)),
                              Text(
                                '${s.floatingFontScreenSize.toStringAsFixed(0)} px',
                                style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          Slider(
                            min: 8,
                            max: 22,
                            divisions: 14,
                            value: s.floatingFontScreenSize.clamp(8, 22),
                            label: s.floatingFontScreenSize.toStringAsFixed(0),
                            onChanged: (v) =>
                                update(s.copyWith(floatingFontScreenSize: v)),
                          ),
                          const Text(
                            'Размер плавающей подписи снаружи города. Тоже не зависит '
                            'от зума.',
                            style: TextStyle(
                                color: AppTheme.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _styleChip(MapDisplaySettings s, CityStyle value, String label,
      Future<void> Function(MapDisplaySettings) update) {
    final selected = s.cityStyle == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => update(s.copyWith(cityStyle: value)),
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      backgroundColor: AppTheme.surfaceHigh,
      selectedColor: AppTheme.primary,
      showCheckmark: false,
      side: BorderSide.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    final map = _currentMap;

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Text(_globalMap?.name ?? 'Карта'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Отображение',
            onPressed: _openDisplaySettings,
          ),
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: 'Скачать карту',
            onPressed: map == null
                ? null
                : () async {
                    final ok = await exportMapAsPng(
                      map: map,
                      display: _display,
                      cellSize: kCellSize,
                    );
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text(ok
                              ? 'Карта сохранена'
                              : 'Не удалось сохранить карту')),
                    );
                  },
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'Очистить всё',
            onPressed: _canEdit ? _clearAll : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SegmentedButton<MapMode>(
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(
                  value: MapMode.global,
                  label: Text('Общая'),
                  icon: Icon(Icons.public, size: 16),
                ),
                ButtonSegment(
                  value: MapMode.personal,
                  label: Text('Личная'),
                  icon: Icon(Icons.person, size: 16),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => _setMode(s.first),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.redAccent, size: 48),
                        const SizedBox(height: 12),
                        Text(_error!,
                            style: const TextStyle(
                                color: AppTheme.textSecondary),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _load,
                          child: const Text('Повторить'),
                        ),
                      ],
                    ),
                  ),
                )
              : map == null
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        _buildToolbar(),
                        Expanded(child: _buildCanvas(map)),
                        if (_tool == MapTool.drawPath && _tempPath.isNotEmpty)
                          _buildPathControls(),
                      ],
                    ),
      floatingActionButton: map == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'zoomin',
                  onPressed: () => _zoom(1.3),
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'zoomout',
                  onPressed: () => _zoom(1 / 1.3),
                  child: const Icon(Icons.remove),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'fit',
                  onPressed: _resetZoom,
                  child: const Icon(Icons.fit_screen),
                ),
              ],
            ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      color: AppTheme.surface,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _toolButton(MapTool.pan, Icons.pan_tool, 'Обзор'),
            _toolButton(MapTool.paintCell, Icons.brush, 'Красить'),
            _toolButton(
                MapTool.paintProtected, Icons.shield_outlined, 'Защита'),
            _toolButton(MapTool.eraser, Icons.cleaning_services, 'Ластик'),
            _toolButton(MapTool.addCity, Icons.location_city, 'Город'),
            _toolButton(MapTool.colorCity, Icons.palette, 'Цвет города'),
            _toolButton(MapTool.drawPath, Icons.timeline, 'Путь'),
            const SizedBox(width: 8),
            Container(width: 1, height: 32, color: AppTheme.surfaceHigh),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _pickColor,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Color(int.parse(
                      'FF${_selectedColor.substring(1)}',
                      radix: 16)),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white54, width: 2),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _mode == MapMode.global ? 'Общая' : 'Личная',
              style: const TextStyle(
                  color: AppTheme.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolButton(MapTool tool, IconData icon, String tooltip) {
    final selected = _tool == tool;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: selected
              ? AppTheme.primary.withOpacity(0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() {
              _tool = tool;
              if (tool != MapTool.drawPath) _tempPath = [];
            }),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                icon,
                size: 20,
                color: selected ? AppTheme.primary : AppTheme.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickColor() async {
    final c = await _askColor(title: 'Цвет');
    if (c != null && c.isNotEmpty) setState(() => _selectedColor = c);
  }

  Widget _buildCanvas(GameMap map) {
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        _setInitialZoom(constraints.biggest, map);
        final canvasSize = map.size * kCellSize;
        return InteractiveViewer(
          transformationController: _transform,
          minScale: 0.1,
          maxScale: 5.0,
          constrained: false,
          boundaryMargin: const EdgeInsets.all(200),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _onTap,
            child: SizedBox(
              width: canvasSize,
              height: canvasSize,
              child: Container(
                color: Colors.white,
                child: CustomPaint(
                  painter: MapPainter(
                    map: map,
                    cellSize: kCellSize,
                    scale: _currentScale,
                    tempPath: _tempPath.isEmpty ? null : _tempPath,
                    tempPathColor: Color(int.parse(
                        'FF${_selectedColor.substring(1)}',
                        radix: 16)),
                    display: _display,
                    textScaler: textScaler, // <-- передаём
                  ),
                ),
              
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPathControls() {
    return Container(
      color: AppTheme.surfaceHigh,
      padding: const EdgeInsets.all(12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Точек: ${_tempPath.length}',
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _tempPath = []),
              child: const Text('Отмена'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => _finishPath(withArrow: false),
              child: const Text('Линия'),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () => _finishPath(withArrow: true),
              icon: const Icon(Icons.arrow_forward, size: 16),
              label: const Text('Стрелка'),
            ),
          ],
        ),
      ),
    );
  }
}