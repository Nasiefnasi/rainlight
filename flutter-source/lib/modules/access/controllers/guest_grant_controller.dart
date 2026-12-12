import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../../controllers/app_controller.dart';
import '../models/account_access.dart';

class GuestGrantController extends GetxController {
  final service = AccountAccessService();
  final busy = false.obs;
  final error = ''.obs;
  final expires = Rxn<DateTime>();
  Future<void> grant(String username, String mobile, int minutes) async {
    if (busy.value) return;
    busy.value = true;
    error.value = '';
    expires.value = null;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final result = await service.request('outsideGrant', {
        'username': username.trim(),
        'mobile': mobile.trim(),
        'minutes': minutes,
      }, bearer: token);
      expires.value = DateTime.parse(result['expiresAt']).toLocal();
    } on AccessFailure catch (e) {
      error.value = e.message;
    } catch (e) {
      error.value = app.errorText(e);
    } finally {
      busy.value = false;
    }
  }
}
