import 'dart:async';

import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../models/client_project.dart';
import '../models/client_review.dart';

enum ClientTab { home, projects, files, meetings }

class ClientController extends GetxController {
  ClientController(this.workspace, this.member);

  final AppController workspace;
  final Member member;
  final tab = ClientTab.home.obs;
  final selectedProjectId = ''.obs;
  final reviews = <String, ClientReview>{}.obs;
  final reviewReady = false.obs;
  final reviewError = ''.obs;
  final busy = false.obs;
  StreamSubscription<Map<String, ClientReview>>? _subscription;

  @override
  void onInit() {
    super.onInit();
    loadReviews();
  }

  Future<void> loadReviews() async {
    reviewError.value = '';
    await _subscription?.cancel();
    if (isClosed) return;
    _subscription = workspace.store!
        .clientReviews(member)
        .listen(
          (data) {
            reviews.assignAll(data);
            reviewReady.value = true;
          },
          onError: (Object error) {
            reviewReady.value = false;
            reviewError.value = workspace.errorText(error);
          },
        );
  }

  @override
  void onClose() {
    unawaited(_subscription?.cancel());
    super.onClose();
  }

  List<ClientProject> get projects {
    final rows = workspace.records.toList();
    return [
      for (final project in rows.where((entry) => entry.kind == Kind.project))
        ClientProject(
          project,
          rows.where((entry) => entry.projectId == project.id).toList(),
          reviews[project.id],
        ),
    ]..sort(
      (a, b) => a.completed == b.completed
          ? b.project.updated.compareTo(a.project.updated)
          : a.completed
          ? 1
          : -1,
    );
  }

  ClientProject? get selection =>
      projects.firstWhereOrNull((p) => p.id == selectedProjectId.value) ??
      projects.firstOrNull;

  void select(
    ClientProject project, [
    ClientTab destination = ClientTab.projects,
  ]) {
    selectedProjectId.value = project.id;
    tab.value = destination;
  }

  Future<bool> approve(ClientProject project) async {
    if (!reviewReady.value || !project.canApprove || busy.value) return false;
    busy.value = true;
    try {
      await workspace.store!.approveClientEvent(
        member,
        project.project,
        project.artwork,
      );
      return true;
    } finally {
      busy.value = false;
    }
  }

  Future<bool> saveFeedback(
    ClientProject project,
    int stars,
    String comment,
  ) async {
    if (busy.value || !reviewReady.value || stars < 1 || stars > 5) {
      return false;
    }
    busy.value = true;
    try {
      await workspace.store!.submitClientFeedback(
        member,
        project.project,
        stars,
        comment,
      );
      return true;
    } finally {
      busy.value = false;
    }
  }
}
