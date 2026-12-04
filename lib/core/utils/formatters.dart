import 'package:intl/intl.dart';

/// Funciones para mostrar datos de forma legible.
class Formatters {
  Formatters._();

  static final DateFormat _dateTime = DateFormat('dd/MM/yyyy HH:mm');
  static final DateFormat _date = DateFormat('dd/MM/yyyy');

  /// 24/11/2026 18:30
  static String dateTime(DateTime d) => _dateTime.format(d);

  /// 24/11/2026
  static String date(DateTime d) => _date.format(d);

  /// 00:05:07
  static String duration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    return '${two(h)}:${two(m)}:${two(s)}';
  }

  /// 850 m  |  1.25 km
  static String distance(double meters) {
    if (meters < 1000) return '${meters.toStringAsFixed(0)} m';
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  /// 5.4 km/h
  static String speed(double metersPerSecond) =>
      '${(metersPerSecond * 3.6).toStringAsFixed(1)} km/h';

  /// Ritmo: 6'12" /km  (minutos por kilómetro)
  static String pace(double metersPerSecond) {
    const empty = "--'--\"";
    if (metersPerSecond < 0.3) return empty;
    final secondsPerKm = 1000 / metersPerSecond;
    if (secondsPerKm >= 3600) return empty;
    var minutes = secondsPerKm ~/ 60;
    var seconds = (secondsPerKm % 60).round();
    if (seconds == 60) {
      minutes++;
      seconds = 0;
    }
    return "$minutes'${seconds.toString().padLeft(2, '0')}\"";
  }
}
