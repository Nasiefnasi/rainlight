import '../../../models/domain.dart';
import '../../../models/project_workflow.dart';

enum WorkStage { active, review, pending, complete }

class OperationsOverview {
  final List<Entry> projects;
  final List<Entry> work;
  final Map<String, Role> rolesById;

  OperationsOverview(List<Entry> entries, List<Member> team)
    : projects =
          entries
              .where(
                (e) =>
                    e.kind == Kind.project &&
                    effectiveProjectStatus(e) != 'completed',
              )
              .toList()
            ..sort(newestProjectFirst),
      work = entries
          .where(
            (e) =>
                const {Kind.task, Kind.artwork, Kind.printJob}.contains(e.kind),
          )
          .toList(),
      rolesById = {for (final member in team) member.uid: member.role};

  static WorkStage stage(Entry item) => switch (item.status) {
    'active' => WorkStage.active,
    'review' || 'internalReview' || 'clientReview' => WorkStage.review,
    'completed' || 'approved' || 'delivered' => WorkStage.complete,
    _ => WorkStage.pending,
  };

  List<Entry> inStage(WorkStage value) =>
      work.where((item) => stage(item) == value).toList()
        ..sort((a, b) => b.updated.compareTo(a.updated));

  List<Entry> forDepartment(Role role) => work.where((item) {
    final people = item.assignees.isEmpty ? [item.owner] : item.assignees;
    return people.any((id) => rolesById[id] == role);
  }).toList();
}
