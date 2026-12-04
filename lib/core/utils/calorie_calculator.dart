import '../constants/app_constants.dart';

/// Calorías quemadas con la fórmula MET:
///
///   kcal = MET × peso (kg) × tiempo (horas)
///
/// Se calcula POR INTENSIDAD con el tiempo real que el acelerómetro midió
/// en cada una (descanso, caminata, trote) y se suman.
class CalorieCalculator {
  CalorieCalculator._();

  static double fromIntensityTimes({
    required double weightKg,
    required Map<Intensity, Duration> times,
  }) {
    if (weightKg <= 0) return 0;
    double total = 0;
    times.forEach((intensity, duration) {
      final hours = duration.inMilliseconds / 3600000;
      total += intensity.met * weightKg * hours;
    });
    return total;
  }

  /// Texto: "245 kcal" (o "—" si no hay dato).
  static String format(double kcal) =>
      kcal <= 0 ? '—' : '${kcal.round()} kcal';
}
