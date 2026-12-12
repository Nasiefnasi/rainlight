import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/domain.dart';
import '../models/pavilion_delivery.dart';
import '../../../controllers/app_controller.dart';

class PavilionController extends GetxController {
  static const storageKey = 'demo.afterlight.pavilion.v1';
  final SharedPreferences prefs;
  final Rx<DeliveryCheckpoint> current;
  final saving = false.obs;

  PavilionController(this.prefs)
    : current =
          (DeliveryCheckpoint.parse(prefs.getString(storageKey)) ??
                  DeliveryCheckpoint.assigned)
              .obs;

  static PavilionController get instance =>
      Get.isRegistered<PavilionController>()
      ? Get.find<PavilionController>()
      : Get.put(PavilionController(preferences.prefs), permanent: true);

  Future<bool> advance(String from, String to, Role? viewer) async {
    final next = DeliveryCheckpoint.parse(to);
    if (saving.value ||
        next == null ||
        !current.value.permits(from, to, viewer)) {
      return false;
    }
    return _save(next);
  }

  Future<bool> replay() async {
    if (saving.value || current.value.phase != DeliveryPhase.complete) {
      return false;
    }
    return _save(DeliveryCheckpoint.assigned);
  }

  Future<bool> _save(DeliveryCheckpoint value) async {
    saving.value = true;
    try {
      if (!await prefs.setString(storageKey, value.key)) {
        throw StateError('Unable to save the delivery checkpoint.');
      }
      current.value = value;
      return true;
    } finally {
      saving.value = false;
    }
  }
}
