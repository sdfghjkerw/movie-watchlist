import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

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
  MapLibreMapController? _controller;

  @override
  void didUpdateWidget(covariant CinemaMapCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedCinemaId != widget.selectedCinemaId) {
      _focusSelected();
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      MapLibreMap(
        styleString: _openFreeMapStyleUrl,
        initialCameraPosition: CameraPosition(
          target: LatLng(
            widget.result.center.latitude,
            widget.result.center.longitude,
          ),
          zoom: 13,
        ),
        onMapCreated: (controller) {
          _controller = controller;
          controller.onCircleTapped.add(_onCircleTapped);
        },
        onStyleLoadedCallback: _addMapMarkers,
        myLocationEnabled: false,
        compassEnabled: true,
        attributionButtonPosition: AttributionButtonPosition.bottomLeft,
        logoViewPosition: LogoViewPosition.bottomLeft,
      ),
    ],
  );

  Future<void> _addMapMarkers() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.clearCircles();
      await controller.addCircles(
        [
          for (final cinema in widget.result.cinemas)
            CircleOptions(
              geometry: LatLng(
                cinema.location.latitude,
                cinema.location.longitude,
              ),
              circleRadius: 9,
              circleColor: '#A88DBB',
              circleStrokeColor: '#F4EFE8',
              circleStrokeWidth: 2,
            ),
        ],
        [
          for (final cinema in widget.result.cinemas) {'cinemaId': cinema.id},
        ],
      );
      await controller.addCircle(
        CircleOptions(
          geometry: LatLng(
            widget.result.center.latitude,
            widget.result.center.longitude,
          ),
          circleRadius: 8,
          circleColor: '#91A88B',
          circleStrokeColor: '#F4EFE8',
          circleStrokeWidth: 3,
        ),
        const {'currentLocation': true},
      );
    } catch (_) {
      // The base map remains usable if marker rendering fails.
    }
  }

  void _onCircleTapped(Circle circle) {
    final id = circle.data?['cinemaId'];
    if (id is String) widget.onCinemaSelected(id);
  }

  Future<void> _focusSelected() async {
    final id = widget.selectedCinemaId;
    if (id == null) return;
    CinemaTheater? cinema;
    for (final item in widget.result.cinemas) {
      if (item.id == id) cinema = item;
    }
    if (cinema != null) {
      await _controller?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(cinema.location.latitude, cinema.location.longitude),
          16,
        ),
      );
    }
  }
}

const _openFreeMapStyleUrl = 'https://tiles.openfreemap.org/styles/liberty';
