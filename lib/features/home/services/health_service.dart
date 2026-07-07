import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// Fetches health data from Google Fit / Health Connect.
/// Mirrors the reference implementation at lib/health_services.dart.
class HealthService {
  final Health _health = Health();

  final List<HealthDataType> types = [
    HealthDataType.STEPS,
    HealthDataType.HEART_RATE,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.TOTAL_CALORIES_BURNED,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.BLOOD_OXYGEN,
    HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
    HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
    HealthDataType.BODY_TEMPERATURE,
    HealthDataType.WEIGHT,
    HealthDataType.HEIGHT,
    HealthDataType.BODY_MASS_INDEX,
    HealthDataType.BLOOD_GLUCOSE,
    HealthDataType.RESPIRATORY_RATE,
    HealthDataType.WATER,
  ];

  Future<bool> isAvailable() async {
    try {
      return await _health.isHealthConnectAvailable();
    } catch (e) {
      debugPrint('HealthService.isAvailable error: $e');
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    try {
      await _health.configure();
      await Future.delayed(const Duration(milliseconds: 300));

      final permissions =
          List.filled(types.length, HealthDataAccess.READ_WRITE);

      final granted =
          await _health.requestAuthorization(types, permissions: permissions);
      final hasPermission =
          await _health.hasPermissions(types, permissions: permissions) ?? false;

      debugPrint('HealthService granted: $granted | hasPermission: $hasPermission');
      return granted || hasPermission;
    } catch (e) {
      debugPrint('HealthService.requestPermissions error: $e');
      return false;
    }
  }

  /// Returns a map with these keys (all zeroed when no data is available):
  ///   steps, heartRate, activeCalories, totalCalories, sleepHours,
  ///   bloodOxygen, systolic, diastolic, temperature, respiratoryRate,
  ///   water, weight, height, bmi, bloodGlucose
  Future<Map<String, dynamic>> fetchAllData() async {
    final Map<String, dynamic> result = {
      'steps': 0,
      'heartRate': 0.0,
      'activeCalories': 0.0,
      'totalCalories': 0.0,
      'sleepHours': 0.0,
      'bloodOxygen': 0.0,
      'systolic': 0.0,
      'diastolic': 0.0,
      'temperature': 0.0,
      'respiratoryRate': 0.0,
      'water': 0.0,
      'weight': 0.0,
      'height': 0.0,
      'bmi': 0.0,
      'bloodGlucose': 0.0,
    };

    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekAgo = now.subtract(const Duration(days: 7));

      // Steps: today's total
      try {
        final steps = await _health.getTotalStepsInInterval(today, now);
        result['steps'] = steps ?? 0;
        debugPrint('HealthService steps: ${result["steps"]}');
      } catch (e) {
        debugPrint('HealthService steps error: $e');
      }

      // All other metrics
      try {
        List<HealthDataPoint> data = await _health.getHealthDataFromTypes(
          types: [
            HealthDataType.HEART_RATE,
            HealthDataType.ACTIVE_ENERGY_BURNED,
            HealthDataType.TOTAL_CALORIES_BURNED,
            HealthDataType.SLEEP_ASLEEP,
            HealthDataType.BLOOD_OXYGEN,
            HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
            HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
            HealthDataType.BODY_TEMPERATURE,
            HealthDataType.WEIGHT,
            HealthDataType.HEIGHT,
            HealthDataType.BODY_MASS_INDEX,
            HealthDataType.BLOOD_GLUCOSE,
            HealthDataType.RESPIRATORY_RATE,
            HealthDataType.WATER,
          ],
          startTime: weekAgo,
          endTime: now,
        );

        data = _health.removeDuplicates(data);
        debugPrint('HealthService total data points: ${data.length}');

        double heartSum = 0, heartCount = 0;
        double activeCalSum = 0;
        double totalCalSum = 0;
        double sleepSum = 0;
        double spo2Sum = 0, spo2Count = 0;
        double sysSum = 0, sysCount = 0;
        double diaSum = 0, diaCount = 0;
        double tempSum = 0, tempCount = 0;
        double waterSum = 0;
        double respSum = 0, respCount = 0;

        for (final point in data) {
          final val =
              (point.value as NumericHealthValue).numericValue.toDouble();
          final isToday = point.dateFrom.isAfter(today);

          switch (point.type) {
            case HealthDataType.HEART_RATE:
              if (isToday) {
                heartSum += val;
                heartCount++;
              }
              break;
            case HealthDataType.ACTIVE_ENERGY_BURNED:
              if (isToday) activeCalSum += val;
              break;
            case HealthDataType.TOTAL_CALORIES_BURNED:
              if (isToday) totalCalSum += val;
              break;
            case HealthDataType.SLEEP_ASLEEP:
              // Sleep is measured in minutes; prior night, not today
              if (!isToday) sleepSum += val;
              break;
            case HealthDataType.BLOOD_OXYGEN:
              if (isToday) {
                spo2Sum += val;
                spo2Count++;
              }
              break;
            case HealthDataType.BLOOD_PRESSURE_SYSTOLIC:
              if (isToday) {
                sysSum += val;
                sysCount++;
              }
              break;
            case HealthDataType.BLOOD_PRESSURE_DIASTOLIC:
              if (isToday) {
                diaSum += val;
                diaCount++;
              }
              break;
            case HealthDataType.BODY_TEMPERATURE:
              if (isToday) {
                tempSum += val;
                tempCount++;
              }
              break;
            case HealthDataType.WEIGHT:
              result['weight'] = val;
              break;
            case HealthDataType.HEIGHT:
              result['height'] = val;
              break;
            case HealthDataType.BODY_MASS_INDEX:
              result['bmi'] = val;
              break;
            case HealthDataType.BLOOD_GLUCOSE:
              result['bloodGlucose'] = val;
              break;
            case HealthDataType.RESPIRATORY_RATE:
              if (isToday) {
                respSum += val;
                respCount++;
              }
              break;
            case HealthDataType.WATER:
              if (isToday) waterSum += val;
              break;
            default:
              break;
          }
        }

        result['heartRate'] = heartCount > 0 ? heartSum / heartCount : 0.0;
        result['activeCalories'] = activeCalSum;
        result['totalCalories'] = totalCalSum;
        result['sleepHours'] = sleepSum / 60.0; // minutes → hours
        result['bloodOxygen'] = spo2Count > 0 ? spo2Sum / spo2Count : 0.0;
        result['systolic'] = sysCount > 0 ? sysSum / sysCount : 0.0;
        result['diastolic'] = diaCount > 0 ? diaSum / diaCount : 0.0;
        result['temperature'] = tempCount > 0 ? tempSum / tempCount : 0.0;
        result['water'] = waterSum;
        result['respiratoryRate'] = respCount > 0 ? respSum / respCount : 0.0;
      } catch (e) {
        debugPrint('HealthService data fetch error: $e');
      }
    } catch (e) {
      debugPrint('HealthService.fetchAllData error: $e');
    }

    debugPrint('HealthService result: $result');
    return result;
  }
}
