import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../models/account_access.dart';
import '../models/outside_phone.dart';
import '../models/entry_model.dart';
import '../models/offline_accounts.dart';

class AccessController extends GetxController {
  final AccountAccessService service;
  final AppController workspace;
  final register = false.obs,
      busy = false.obs,
      error = ''.obs,
      info = ''.obs,
      seconds = 0.obs;
  final step = AccessStep.credentials.obs,
      section = Rxn<Role>(),
      photo = Rxn<Uint8List>();
  final address = ''.obs;
  final codeLength = 6.obs;
  bool get fixedTestCode => codeLength.value == 4;
  ({String identity, String pin})? _guestFixture;
  String username = '', displayName = '', _handle = '', _proof = '';
  String? _customToken;
  late final _phone = OutsidePhone(service);
  String _mobile = '';
  String? _phoneProof;
  bool get outside => section.value == Role.outsideEmployee;
  bool get usesMobile => outside && !workspace.offline;
  OfflineAccount? _localSignIn;
  ({String email, String password})? _localRegistration;
  bool _localCodeVerified = false;
  final useGuestTestPin = false.obs;
  Future<void> startGuestTest(String identity, String pin) => run(() async {
    if (!emulate || !outside) {
      throw const AccessFailure(
        'Choose your assigned section, or contact your administrator.',
      );
    }
    final guest = await service.request('localGuestDetails', {
      'identity': identity.trim(),
      'pin': pin,
    });
    username = guest['username'];
    _mobile = guest['mobile'];
    if (guest['codeLength'] == 4) {
      await service.request('outsideStart', {
        'username': username,
        'mobile': _mobile,
      });
      _guestFixture = (identity: identity.trim(), pin: pin);
      codeLength.value = 4;
      step.value = AccessStep.code;
      return;
    }
    await _sendPhone(resend: false);
  });
  Future<void> startOutside(String name, String mobile) => run(() async {
    username = name.trim();
    _mobile = normalizeMobile(mobile);
    await _sendPhone(resend: false);
  });

  Future<void> _sendPhone({required bool resend}) async {
    await service.request('outsideStart', {
      'username': username,
      'mobile': _mobile,
    });
    _phoneProof = null;
    final instant = await _phone.send(_mobile, resend: resend);
    address.value = _mobile;
    step.value = AccessStep.code;
    _cooldown(60);
    if (instant) await _verifyPhone('');
  }

  Future<void> _verifyPhone(String code) async {
    _phoneProof ??= await _phone.proof(code.trim());
    final result = await service.request('outsideEnter', {
      'username': username,
      'mobile': _mobile,
    }, bearer: _phoneProof);
    _customToken = result['token'];
    _phoneProof = null;
    await _enter();
  }

  Timer? _timer;
  final entry = EntryPage.role.obs;
  AccessController(this.workspace, this.service) {
    register.value = workspace.prefs.getBool(createIntentKey) ?? false;
    final saved = workspace.prefs.getString(lastVerifiedRoleKey);
    final role = Role.values.firstWhereOrNull((v) => v.name == saved);
    if (!register.value && role != null) {
      section.value = role;
      entry.value = EntryPage.form;
    }
  }

  void chooseMode(bool create) {
    reset(create: create);
    entry.value = EntryPage.role;
    section.value = null;
  }

  void chooseRole(Role role) {
    section.value = role;
    entry.value = EntryPage.language;
  }

  Future<void> chooseLanguage(bool arabic) async {
    if (busy.value) return;
    busy.value = true;
    try {
      await preferences.language(arabic);
      entry.value = EntryPage.form;
    } finally {
      busy.value = false;
    }
  }

  void reset({bool? create}) {
    if (busy.value) return;
    _resetAccount();
    if (create != null) register.value = create;
  }

  void _resetAccount() {
    _timer?.cancel();
    seconds.value = 0;
    step.value = AccessStep.credentials;
    photo.value = null;
    _handle = '';
    _proof = '';
    _customToken = null;
    _mobile = '';
    _guestFixture = null;
    _localSignIn = null;
    _localRegistration = null;
    _localCodeVerified = false;
    codeLength.value = 6;
    useGuestTestPin.value = false;
    _phoneProof = null;
    address.value = '';
    username = '';
    displayName = '';
    error.value = '';
    info.value = '';
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy.value) return;
    busy.value = true;
    error.value = '';
    info.value = '';
    try {
      if (!workspace.connected && !workspace.offline) {
        throw const AccessFailure(
          'Account services are unavailable. Start the local Firebase configuration or connect the live project.',
        );
      }
      await action();
    } on OfflineAccountFailure catch (e) {
      error.value = e.message;
    } on AccessFailure catch (e) {
      error.value = e.message;
    } catch (e) {
      error.value = workspace.errorText(e);
    } finally {
      busy.value = false;
    }
  }

  void _cooldown(int count) {
    _timer?.cancel();
    seconds.value = count;
    final end = DateTime.now().add(Duration(seconds: count));
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      seconds.value =
          ((end.difference(DateTime.now()).inMilliseconds + 999) ~/ 1000).clamp(
            0,
            count,
          );
      if (seconds.value == 0) timer.cancel();
    });
  }

  Future<void> start(String identity, String password, String requestedName) =>
      run(() async {
        final role = section.value;
        if (role == null) throw const AccessFailure('Select your section.');
        if (workspace.offline) {
          await _startOffline(
            role,
            identity.trim(),
            password,
            requestedName.trim(),
          );
          return;
        }
        final response = await service.request('begin', {
          'mode': register.value ? 'register' : 'login',
          'identity': identity.trim(),
          'password': password,
          'role': role.name,
          'username': requestedName.trim(),
        });
        _handle = response['handle'];
        codeLength.value = response['codeLength'] == 4 ? 4 : 6;
        address.value = response['email'] as String? ?? '';
        username = requestedName.trim();
        step.value = AccessStep.code;
        _cooldown(response['resendAfter']);
      });

  Future<void> _startOffline(
    Role role,
    String identity,
    String password,
    String requestedName,
  ) async {
    final accounts = workspace.localAccounts!;
    if (register.value && !outside) {
      accounts.validateRegistration(
        username: requestedName,
        email: identity,
        password: password,
      );
      _localRegistration = (email: identity, password: password);
      username = requestedName;
    } else {
      final account = await accounts.signIn(identity, password, role);
      if (account == null) {
        throw const AccessFailure(
          'Check your username or email, password and role.',
        );
      }
      _localSignIn = account;
    }
    codeLength.value = 4;
    step.value = AccessStep.code;
  }

  Future<void> _verifyOffline(String code) async {
    if (code.trim() != localTestCode) {
      throw const AccessFailure('Incorrect verification code.');
    }
    if (_localRegistration != null) {
      _localCodeVerified = true;
      step.value = AccessStep.profile;
      return;
    }
    final account = _localSignIn;
    if (account == null) throw const AccessFailure('Start sign-in again.');
    await workspace.openOfflineSession(account);
    _localSignIn = null;
  }

  Future<void> resend() => run(() async {
    if (outside) {
      await _sendPhone(resend: true);
      return;
    }
    final response = await service.request('resend', {'handle': _handle});
    _cooldown(response['resendAfter']);
    info.value = 'A new code was sent.';
  });

  Future<void> verify(String code) => run(() async {
    if (workspace.offline) {
      await _verifyOffline(code);
      return;
    }
    if (_customToken != null) {
      await _enter();
      return;
    }
    if (outside) {
      final fixture = _guestFixture;
      if (fixture == null) {
        await _verifyPhone(code);
      } else {
        final response = await service.request('localGuestVerify', {
          'identity': fixture.identity,
          'pin': fixture.pin,
          'code': code.trim(),
        });
        _customToken = response['token'];
        _guestFixture = null;
        await _enter();
      }
      return;
    }
    final result = await service.request('verify', {
      'handle': _handle,
      'code': code.trim(),
    });
    _proof = result['proof'];
    username = result['username'];
    displayName = result['displayName'];
    if (result['needsProfile'] == true) {
      step.value = AccessStep.profile;
    } else {
      await _finish();
    }
  });

  Future<void> pick() => run(() async {
    final bytes = await service.choosePhoto();
    if (bytes != null) photo.value = bytes;
  });
  Future<void> finish(String name, String chosenUsername) => run(() async {
    if (_customToken != null) {
      await _enter();
      return;
    }
    if (photo.value == null) {
      throw const AccessFailure('Choose your profile photo.');
    }
    displayName = name.trim();
    username = chosenUsername.trim();
    await _finish();
  });
  Future<void> _finish() async {
    if (workspace.offline) {
      final draft = _localRegistration;
      if (draft == null || !_localCodeVerified) {
        throw const AccessFailure('Start sign-in again.');
      }
      await workspace.localAccounts!.register(
        username: username,
        email: draft.email,
        password: draft.password,
        displayName: displayName,
        role: section.value!,
        photo: photo.value!,
      );
      await _completeRegistration();
      return;
    }
    final response = await service.request('finish', {
      'handle': _handle,
      'proof': _proof,
      'displayName': displayName,
      'username': username,
      if (photo.value != null) 'photo': base64Encode(photo.value!),
    });
    if (register.value) {
      await _completeRegistration();
      return;
    }
    _customToken = response['token'];
    await _enter();
  }

  Future<void> _completeRegistration() async {
    await workspace.prefs.setBool(createIntentKey, false);
    register.value = false;
    _resetAccount();
    info.value = 'Account created. Sign in to continue.';
  }

  Future<void> _enter() async {
    await workspace.openVerifiedSession(_customToken!);
    _customToken = null;
    _proof = '';
    _handle = '';
    _timer?.cancel();
  }

  Future<void> resetPassword(String email) => run(() async {
    if (!GetUtils.isEmail(email.trim())) {
      throw const AccessFailure(
        'Enter your email address to reset your password.',
      );
    }
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
    info.value = emulate
        ? 'Use the password reset link in the local Firebase Auth emulator output.'
        : 'If this email has an account, use the password reset email.';
  });
  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }
}
