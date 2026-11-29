import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Animation;
import 'package:yandex_maps_mapkit_lite/mapkit.dart';
import 'package:yandex_maps_mapkit_lite/yandex_map.dart';

import '../../app/mapkit_bootstrap_native.dart' show isMapKitInitialized;
import '../../domain/models/cinema_theater.dart';
import '../state/nearby_cinemas_controller.dart';

class CinemaMapCanvas extends StatefulWidget {
  const CinemaMapCanvas({
    super.key,
    required this.result,
    required this.selectedCinemaId,
    required this.onCinemaSelected,
  });

  final NearbyCinemaSearch result;
  final String? selectedCinemaId;
  final ValueChanged<String> onCinemaSelected;

  @override
  State<CinemaMapCanvas> createState() => _CinemaMapCanvasState();
}

class _CinemaMapCanvasState extends State<CinemaMapCanvas> {
  MapWindow? _window;
  final List<_CinemaTapListener> _listeners = [];

  @override
  void didUpdateWidget(covariant CinemaMapCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final dataChanged = oldWidget.result.cinemas != widget.result.cinemas;
    if (dataChanged && _window != null) _setMapObjects();
    if (oldWidget.selectedCinemaId != widget.selectedCinemaId) {
      _focusSelected();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const Center(child: Text('Карта доступна в Android-приложении.'));
    }
    if (!isMapKitInitialized) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Не удалось запустить Яндекс Карту. Проверь локальный ключ MapKit и подключение к интернету.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return YandexMap(onMapCreated: _onMapCreated);
  }

  void _onMapCreated(MapWindow window) {
    _window = window;
    window.map.move(
      _cameraPosition(
        widget.result.center.latitude,
        widget.result.center.longitude,
        13,
      ),
    );
    _setMapObjects();
  }

  void _setMapObjects() {
    final map = _window?.map;
    if (map == null) return;
    map.mapObjects.clear();
    _listeners.clear();
    for (final cinema in widget.result.cinemas) {
      final marker = map.mapObjects.addPlacemarkWithPoint(
        Point(
          latitude: cinema.location.latitude,
          longitude: cinema.location.longitude,
        ),
      );
      marker.userData = cinema.id;
      final listener = _CinemaTapListener((id) {
        widget.onCinemaSelected(id);
      });
      _listeners.add(listener);
      marker.addTapListener(listener);
    }
    map.mapObjects.addPlacemarkWithPoint(
      Point(
        latitude: widget.result.center.latitude,
        longitude: widget.result.center.longitude,
      ),
    );
  }

  void _focusSelected() {
    final id = widget.selectedCinemaId;
    if (id == null) return;
    CinemaTheater? cinema;
    for (final item in widget.result.cinemas) {
      if (item.id == id) cinema = item;
    }
    if (cinema != null) {
      _window?.map.move(
        _cameraPosition(
          cinema.location.latitude,
          cinema.location.longitude,
          16,
        ),
        animation: const Animation(duration: .35),
      );
    }
  }

  CameraPosition _cameraPosition(
    double latitude,
    double longitude,
    double zoom,
  ) => CameraPosition(
    Point(latitude: latitude, longitude: longitude),
    zoom: zoom,
    azimuth: 0,
    tilt: 0,
  );
}

class _CinemaTapListener extends MapObjectTapListener {
  _CinemaTapListener(this.onTap);

  final ValueChanged<String> onTap;

  @override
  bool onMapObjectTap(MapObject mapObject, Point point) {
    final id = mapObject.userData;
    if (id is! String) return false;
    onTap(id);
    return true;
  }
}
