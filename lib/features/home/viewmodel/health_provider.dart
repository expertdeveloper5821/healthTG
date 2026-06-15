import 'package:demo_p/features/home/services/health_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for all fetched health data.
/// Exposed as Map<String, dynamic> with the keys documented in [HealthService.fetchAllData].
final healthProvider =
    NotifierProvider<HealthNotifier, Map<String, dynamic>>(HealthNotifier.new);

class HealthNotifier extends Notifier<Map<String, dynamic>> {
  final HealthService _service = HealthService();
  bool _isLoading = false;

  @override
  Map<String, dynamic> build() => const {};

  /// Fetches all health data from Health Connect / Google Fit.
  /// Guarded against concurrent calls; safe to call from lifecycle hooks.
  Future<void> fetchHealthData() async {
    if (_isLoading) return;
    _isLoading = true;
    try {
      final available = await _service.isAvailable();
      if (!available) return;

      await _service.requestPermissions();
      final data = await _service.fetchAllData();
      state = data;
    } catch (e) {
      // Keep the previous state; the UI shows zeros/dashes for missing data.
    } finally {
      _isLoading = false;
    }
  }
}
