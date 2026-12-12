import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/domain.dart';
import 'entry_model.dart';

class OfflineAccount {
  final String username;
  final String email;
  final String displayName;
  final Role role;
  final Uint8List? photo;
  final bool fixture;

  const OfflineAccount._({
    required this.username,
    required this.email,
    required this.displayName,
    required this.role,
    this.photo,
    this.fixture = false,
  });
}

class OfflineAccountFailure implements Exception {
  final String message;
  const OfflineAccountFailure(this.message);
}

class OfflineAccounts {
  static const _accountsKey = 'access.offline.accounts.v1';
  static const _sessionKey = 'access.offline.session.v1';
  static final _usernamePattern = RegExp(r'^[a-z0-9][a-z0-9_.-]{2,31}$');
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  final SharedPreferences _prefs;

  OfflineAccounts(this._prefs);

  static String _normalize(String value) => value.trim().toLowerCase();

  static bool _isFixtureIdentity(String value) =>
      value == localTestUsername || value == localTestEmail;

  OfflineAccount _fixture(Role role) => OfflineAccount._(
    username: localTestUsername,
    email: localTestEmail,
    displayName: role == Role.superAdmin ? 'Mr. Khalid' : localTestUsername,
    role: role,
    fixture: true,
  );

  List<Map<String, dynamic>> _records() {
    final data = _prefs.getString(_accountsKey);
    if (data == null) return [];
    return (jsonDecode(data) as List).cast<Map<String, dynamic>>();
  }

  OfflineAccount _account(Map<String, dynamic> record) => OfflineAccount._(
    username: record['username'] as String,
    email: record['email'] as String,
    displayName: record['displayName'] as String,
    role: Role.values.byName(record['role'] as String),
    photo: base64Decode(record['photo'] as String),
  );

  void validateRegistration({
    required String username,
    required String email,
    required String password,
  }) {
    final normalizedUsername = _normalize(username);
    final normalizedEmail = _normalize(email);
    if (!_usernamePattern.hasMatch(normalizedUsername) ||
        normalizedEmail.length > 254 ||
        !_emailPattern.hasMatch(normalizedEmail) ||
        password.length < 8 ||
        password.length > 256) {
      throw const OfflineAccountFailure(
        'Enter a valid email, a 3–32 character username and a password of 8–256 characters.',
      );
    }
    if (_isFixtureIdentity(normalizedUsername) ||
        _isFixtureIdentity(normalizedEmail)) {
      throw const OfflineAccountFailure(
        'This test account is ready. Choose Sign in.',
      );
    }
    _checkAvailability(_records(), normalizedUsername, normalizedEmail);
  }

  void _checkAvailability(
    List<Map<String, dynamic>> records,
    String username,
    String email,
  ) {
    if (records.any((record) => record['email'] == email)) {
      throw const OfflineAccountFailure(
        'Your account already exists. Choose Sign in.',
      );
    }
    if (records.any((record) => record['username'] == username)) {
      throw const OfflineAccountFailure(
        'This username is already in use. Sign in or choose another.',
      );
    }
  }

  Future<OfflineAccount> register({
    required String username,
    required String email,
    required String password,
    required String displayName,
    required Role role,
    required Uint8List photo,
  }) async {
    validateRegistration(username: username, email: email, password: password);
    final name = displayName.trim();
    if (name.isEmpty || name.length > 80 || photo.isEmpty) {
      throw const OfflineAccountFailure('Add your name and profile photo.');
    }
    if (photo.length > 1024 * 1024) {
      throw const OfflineAccountFailure('Choose a smaller profile photo.');
    }
    final normalizedUsername = _normalize(username);
    final normalizedEmail = _normalize(email);
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final passwordHash = await compute(_hashPassword, (
      password: password,
      salt: salt,
    ));
    final records = _records();
    _checkAvailability(records, normalizedUsername, normalizedEmail);
    final account = <String, dynamic>{
      'username': normalizedUsername,
      'email': normalizedEmail,
      'displayName': name,
      'role': role.name,
      'photo': base64Encode(photo),
      'salt': base64Encode(salt),
      'passwordHash': base64Encode(passwordHash),
    };
    await _store(_accountsKey, [...records, account]);
    return _account(account);
  }

  Future<OfflineAccount?> signIn(
    String identity,
    String password,
    Role role,
  ) async {
    final key = _normalize(identity);
    if (_isFixtureIdentity(key)) {
      return password == localTestPassword ? _fixture(role) : null;
    }
    if (password.isEmpty || password.length > 256 || key.length > 254) {
      return null;
    }
    for (final record in _records()) {
      if (record['username'] != key && record['email'] != key) continue;
      if (record['role'] != role.name) return null;
      final computedHash = await compute(_hashPassword, (
        password: password,
        salt: base64Decode(record['salt'] as String),
      ));
      return _matches(
            computedHash,
            base64Decode(record['passwordHash'] as String),
          )
          ? _account(record)
          : null;
    }
    return null;
  }

  OfflineAccount? restore() {
    final data = _prefs.getString(_sessionKey);
    if (data == null) return null;
    try {
      final session = jsonDecode(data) as Map<String, dynamic>;
      final email = session['email'];
      final name = session['role'];
      for (final role in Role.values) {
        if (role.name != name) continue;
        if (email == localTestEmail) return _fixture(role);
        for (final record in _records()) {
          if (record['role'] == name && record['email'] == email) {
            return _account(record);
          }
        }
        break;
      }
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    return null;
  }

  Future<void> remember(OfflineAccount account) =>
      _store(_sessionKey, {'email': account.email, 'role': account.role.name});

  Future<void> signOut() async {
    if (!await _prefs.remove(_sessionKey)) {
      throw const OfflineAccountFailure('Could not clear the local session.');
    }
  }

  Future<void> _store(String key, Object value) async {
    if (!await _prefs.setString(key, jsonEncode(value))) {
      throw const OfflineAccountFailure('Could not save the local account.');
    }
  }
}

const _iterations = 120000;

// PBKDF2-HMAC-SHA256 with one 32-byte block.
List<int> _hashPassword(({String password, List<int> salt}) data) {
  final hmac = Hmac(sha256, utf8.encode(data.password));
  var block = hmac.convert([...data.salt, 0, 0, 0, 1]).bytes;
  final result = Uint8List.fromList(block);
  for (var iteration = 1; iteration < _iterations; iteration++) {
    block = hmac.convert(block).bytes;
    for (var offset = 0; offset < result.length; offset++) {
      result[offset] ^= block[offset];
    }
  }
  return result;
}

bool _matches(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var offset = 0; offset < a.length; offset++) {
    difference |= a[offset] ^ b[offset];
  }
  return difference == 0;
}
