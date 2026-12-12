import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/seed.dart';
import '../data/workspace.dart';
import '../firebase_options.dart';
import '../models/domain.dart';
import '../models/project_workflow.dart';
import '../modules/access/models/entry_model.dart';
import '../modules/access/models/offline_accounts.dart';

const emulate = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
Future<bool> startFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (emulate) {
      const override = String.fromEnvironment('EMULATOR_HOST');
      final host = override.isNotEmpty
          ? override
          : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
                ? '10.0.2.2'
                : '127.0.0.1');
      await FirebaseAuth.instance.useAuthEmulator(
        host,
        19099,
        automaticHostMapping: false,
      );
      FirebaseFirestore.instance.useFirestoreEmulator(
        host,
        18080,
        automaticHostMapping: false,
      );
      await FirebaseStorage.instance.useStorageEmulator(
        host,
        19199,
        automaticHostMapping: false,
      );
    }
    return true;
  } catch (e) {
    debugPrint('Rainlight Firebase initialization: ${e.runtimeType}');
    return false;
  }
}

class PreferencesController extends GetxController {
  final SharedPreferences prefs;
  final arabic = false.obs;
  final mode = ThemeMode.system.obs;
  PreferencesController(this.prefs) {
    arabic.value = prefs.getBool('arabic') ?? false;
    mode.value = ThemeMode.values.byName(prefs.getString('theme') ?? 'system');
  }
  Future<void> language(bool ar) async {
    arabic.value = ar;
    await prefs.setBool('arabic', ar);
  }

  Future<void> theme(ThemeMode v) async {
    mode.value = v;
    Get.changeThemeMode(v);
    await prefs.setString('theme', v.name);
  }
}

PreferencesController get preferences => Get.find<PreferencesController>();
String tr2(String en, String ar) => preferences.arabic.value ? ar : en;
String label(Label l) => l.inLanguage(preferences.arabic.value);
String fieldText(Entry e, String k) =>
    (preferences.arabic.value ? e.fields['${k}Ar'] : null)?.toString() ??
    e.fields[k]?.toString() ??
    '';
String titleOf(Entry e) =>
    preferences.arabic.value ? e.fields['titleAr'] ?? e.title : e.title;

class AppController extends GetxController {
  final SharedPreferences prefs;
  final bool connected;
  final OfflineAccounts? localAccounts;
  bool get offline => localAccounts != null;
  late final DemoWorkspace demoStore;
  Workspace? store;
  final me = Rxn<Member>(), records = <Entry>[].obs, team = <Member>[].obs;
  final busy = false.obs, loading = false.obs, problem = ''.obs;
  StreamSubscription<List<Entry>>? _records;
  StreamSubscription<DocumentSnapshot<Data>>? _membership;
  StreamSubscription<List<Member>>? _directory;
  int _generation = 0;
  final accessUntil = Rxn<DateTime>();
  Timer? _expiry;
  AppLifecycleListener? _lifecycle;

  void _checkExpiry() {
    final until = accessUntil.value;
    if (until == null) return;
    _expiry?.cancel();
    final left = until.difference(DateTime.now());
    if (left <= Duration.zero) {
      if (Get.key.currentState != null) Get.until((route) => route.isFirst);
      unawaited(logout());
    } else {
      _expiry = Timer(
        left > const Duration(days: 1) ? const Duration(days: 1) : left,
        _checkExpiry,
      );
    }
  }

  bool get demo {
    final workspace = store;
    return workspace is DemoWorkspace && workspace.seeded;
  }

  AppController(this.prefs, this.connected, {this.localAccounts}) {
    demoStore = DemoWorkspace(prefs);
  }
  final avatar = Rxn<Uint8List>();

  Future<void> discardRestoredSession() async {
    await localAccounts?.signOut();
    if (connected) await FirebaseAuth.instance.signOut();
  }

  Future<void> restore({bool allowDemo = false}) async {
    if (localAccounts case final accounts?) {
      final account = accounts.restore();
      if (account != null) await _openLocalWorkspace(account);
      return;
    }
    final u = connected ? FirebaseAuth.instance.currentUser : null;
    if (u != null) {
      try {
        final claims = (await u.getIdTokenResult()).claims;
        if (claims?['rainlightVerified'] == true) {
          await _cloud(u);
        } else {
          await FirebaseAuth.instance.signOut();
        }
      } on FirebaseAuthException catch (e) {
        if (![
          'user-disabled',
          'user-not-found',
          'invalid-user-token',
          'user-token-expired',
        ].contains(e.code)) {
          rethrow;
        }
        await FirebaseAuth.instance.signOut();
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        await FirebaseAuth.instance.signOut();
      } on StateError {
        await FirebaseAuth.instance.signOut();
      }
      return;
    }
    if (!allowDemo) return;
    final role = prefs.getString('demo.role');
    if (role != null) await explore(Role.values.byName(role));
  }

  Future<void> guard(Future<void> Function() action) async {
    if (busy.value) return;
    busy.value = true;
    problem.value = '';
    try {
      await action();
    } catch (e) {
      problem.value = errorText(e);
    } finally {
      busy.value = false;
    }
  }

  String errorText(Object e) {
    if (e is FirebaseAuthException) {
      if (e.code == 'invalid-email') {
        return tr2(
          'Enter a valid email address.',
          'أدخل بريدًا إلكترونيًا صالحًا.',
        );
      }
      if ([
        'invalid-credential',
        'user-not-found',
        'wrong-password',
        'user-disabled',
      ].contains(e.code)) {
        return tr2(
          'Check your email and password or contact your administrator.',
          'تحقق من البريد وكلمة المرور أو تواصل مع المسؤول.',
        );
      }
    }
    if (e is FirebaseException &&
        ['unavailable', 'network-request-failed'].contains(e.code)) {
      return tr2(
        'Cannot reach Firebase. Check your connection and try again.',
        'تعذر الاتصال بفايربيس. تحقق من الاتصال وحاول مجددًا.',
      );
    }
    return tr2(
      'Could not complete this action. Refresh and check your access.',
      'تعذر إكمال الإجراء. حدّث البيانات وتحقق من صلاحياتك.',
    );
  }

  Future<void> openOfflineSession(OfflineAccount account) async {
    await localAccounts!.remember(account);
    await _rememberRole(account.role);
    await _openLocalWorkspace(account);
  }

  Future<void> _rememberRole(Role role) async {
    await prefs.setString(lastVerifiedRoleKey, role.name);
    await prefs.setBool(createIntentKey, false);
    await prefs.setBool(introSeenKey, true);
  }

  Future<void> _openLocalWorkspace(OfflineAccount account) async {
    final sample = demoTeam[account.role.index];
    final localStore = DemoWorkspace(
      prefs,
      namespace: account.fixture
          ? 'offline.sample'
          : 'offline.account.${account.username}',
      seeded: account.fixture,
    );
    final uid = account.fixture ? sample.uid : 'local_${account.username}';
    final member = Member(
      uid: uid,
      org: account.fixture ? sample.org : localStore.namespace,
      name: localStore.savedName(uid) ?? account.displayName,
      email: account.email,
      role: account.role,
      department: sample.department,
    );
    await _bind(member, localStore);
    avatar.value = account.photo;
  }

  Future<void> openVerifiedSession(String token) async {
    final cred = await FirebaseAuth.instance.signInWithCustomToken(token);
    await _cloud(cred.user!);
  }

  Future<void> _cloud(User user) async {
    final account = await FirebaseFirestore.instance
        .collection('accounts')
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));
    final org = account.data()?['org'];
    final grant = account.data()?['outsideGrant'];
    if (org is! String ||
        (grant == null && account.data()?['hasAvatar'] != true)) {
      await FirebaseAuth.instance.signOut();
      throw StateError('membership');
    }
    final ref = FirebaseFirestore.instance
        .collection('organizations')
        .doc(org)
        .collection('members')
        .doc(user.uid);
    final doc = await ref.get(const GetOptions(source: Source.server));
    if (doc.data()?['active'] != true) {
      await FirebaseAuth.instance.signOut();
      throw StateError('inactive');
    }
    final temporary = doc.data()?['role'] == Role.outsideEmployee.name;
    DateTime? expires;
    Uint8List? photoBytes;
    if (temporary) {
      final claims = (await user.getIdTokenResult()).claims;
      final end = doc.data()?['expiresAt'];
      if (grant is! String ||
          claims?['outsideGrant'] != grant ||
          doc.data()?['outsideGrant'] != grant ||
          end is! Timestamp ||
          !end.toDate().isAfter(DateTime.now())) {
        await FirebaseAuth.instance.signOut();
        throw StateError('Temporary access ended');
      }
      expires = end.toDate();
    } else {
      final portrait = await account.reference
          .collection('private')
          .doc('avatar')
          .get(const GetOptions(source: Source.server));
      final bytes = portrait.data()?['bytes'];
      if (bytes is! Blob) throw StateError('Missing profile photo');
      photoBytes = bytes.bytes;
    }
    await prefs.remove('demo.role');
    final member = Member.from(user.uid, org, doc.data()!);
    await _bind(member, FireWorkspace());
    await _rememberRole(member.role);
    avatar.value = photoBytes;
    if (expires != null) {
      accessUntil.value = expires;
      _lifecycle = AppLifecycleListener(onResume: _checkExpiry);
      _checkExpiry();
    }
    _membership = ref.snapshots().listen(
      (doc) {
        if (doc.data()?['active'] != true ||
            doc.data()?['role'] != me.value?.role.name) {
          _membershipEnded();
        }
      },
      onError: (_) {
        _membershipEnded();
      },
    );
  }

  void _membershipEnded() {
    if (accessUntil.value != null && Get.key.currentState != null) {
      Get.until((route) => route.isFirst);
    }
    unawaited(logout());
  }

  Future<void> explore(Role role) async {
    final m = demoTeam[role.index];
    await _bind(
      Member.from(m.uid, m.org, {
        ...m.json,
        'name': prefs.getString('demo.name.${m.uid}') ?? m.name,
      }),
      demoStore,
    );
    await prefs.setString('demo.role', role.name);
  }

  Future<void> _unbind() async {
    _expiry?.cancel();
    _lifecycle?.dispose();
    _lifecycle = null;
    accessUntil.value = null;
    _generation++;
    await _directory?.cancel();
    _directory = null;
    await _records?.cancel();
    await _membership?.cancel();
    _membership = null;
    _records = null;
    avatar.value = null;
    records.clear();
    team.clear();
    me.value = null;
    store = null;
  }

  Future<void> _bind(Member m, Workspace s) async {
    await _unbind();
    final generation = _generation;
    store = s;
    final directory = await s.team(m);
    if (generation != _generation) return;
    team.assignAll(directory);
    if (s is FireWorkspace && m.role.manages) {
      _directory = s
          .watchDirectory(m)
          .listen(
            (members) {
              if (generation == _generation) team.assignAll(members);
            },
            onError: (Object error) {
              if (generation == _generation) problem.value = errorText(error);
            },
          );
    }
    me.value = m;
    loading.value = true;
    _records = s
        .watch(m)
        .listen(
          (list) {
            if (generation != _generation) return;
            list.sort((a, b) => b.updated.compareTo(a.updated));
            records.assignAll(list);
            loading.value = false;
          },
          onError: (e) {
            if (generation == _generation) {
              problem.value = errorText(e);
              loading.value = false;
            }
          },
        );
  }

  Future<void> logout() async {
    await _unbind();
    await prefs.remove('demo.role');
    await discardRestoredSession();
    problem.value = '';
  }

  Future<void> rename(String name) async {
    final m = me.value!;
    await store!.rename(m, name);
    me.value = Member.from(m.uid, m.org, {...m.json, 'name': name});
  }

  String person(String id) =>
      team.firstWhereOrNull((m) => m.uid == id)?.name ??
      (me.value?.uid == id
          ? me.value!.name
          : tr2('Project member', 'عضو المشروع'));
  List<Entry> of(Kind k) => records.where((e) => e.kind == k).toList();
  Future<String?> _leavePortrait(Uint8List? bytes) async {
    if (bytes == null) return null;
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 80,
        targetHeight: 80,
        allowUpscaling: false,
      );
      try {
        final frame = await codec.getNextFrame();
        try {
          final image = await frame.image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          return image == null
              ? null
              : base64Encode(image.buffer.asUint8List());
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  Future<Entry> create(
    Kind kind,
    String title,
    Data fields,
    String projectId,
    List<String> selected,
  ) async {
    final m = me.value!;
    final destination = store!;
    if (!m.role.creates(kind)) throw StateError('role');
    final p = records.firstWhereOrNull(
      (r) => r.kind == Kind.project && r.id == projectId,
    );
    if (kind == Kind.meetingRequest && (p == null || !p.visible(m))) {
      throw StateError('role');
    }
    final assignees = kind == Kind.leave || kind == Kind.meetingRequest
        ? <String>[]
        : selected.toSet().toList();
    final readers = {m.uid, ...assignees};
    if (p != null) {
      if (!p.readers.toSet().containsAll(selected.where((id) => id != m.uid))) {
        throw StateError('assignment');
      }
      readers.addAll(p.readers);
    }
    final portrait = kind == Kind.leave
        ? await _leavePortrait(avatar.value)
        : null;
    if (store != destination || me.value?.uid != m.uid) {
      throw StateError('role');
    }
    final now = DateTime.now();
    final day = now.toIso8601String().split('T').first;
    final id = kind == Kind.attendance
        ? 'shift-${m.uid}-$day'
        : destination.id();
    final e = Entry(
      id: id,
      kind: kind,
      title: title,
      owner: m.uid,
      projectId: projectId,
      status: modules[kind]!.states.first,
      readers: readers.toList(),
      assignees: assignees,
      fields: {
        ...fields,
        if (kind == Kind.project) 'code': 'RL-$id',
        if (kind == Kind.project) 'workflowVersion': 1,
        'applicantPortrait': ?portrait,
      },
      created: now,
      updated: now,
    );
    await destination.create(m, e);
    return e;
  }

  Future<Entry> updateProjectStage(
    Entry project,
    StageAction action, {
    bool undo = false,
  }) => store!.updateProjectStage(me.value!, project, action, undo: undo);

  Future<void> advance(Entry e, String target, String note) =>
      store!.advance(me.value!, e, target, note);
  Future<void> updatePrintDimensions(
    Entry entry,
    double widthCm,
    double heightCm,
  ) => store!.updatePrintJob(me.value!, entry, {
    'width': widthCm,
    'height': heightCm,
  });
  Future<void> updatePrintCheck(Entry entry, String field, bool checked) =>
      store!.updatePrintJob(me.value!, entry, {field: checked});
  Future<void> respondToMeeting(
    Entry entry,
    String state,
    String note, {
    DateTime? proposedTime,
  }) => store!.respondToMeeting(
    me.value!,
    entry,
    state,
    note,
    proposedTime: proposedTime,
  );

  Future<void> upload(Entry e, Uint8List bytes, String type) =>
      store!.upload(me.value!, e, bytes, type);
  Future<Uint8List?> download(Entry e) => store!.download(me.value!, e);
  @override
  void onClose() {
    _expiry?.cancel();
    _lifecycle?.dispose();
    _records?.cancel();
    _directory?.cancel();
    _membership?.cancel();
    super.onClose();
  }
}

AppController get app => Get.find<AppController>();
