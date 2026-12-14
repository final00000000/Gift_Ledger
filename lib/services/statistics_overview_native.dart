import '../models/ledger/statistics_overview.dart';
import 'database_service_native.dart';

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
