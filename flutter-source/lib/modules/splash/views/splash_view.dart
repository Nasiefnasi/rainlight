import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../controllers/app_controller.dart';
import '../../../views/style.dart';
import '../controllers/splash_controller.dart';
import '../models/splash_model.dart';

class SplashView extends GetView<SplashController> {
  const SplashView({super.key});
  @override
  Widget build(BuildContext context) => Obx(() {
    if (controller.phase.value == SplashPhase.splash) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: navy,
          body: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/brand/logo.png',
                    width: 80,
                    height: 116,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Rainlight Events',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (controller.error.value.isNotEmpty) ...[
                    Text(
                      controller.error.value,
                      style: const TextStyle(color: Colors.white),
                    ),
                    FilledButton(
                      onPressed: controller.start,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: navy,
                      ),
                      child: Text(tr2('Try again', 'حاول مرة أخرى')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }
    final index = controller.index.value, page = welcomePages[index];
    final last = index == welcomePages.length - 1;
    final ar = preferences.arabic.value;
    final ink = last ? navy : Colors.white;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xfff1f5f7),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Image.asset(
                        'assets/brand/logo.png',
                        width: 28,
                        height: 39,
                        fit: BoxFit.contain,
                      ),
                      FilledButton(
                        onPressed: controller.saving.value
                            ? null
                            : () => controller.finish(),
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: navy,
                        ),
                        child: Text(tr2('Skip', 'تخطّ')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    constraints: BoxConstraints(
                      minHeight: (MediaQuery.sizeOf(context).height * .49)
                          .clamp(240.0, 510.0),
                    ),
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: [
                        navy,
                        const Color(0xff244759),
                        const Color(0xffefe2c4),
                      ][index],
                      borderRadius: BorderRadius.circular(22),
                    ),
                    alignment: AlignmentDirectional.centerStart,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            for (var i = 0; i < welcomePages.length; i++)
                              Container(
                                width: 40,
                                height: 4,
                                margin: const EdgeInsetsDirectional.only(
                                  end: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: i == index
                                      ? const Color(0xffdfa94f)
                                      : const Color(0xff8296ac),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          ar ? page.arabicTitle : page.title,
                          style: TextStyle(
                            color: ink,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          ar ? page.arabicDescription : page.description,
                          style: TextStyle(
                            color: ink,
                            fontSize: 17,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: controller.saving.value ? null : controller.next,
                    style: FilledButton.styleFrom(
                      backgroundColor: navy,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      last
                          ? tr2('Create an account', 'إنشاء حساب')
                          : tr2('Next', 'التالي'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: navy,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: controller.saving.value
                        ? null
                        : () => controller.finish(create: false),
                    child: Text(
                      tr2(
                        'Already registered? Sign in',
                        'مسجل بالفعل؟ سجّل الدخول',
                      ),
                    ),
                  ),
                  if (controller.error.value.isNotEmpty)
                    Text(controller.error.value),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  });
}
