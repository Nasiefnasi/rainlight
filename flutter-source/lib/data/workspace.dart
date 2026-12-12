import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/domain.dart';
import '../models/project_workflow.dart';
import '../modules/meetings/models/meeting_request.dart';
import '../modules/client/models/client_review.dart';
import 'seed.dart';
import 'client_demo.dart';

const maxAttachment = 5 * 1024 * 1024;

abstract class Workspace {
  Stream<List<Entry>> watch(Member me);
  Future<List<Member>> team(Member me);
  Future<void> create(Member me, Entry entry);
  Future<void> advance(Member me, Entry before, String state, String reason);
  Future<void> updatePrintJob(Member me, Entry before, Data changes);
  Future<Entry> updateProjectStage(
    Member me,
    Entry project,
    StageAction action, {
    bool undo = false,
  });
  Future<void> respondToMeeting(
    Member me,
    Entry request,
    String status,
    String note, {
    DateTime? proposedTime,
  });
  Future<void> upload(Member me, Entry entry, Uint8List bytes, String type);
  Future<Uint8List?> download(Member me, Entry entry);
  Future<void> rename(Member me, String name);
  Stream<Map<String, ClientReview>> clientReviews(Member me);
  Future<void> approveClientEvent(
    Member me,
    Entry project,
    List<Entry> artwork,
  );
  Future<void> submitClientFeedback(
    Member me,
    Entry project,
    int stars,
    String notes,
  );
  String id();
}

class DemoWorkspace implements Workspace {
  final SharedPreferences prefs;
  final _changes = StreamController<void>.broadcast();
  final List<Entry> rows;
  final String namespace;
  final bool seeded;
  DemoWorkspace(this.prefs, {this.namespace = 'demo', this.seeded = true})
    : rows = prefs.containsKey('$namespace.records.v1')
          ? (jsonDecode(prefs.getString('$namespace.records.v1')!) as List)
                .map((v) => Entry.from(v['id'], v))
                .toList()
          : seeded
          ? demoRecords()
          : <Entry>[] {
    if (seeded && !rows.any((entry) => entry.id == 'harbour-launch')) {
      rows.addAll(demoClientPortfolio());
    }
    if (seeded && namespace == 'offline.sample') {
      for (final fixture in demoLeaveRequests(DateTime.now())) {
        final index = rows.indexWhere((entry) => entry.id == fixture.id);
        if (index < 0) {
          rows.add(fixture);
        } else if (!rows[index].fields.containsKey('leaveType')) {
          final saved = rows[index];
          rows[index] = Entry.from(saved.id, {
            ...saved.json,
            'fields': {
              ...saved.fields,
              ...fixture.fields,
              'start': saved.fields['start'],
              'due': saved.fields['due'],
            },
          });
        }
      }
    }
    if (seeded &&
        !rows.any(
          (entry) => entry.kind == Kind.project && entry.status == 'completed',
        )) {
      rows.addAll(demoDeliveryRecords(DateTime.now()));
    }
  }

  Future<void> _save() async {
    await prefs.setString(
      '$namespace.records.v1',
      jsonEncode(rows.map((v) => {'id': v.id, ...v.json}).toList()),
    );
    _changes.add(null);
  }

  @override
  String id() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  @override
  Stream<List<Entry>> watch(Member me) async* {
    List<Entry> visible() => rows.where((e) => e.visible(me)).toList();
    yield visible();
    yield* _changes.stream.map((_) => visible());
  }

  @override
  Future<List<Member>> team(Member me) async {
    if (!seeded || me.role == Role.client || me.role == Role.outsideEmployee) {
      return [me];
    }
    return [
      for (final member in demoTeam)
        member.uid == me.uid
            ? me
            : Member.from(member.uid, member.org, {
                ...member.json,
                'name': savedName(member.uid) ?? member.name,
              }),
    ];
  }

  @override
  Future<void> respondToMeeting(
    Member me,
    Entry request,
    String status,
    String note, {
    DateTime? proposedTime,
  }) async {
    final index = rows.indexWhere((row) => row.id == request.id);
    if (index < 0 || rows[index].revision != request.revision) {
      throw StateError('conflict');
    }
    final latest = rows[index];
    final changes = meetingDecision(latest, me, status, note, proposedTime);
    rows[index] = latest.next(status, {
      ...historyChanges(latest, status, note.trim(), me),
      ...changes,
    });
    await _save();
  }

  String _reviewKey(Member me) => 'clientReview.${me.uid}';

  @override
  Stream<Map<String, ClientReview>> clientReviews(Member me) => watch(me).map(
    (entries) => {
      for (final project in entries.where(
        (entry) => entry.kind == Kind.project,
      ))
        if (project.fields[_reviewKey(me)] case final Map review)
          project.id: ClientReview.fromJson(Map<String, dynamic>.from(review)),
    },
  );

  @override
  Future<void> approveClientEvent(
    Member me,
    Entry project,
    List<Entry> artwork,
  ) async {
    final index = rows.indexWhere((entry) => entry.id == project.id);
    if (index < 0) throw StateError('missing');
    final latest = rows[index];
    _checkClientProject(me, latest);
    final key = _reviewKey(me);
    if (latest.fields.containsKey(key)) return;
    if (!canClientReviewProject(latest)) throw StateError('approval');

    final reviewable = rows
        .where(
          (entry) =>
              entry.kind == Kind.artwork &&
              entry.projectId == project.id &&
              entry.visible(me),
        )
        .toList();
    if (reviewable.length != artwork.length ||
        reviewable.any(
          (row) => !artwork.any(
            (entry) => row.id == entry.id && row.revision == entry.revision,
          ),
        )) {
      throw StateError('conflict');
    }
    final decisions = [
      for (final entry in reviewable)
        _clientArtworkDecision(me, project, entry, entry),
    ];
    for (final entry in decisions) {
      rows[rows.indexWhere((row) => row.id == entry.id)] = entry;
    }
    rows[index] = latest.next(latest.status, {
      key: ClientReview(approvedAt: DateTime.now()).json,
      if (!hasStage(latest, StageAction.clientApproval))
        ...stageChanges(StageAction.clientApproval, me),
    });
    await _save();
  }

  @override
  Future<void> submitClientFeedback(
    Member me,
    Entry project,
    int stars,
    String notes,
  ) async {
    final index = rows.indexWhere((entry) => entry.id == project.id);
    if (index < 0) throw StateError('missing');
    final latest = rows[index];
    _checkClientProject(me, latest);
    final key = _reviewKey(me);
    final saved = latest.fields[key];
    if (saved is! Map) throw StateError('approval');
    final current = ClientReview.fromJson(Map<String, dynamic>.from(saved));
    if (current.rating != null) return;
    rows[index] = latest.next(latest.status, {
      key: current.withFeedback(stars, notes).json,
    });
    await _save();
  }

  String? savedName(String uid) => prefs.getString('$namespace.name.$uid');
  @override
  Future<void> create(Member me, Entry entry) async {
    if (!me.role.creates(entry.kind) ||
        entry.owner != me.uid ||
        rows.any((r) => r.id == entry.id)) {
      throw StateError('create');
    }
    if (entry.fields case {'clientContactId': final String clientId}) {
      if (entry.kind != Kind.project ||
          !rows.any(
            (client) =>
                client.id == clientId &&
                client.kind == Kind.clientContact &&
                client.visible(me) &&
                client.title == entry.fields['client'],
          )) {
        throw StateError('create');
      }
    }
    if (entry.kind == Kind.meetingRequest) {
      final date = meetingTime(entry, 'requestedAt');
      final project = rows
          .where((row) => row.id == entry.projectId)
          .firstOrNull;
      if (date == null ||
          !date.isAfter(DateTime.now()) ||
          project == null ||
          project.kind != Kind.project ||
          !project.visible(me) ||
          !entry.readers.toSet().containsAll(project.readers)) {
        throw StateError('create');
      }
    }
    if (entry.fields case {'sourceArtworkId': final String artworkId}) {
      final approved = rows.any(
        (source) =>
            source.id == artworkId &&
            source.kind == Kind.artwork &&
            source.status == 'approved' &&
            source.projectId == entry.projectId &&
            source.visible(me),
      );
      if (!const {Kind.file, Kind.printJob}.contains(entry.kind) || !approved) {
        throw StateError('create');
      }
    }
    rows.insert(0, entry);
    await _save();
  }

  @override
  Future<Entry> updateProjectStage(
    Member me,
    Entry project,
    StageAction action, {
    bool undo = false,
  }) async {
    final i = rows.indexWhere((row) => row.id == project.id);
    if (i < 0) throw StateError('missing');
    final latest = rows[i];
    final updated = changeProjectStage(latest, project, me, action, undo: undo);
    rows[i] = updated;
    await _save();
    return updated;
  }

  @override
  Future<void> updatePrintJob(Member me, Entry before, Data changes) async {
    final index = rows.indexWhere((row) => row.id == before.id);
    if (index < 0) throw StateError('missing');
    rows[index] = _changePrintJob(rows[index], before, me, changes);
    await _save();
  }

  @override
  Future<void> advance(
    Member me,
    Entry before,
    String state,
    String reason,
  ) async {
    final i = rows.indexWhere((e) => e.id == before.id);
    if (i < 0 ||
        rows[i].revision != before.revision ||
        !actionsFor(rows[i], me).contains(state)) {
      throw StateError('conflict');
    }
    rows[i] = before.next(state, historyChanges(before, state, reason, me));
    await _save();
  }

  @override
  Future<void> upload(Member me, Entry e, Uint8List bytes, String type) async {
    if (e.owner != me.uid ||
        bytes.length > maxAttachment ||
        (e.kind == Kind.artwork &&
            type.startsWith('image/') &&
            !me.role.canUploadDesignPhoto)) {
      throw StateError('upload');
    }
    await prefs.setString('$namespace.blob.${e.id}', base64Encode(bytes));
  }

  @override
  Future<Uint8List?> download(Member me, Entry e) async {
    if (!e.visible(me)) throw StateError('access');
    final v = prefs.getString('$namespace.blob.${e.id}');
    return v == null ? null : base64Decode(v);
  }

  @override
  Future<void> rename(Member me, String name) async {
    await prefs.setString('$namespace.name.${me.uid}', name);
  }
}

Entry _changePrintJob(Entry latest, Entry before, Member member, Data changes) {
  if (member.role != Role.admin ||
      latest.kind != Kind.printJob ||
      !latest.visible(member)) {
    throw StateError('access');
  }
  if (latest.revision != before.revision) throw StateError('conflict');
  final validDimensions =
      changes.length == 2 &&
      const ['width', 'height'].every((key) {
        final value = changes[key];
        return value is num &&
            value.isFinite &&
            value > 0 &&
            value <= 1000000000;
      });
  final validCheck =
      changes.length == 1 &&
      const [
        'colourProofVerified',
        'dispatchConfirmed',
      ].contains(changes.keys.single) &&
      changes.values.single is bool;
  if (!validDimensions && !validCheck) {
    throw ArgumentError('print job change');
  }
  return latest.next(latest.status, changes);
}

Data historyChanges(Entry e, String state, String reason, Member me) => {
  'history': [
    ...(e.fields['history'] as List? ?? []),
    {
      'state': state,
      'by': me.uid,
      'at': DateTime.now().toUtc().toIso8601String(),
      'reason': reason,
    },
  ],
};

class FireWorkspace implements Workspace {
  final db = FirebaseFirestore.instance;
  CollectionReference<Data> records(Member me) =>
      db.collection('organizations').doc(me.org).collection('records');
  @override
  String id() => db.collection('ids').doc().id;
  @override
  Stream<List<Entry>> watch(Member me) {
    final kinds = Kind.values.where(me.role.sees);
    late StreamController<List<Entry>> controller;
    final subs = <StreamSubscription<QuerySnapshot<Data>>>[];
    final cache = <Kind, List<Entry>>{};
    controller = StreamController<List<Entry>>(
      onListen: () {
        for (final k in kinds) {
          Query<Data> q = records(me).where('kind', isEqualTo: k.name);
          if ((k == Kind.leave && !me.role.manages) ||
              (k == Kind.meetingRequest && me.role == Role.client)) {
            q = q.where('owner', isEqualTo: me.uid);
          } else if (!me.role.adminAccess &&
              !(k == Kind.leave && me.role.manages) &&
              !(k == Kind.meetingRequest && me.role == Role.hr) &&
              k != Kind.clientContact) {
            q = q.where('readers', arrayContains: me.uid);
          }
          if (me.role == Role.client && k == Kind.artwork) {
            q = q.where(
              'status',
              whereIn: ['clientReview', 'approved', 'revisionRequested'],
            );
          }
          subs.add(
            q.snapshots().listen((snap) {
              cache[k] = snap.docs
                  .map((d) => Entry.from(d.id, d.data()))
                  .toList();
              if (!controller.isClosed) {
                controller.add(cache.values.expand((v) => v).toList());
              }
            }, onError: controller.addError),
          );
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  @override
  Future<List<Member>> team(Member me) async {
    if (me.role == Role.client || me.role == Role.outsideEmployee) return [me];
    return _directory(me, await _members(me).get());
  }

  Query<Data> _members(Member me) => db
      .collection('organizations')
      .doc(me.org)
      .collection('members')
      .where('active', isEqualTo: true);

  List<Member> _directory(Member me, QuerySnapshot<Data> snap) => snap.docs
      .where((doc) {
        final data = doc.data();
        final until = data['expiresAt'];
        return data['role'] != Role.outsideEmployee.name ||
            (until is Timestamp && until.toDate().isAfter(DateTime.now()));
      })
      .map((doc) => Member.from(doc.id, me.org, doc.data()))
      .toList();

  Stream<List<Member>> watchDirectory(Member me) {
    return _members(me).snapshots().map((snap) => _directory(me, snap));
  }

  @override
  Future<void> create(Member me, Entry entry) async {
    final ref = records(me).doc(entry.id);
    // Rules permit create only. A duplicate attendance record cannot overwrite a shift.
    await ref.set(entry.json);
  }

  @override
  Future<Entry> updateProjectStage(
    Member me,
    Entry project,
    StageAction action, {
    bool undo = false,
  }) async {
    final ref = records(me).doc(project.id);
    return db.runTransaction((transaction) async {
      final data = (await transaction.get(ref)).data();
      if (data == null) throw StateError('missing');
      final latest = Entry.from(project.id, data);
      final updated = changeProjectStage(
        latest,
        project,
        me,
        action,
        undo: undo,
      );
      transaction.update(ref, updated.json);
      return updated;
    });
  }

  @override
  Future<void> advance(
    Member me,
    Entry before,
    String state,
    String reason,
  ) async {
    final ref = records(me).doc(before.id);
    await db.runTransaction((t) async {
      final d = (await t.get(ref)).data();
      if (d == null) throw StateError('missing');
      final latest = Entry.from(before.id, d);
      if (latest.revision != before.revision ||
          !actionsFor(latest, me).contains(state)) {
        throw StateError('conflict');
      }
      t.update(
        ref,
        latest.next(state, historyChanges(latest, state, reason, me)).json,
      );
    });
  }

  @override
  Future<void> updatePrintJob(Member me, Entry before, Data changes) async {
    final ref = records(me).doc(before.id);
    await db.runTransaction((transaction) async {
      final data = (await transaction.get(ref)).data();
      if (data == null) throw StateError('missing');
      final latest = Entry.from(before.id, data);
      final updated = _changePrintJob(latest, before, me, changes);
      transaction.update(ref, updated.json);
    });
  }

  CollectionReference<Data> _clientReviews(Member me) => db
      .collection('organizations')
      .doc(me.org)
      .collection('members')
      .doc(me.uid)
      .collection('clientEventReviews');

  @override
  Stream<Map<String, ClientReview>> clientReviews(Member me) =>
      _clientReviews(me).snapshots().map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            doc.id: ClientReview.fromJson(doc.data()),
        },
      );

  @override
  Future<void> approveClientEvent(
    Member me,
    Entry project,
    List<Entry> artwork,
  ) async {
    _checkClientProject(me, project);
    final reviewRef = _clientReviews(me).doc(project.id);
    final projectRef = records(me).doc(project.id);
    await db.runTransaction((transaction) async {
      if ((await transaction.get(reviewRef)).exists) return;
      final projectData = (await transaction.get(projectRef)).data();
      if (projectData == null) throw StateError('missing');
      final latestProject = Entry.from(project.id, projectData);
      _checkClientProject(me, latestProject);

      if (!canClientReviewProject(latestProject)) throw StateError('approval');
      final decisions = <Entry>[];
      for (final entry in artwork) {
        final current = (await transaction.get(
          records(me).doc(entry.id),
        )).data();
        if (current == null) throw StateError('conflict');
        decisions.add(
          _clientArtworkDecision(
            me,
            project,
            entry,
            Entry.from(entry.id, current),
          ),
        );
      }
      for (final decision in decisions) {
        if (artwork.any(
          (entry) =>
              entry.id == decision.id && entry.revision != decision.revision,
        )) {
          transaction.update(records(me).doc(decision.id), decision.json);
        }
      }
      transaction.set(reviewRef, ClientReview(approvedAt: DateTime.now()).json);
      if (!hasStage(latestProject, StageAction.clientApproval)) {
        transaction.update(
          projectRef,
          latestProject
              .next(
                latestProject.status,
                stageChanges(StageAction.clientApproval, me),
              )
              .json,
        );
      }
    });
  }

  @override
  Future<void> submitClientFeedback(
    Member me,
    Entry project,
    int stars,
    String notes,
  ) async {
    _checkClientProject(me, project);
    final ref = _clientReviews(me).doc(project.id);
    await db.runTransaction((transaction) async {
      final data = (await transaction.get(ref)).data();
      if (data == null) throw StateError('approval');
      final review = ClientReview.fromJson(data);
      if (review.rating != null) return;
      transaction.update(ref, review.withFeedback(stars, notes).json);
    });
  }

  @override
  Future<void> respondToMeeting(
    Member me,
    Entry request,
    String status,
    String note, {
    DateTime? proposedTime,
  }) async {
    final ref = records(me).doc(request.id);
    await db.runTransaction((transaction) async {
      final data = (await transaction.get(ref)).data();
      if (data == null) throw StateError('missing');
      final latest = Entry.from(request.id, data);
      if (latest.revision != request.revision) throw StateError('conflict');
      final changes = meetingDecision(latest, me, status, note, proposedTime);
      transaction.update(
        ref,
        latest.next(status, {
          ...historyChanges(latest, status, note.trim(), me),
          ...changes,
        }).json,
      );
    });
  }

  Reference blob(Member m, Entry e) => FirebaseStorage.instance.ref(
    'organizations/${m.org}/records/${e.id}/attachment',
  );
  @override
  Future<void> upload(
    Member me,
    Entry entry,
    Uint8List bytes,
    String type,
  ) async {
    if (entry.kind == Kind.artwork &&
        type.startsWith('image/') &&
        !me.role.canUploadDesignPhoto) {
      throw StateError('upload');
    }
    await blob(me, entry).putData(bytes, SettableMetadata(contentType: type));
  }

  @override
  Future<Uint8List?> download(Member me, Entry entry) =>
      blob(me, entry).getData(maxAttachment);
  @override
  Future<void> rename(Member me, String name) => db
      .collection('organizations')
      .doc(me.org)
      .collection('members')
      .doc(me.uid)
      .update({'name': name});
}

void _checkClientProject(Member member, Entry project) {
  if (member.role != Role.client ||
      project.kind != Kind.project ||
      !project.visible(member)) {
    throw StateError('role');
  }
}

Entry _clientArtworkDecision(
  Member member,
  Entry project,
  Entry before,
  Entry latest,
) {
  if (latest.kind != Kind.artwork ||
      latest.projectId != project.id ||
      latest.revision != before.revision ||
      !latest.visible(member)) {
    throw StateError('conflict');
  }
  if (latest.status == 'approved') return latest;
  if (!actionsFor(latest, member).contains('approved')) {
    throw StateError('conflict');
  }
  return latest.next(
    'approved',
    historyChanges(latest, 'approved', 'Event approved', member),
  );
}
