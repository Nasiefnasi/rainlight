import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../controllers/app_controller.dart';
import 'account_access.dart';

class OutsidePhone {
  final AccountAccessService service;
  OutsidePhone(this.service);

  String _session = '';
  int? _resendToken;
  PhoneAuthCredential? _automatic;
  ConfirmationResult? _web;

  Future<Map<String, dynamic>> _local(
    String method,
    Map<String, String> body,
  ) async {
    final uri = Uri.http(
      '${service.endpoint.host}:19099',
      '/identitytoolkit.googleapis.com/v1/accounts:$method',
      {'key': 'development-api-key'},
    );
    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw const AccessFailure(
        'Check the mobile number or SMS code and try again.',
      );
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<bool> send(String phone, {bool resend = false}) async {
    _automatic = null;
    if (emulate) {
      final response = await _local('sendVerificationCode', {
        'phoneNumber': phone,
      });
      _session = response['sessionInfo'] as String;
      return false;
    }
    if (kIsWeb) {
      _web = await FirebaseAuth.instance.signInWithPhoneNumber(phone);
      return false;
    }
    final result = Completer<bool>();
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      forceResendingToken: resend ? _resendToken : null,
      verificationCompleted: (credential) {
        if (!result.isCompleted) {
          _automatic = credential;
          result.complete(true);
        }
      },
      verificationFailed: (error) {
        if (!result.isCompleted) result.completeError(error);
      },
      codeSent: (session, token) {
        _session = session;
        _resendToken = token;
        if (!result.isCompleted) result.complete(false);
      },
      codeAutoRetrievalTimeout: (session) {
        _session = session;
        if (!result.isCompleted) result.complete(false);
      },
    );
    return result.future.timeout(const Duration(seconds: 90));
  }

  Future<String> proof(String code) async {
    if (emulate) {
      final result = await _local('signInWithPhoneNumber', {
        'sessionInfo': _session,
        'code': code,
      });
      return result['idToken'] as String;
    }
    final auth = FirebaseAuth.instance;
    final signed = kIsWeb
        ? await _web!.confirm(code)
        : await auth.signInWithCredential(
            _automatic ??
                PhoneAuthProvider.credential(
                  verificationId: _session,
                  smsCode: code,
                ),
          );
    try {
      return (await signed.user!.getIdToken())!;
    } finally {
      await auth.signOut();
    }
  }
}
