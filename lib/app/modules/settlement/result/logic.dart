import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:foodorder/app/controllers/machine_info.dart';
import 'package:get/get.dart';
import '../../menuPage/controllers/menu_page_controller.dart';
import '../../../routes/app_pages.dart';
import '../../../services/CustomLogerHandler.dart';
import 'state.dart';

class ResultLogic extends GetxController {
  final ResultState state = ResultState();
  final MachineInfoController machineInfo = Get.find();
  Timer? _timer;
  AudioPlayer? _audioPlayer;

  @override
  void onInit() {
    super.onInit();
    _startCountdown();
  }

  void onReady() {
    super.onReady();
    _checkToCloseLoading();
    //_playSound();
  }

  Future<void> _playSound() async {
    if (isClosed) return;
    try {
      logI('Playing sound...');
      final player = _audioPlayer ??= AudioPlayer();
      await player.play(
        AssetSource('audios/thankyou_voice.m4a'),
        volume: 1.0,
      );
    } catch (e) {
      logW('Result thank-you sound playback failed: $e');
    }
  }

  Future<void> _disposeAudioPlayer() async {
    final player = _audioPlayer;
    _audioPlayer = null;
    if (player == null) return;
    try {
      await player.dispose();
    } catch (e) {
      logW('Result audio player disposal failed: $e');
    }
  }

  void _checkToCloseLoading() async {
    if (EasyLoading.isShow) {
      logI('--Dismissing EasyLoading--');
      try {
        await EasyLoading.dismiss();
      } catch (e) {
        logW('EasyLoading.dismiss error: $e');
      }
    }
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final v = state.secondsLeft.value - 1;
      if (v <= 0) {
        state.secondsLeft.value = 0;
        //state.countdownMessage.value = "ありがとうございました！";
        _cancelTimer();
        if (Get.isOverlaysClosed == false && Get.routing.isBack == false) {
          returnToHome();
        } else {
          if (Get.key.currentState?.canPop() == true) {
            returnToHome();
          }
        }
      } else {
        state.secondsLeft.value = v;
        if (state.secondsLeft.value == 4){
          unawaited(_playSound());
        }
      }
    });
  }

  void manualBack() {
    _cancelTimer();
    if (Get.key.currentState?.canPop() == true) {
      returnToHome();
    } else {
      returnToHome();
    }
  }

  void returnToHome() async {
    logI('---returnToHome--- machineInfo.currentMode = ${machineInfo.currentMode}， is_back_home = ${machineInfo.isBackHome}');
    switch (machineInfo.currentMode) {
      case MachineMode.sell:
      case MachineMode.takeout:
        if (machineInfo.isBackHome) {
          await Get.offNamedUntil(Routes.CHECKOUT_PAGE, (route) => route.settings.name == Routes.TRANSIT_PAGE);
        } else {
          if (Get.isRegistered<MenuPageController>()) {
            Get.find<MenuPageController>().resumeOrderingAfterPayment();
          }
          Get.until((route) => route.settings.name == Routes.MENU_PAGE);
          //await Get.offNamedUntil(Routes.MENU_PAGE, (route) => route.settings.name == Routes.CHECKOUT_PAGE);
        }
        break;
      case MachineMode.scan:
        //await Get.offNamedUntil(Routes.SELFSERVICE_PAGE, (route) => route.isFirst);
        await Get.offNamedUntil(Routes.CHECKOUT_PAGE, (route) => route.settings.name == Routes.TRANSIT_PAGE);
        break;
      case MachineMode.checkout:
        await Get.offNamedUntil(Routes.CHECKOUT_PAGE, (route) => route.settings.name == Routes.TRANSIT_PAGE);
        break;
      case MachineMode.spicyHotPot:
        await Get.offNamedUntil(Routes.CHECKOUT_PAGE, (route) => route.settings.name == Routes.TRANSIT_PAGE);
        break;
    }
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void onClose() {
    _cancelTimer();
    unawaited(_disposeAudioPlayer());
    super.onClose();
  }
}
