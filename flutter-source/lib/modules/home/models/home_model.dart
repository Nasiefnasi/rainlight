import '../../../models/domain.dart';

enum HomeTab {
  dashboard,
  workspace,
  create,
  people,
  profile,
  projects,
  chat,
  files,
  meetings,
}

class HomeDashboardModel {
  final List<(String, int, Kind)> metrics;
  final List<Kind> shortcuts;
  final Entry? featured;
  final List<Entry> schedule;
  const HomeDashboardModel({
    required this.metrics,
    required this.shortcuts,
    required this.featured,
    required this.schedule,
  });
}
