import 'dart:math';

import '../../data/models/route_point.dart';

/// Cálculos geográficos para la ruta GPS.
class GeoUtils {
  GeoUtils._();

  static const double _earthRadiusMeters = 6371000;

  /// Distancia en metros entre dos coordenadas (fórmula de Haversine).
  static double distanceBetween(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = _toRad(lat2 - lat1);
    final dLon = _toRad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(lat1)) * cos(_toRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  /// Distancia total recorrida sumando cada tramo de la ruta.
  static double totalDistance(List<RoutePoint> points) {
    double total = 0;
    for (var i = 1; i < points.length; i++) {
      total += distanceBetween(
        points[i - 1].latitude,
        points[i - 1].longitude,
        points[i].latitude,
        points[i].longitude,
      );
    }
    return total;
  }

  static double _toRad(double deg) => deg * pi / 180;
}
