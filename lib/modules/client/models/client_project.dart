import '../../../models/project_workflow.dart';
import '../../../models/domain.dart';
import 'client_review.dart';

class ClientProject {
  const ClientProject(this.project, this.records, this.review);

  final Entry project;
  final List<Entry> records;
  final ClientReview? review;

  String get id => project.id;
  bool get completed => effectiveProjectStatus(project) == 'completed';
  String get type => (project.fields['projectType'] ?? '').toString();

  List<Entry> of(Kind kind) =>
      records.where((record) => record.kind == kind).toList()
        ..sort((a, b) => b.updated.compareTo(a.updated));

  List<Entry> get artwork => of(Kind.artwork);
  List<Entry> get files => of(Kind.file);
  List<Entry> get meetings =>
      of(Kind.event)
          .where(
            (entry) =>
                entry.fields['eventType']?.toString().toLowerCase() ==
                'meeting',
          )
          .toList()
        ..sort((a, b) => _schedule(a).compareTo(_schedule(b)));

  static String _schedule(Entry entry) =>
      '${entry.fields['date'] ?? ''}T${entry.fields['time'] ?? ''}';

  List<Entry> get photos => records
      .where(
        (entry) =>
            (entry.kind == Kind.event ||
                entry.kind == Kind.file ||
                entry.kind == Kind.artwork) &&
            (entry.fields['photo'] != null ||
                (entry.fields['contentType']?.toString().startsWith('image/') ??
                    false)),
      )
      .toList();

  Entry get cover => photos.firstOrNull ?? project;
  bool get canApprove =>
      review == null &&
      canClientReviewProject(project) &&
      (artwork.isNotEmpty || files.isNotEmpty) &&
      artwork.every(
        (item) => item.status == 'clientReview' || item.status == 'approved',
      );
}
