import 'database_service_web_indexed.dart';
import 'statistics_computation_service.dart';

Future<StatisticsOverview> loadStatisticsOverview({
  required int? selectedYear,
  required String? selectedCategory,
  int recentLimit = 12,
}) =>
    nativeDb.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: selectedCategory,
      recentLimit: recentLimit,
    );
