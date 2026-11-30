import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/models/transaction_model.dart';
import '../../main/main_screen.dart';
import '../../transactions/providers/transaction_provider.dart';

enum OnboardingStage {
  idle,
  welcome,
  tutorial,
  initialBalance,
}

class TutorialKeys {
  final GlobalKey dashboardSummaryKey = GlobalKey(debugLabel: 'tut_dash_summary');
  final GlobalKey wishlistShortcutKey = GlobalKey(debugLabel: 'tut_wishlist');
  final GlobalKey notificationBellKey = GlobalKey(debugLabel: 'tut_bell');
  final GlobalKey smartInputKey = GlobalKey(debugLabel: 'tut_smart_input');
  final GlobalKey navDashboardKey = GlobalKey(debugLabel: 'tut_nav_dash');
  final GlobalKey navTransactionsKey = GlobalKey(debugLabel: 'tut_nav_tx');
  final GlobalKey navMentorKey = GlobalKey(debugLabel: 'tut_nav_mentor');
  final GlobalKey navReportsKey = GlobalKey(debugLabel: 'tut_nav_reports');
  final GlobalKey navSettingsKey = GlobalKey(debugLabel: 'tut_nav_settings');
}

final tutorialKeysProvider = Provider<TutorialKeys>((ref) => TutorialKeys());

class TutorialStepItem {
  final String title;
  final String description;
  final int tabIndex;
  final GlobalKey Function(TutorialKeys keys) targetKeyBuilder;

  const TutorialStepItem({
    required this.title,
    required this.description,
    required this.tabIndex,
    required this.targetKeyBuilder,
  });
}

class OnboardingState {
  final OnboardingStage stage;
  final int stepIndex;
  final bool isReplay;
  final String? userId;
  final String userName;

  const OnboardingState({
    this.stage = OnboardingStage.idle,
    this.stepIndex = 0,
    this.isReplay = false,
    this.userId,
    this.userName = 'Pengguna SmartFi',
  });

  OnboardingState copyWith({
    OnboardingStage? stage,
    int? stepIndex,
    bool? isReplay,
    String? userId,
    String? userName,
  }) {
    return OnboardingState(
      stage: stage ?? this.stage,
      stepIndex: stepIndex ?? this.stepIndex,
      isReplay: isReplay ?? this.isReplay,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
    );
  }
}

class OnboardingNotifier extends StateNotifier<OnboardingState> {
  final Ref _ref;
  String? _checkedUserId;
  bool _isChecking = false;

  OnboardingNotifier(this._ref) : super(const OnboardingState());

  static const List<TutorialStepItem> tutorialSteps = [
    TutorialStepItem(
      title: 'Ringkasan Keuangan (Beranda)',
      description:
          'Pantau saldo aktif, pemasukan, dan pengeluaran bulan ini secara langsung dari halaman Beranda.',
      tabIndex: 0,
      targetKeyBuilder: _getDashboardSummaryKey,
    ),
    TutorialStepItem(
      title: 'Pintasan Wishlist Saving',
      description:
          'Ketuk ikon celengan ini kapan saja untuk membuka target tabungan berbasis Folder & daftar Item beserta harganya.',
      tabIndex: 0,
      targetKeyBuilder: _getWishlistKey,
    ),
    TutorialStepItem(
      title: 'Pusat Notifikasi & Pengingat',
      description:
          'Lonceng ini memberi tahu tagihan rutin jatuh tempo, saldo menipis, serta lonjakan pengeluaran harian.',
      tabIndex: 0,
      targetKeyBuilder: _getBellKey,
    ),
    TutorialStepItem(
      title: 'Catat Cerdas AI & Suara',
      description:
          'Ketik transaksi secara alami (mis. "Makan siang 25 ribu") atau ketuk ikon mikrofon untuk mencatat lewat suara.',
      tabIndex: 1,
      targetKeyBuilder: _getSmartInputKey,
    ),
    TutorialStepItem(
      title: 'Mentor Keuangan AI',
      description:
          'Buka tab Mentor AI untuk berdiskusi, mengevaluasi kebiasaan belanja, dan meminta saran hemat pribadi.',
      tabIndex: 2,
      targetKeyBuilder: _getMentorNavKey,
    ),
    TutorialStepItem(
      title: 'Laporan & Ekspor PDF/CSV',
      description:
          'Di tab Laporan Anda dapat menyaring riwayat transaksi berdasarkan tanggal lalu mengekspornya ke PDF atau CSV.',
      tabIndex: 3,
      targetKeyBuilder: _getReportsNavKey,
    ),
    TutorialStepItem(
      title: 'Pengaturan, Keamanan & Rutin',
      description:
          'Ketuk kartu di tab Pengaturan untuk mengatur tema gelap/terang, PIN 6 angka & sidik jari, jadwal rutin, dan update app.',
      tabIndex: 4,
      targetKeyBuilder: _getSettingsNavKey,
    ),
  ];

  static GlobalKey _getDashboardSummaryKey(TutorialKeys k) => k.dashboardSummaryKey;
  static GlobalKey _getWishlistKey(TutorialKeys k) => k.wishlistShortcutKey;
  static GlobalKey _getBellKey(TutorialKeys k) => k.notificationBellKey;
  static GlobalKey _getSmartInputKey(TutorialKeys k) => k.smartInputKey;
  static GlobalKey _getMentorNavKey(TutorialKeys k) => k.navMentorKey;
  static GlobalKey _getReportsNavKey(TutorialKeys k) => k.navReportsKey;
  static GlobalKey _getSettingsNavKey(TutorialKeys k) => k.navSettingsKey;

  static String tutorialKey(String uid) => 'smartfi_tutorial_completed_$uid';
  static String balanceKey(String uid) => 'smartfi_onboarding_completed_$uid';

  /// Memeriksa apakah pengguna baru pertama kali login (0 transaksi & belum menyelesaikan tutorial).
  Future<void> maybeStartForNewAccount({
    required String uid,
    required String userName,
    required List<TransactionModel> transactions,
  }) async {
    if (_checkedUserId == uid || _isChecking) return;
    _isChecking = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      var tutorialDone = prefs.getBool(tutorialKey(uid)) ?? false;
      final balanceDone = prefs.getBool(balanceKey(uid)) ?? false;

      if (!tutorialDone &&
          Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser?.uid == uid) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .get()
              .timeout(const Duration(seconds: 2));
          if (doc.data()?['hasCompletedTutorial'] == true) {
            tutorialDone = true;
            await prefs.setBool(tutorialKey(uid), true);
          }
        } catch (_) {}
      }

      _checkedUserId = uid;
      if (!mounted) return;

      if (transactions.isEmpty && !tutorialDone && !balanceDone) {
        state = OnboardingState(
          stage: OnboardingStage.welcome,
          stepIndex: 0,
          isReplay: false,
          userId: uid,
          userName: userName.trim().isNotEmpty ? userName.trim() : 'Pengguna SmartFi',
        );
      } else if (transactions.isEmpty && tutorialDone && !balanceDone) {
        state = OnboardingState(
          stage: OnboardingStage.initialBalance,
          stepIndex: 0,
          isReplay: false,
          userId: uid,
          userName: userName.trim().isNotEmpty ? userName.trim() : 'Pengguna SmartFi',
        );
      }
    } finally {
      _isChecking = false;
    }
  }

  void startTutorial() {
    _ref.read(mainTabIndexProvider.notifier).state = tutorialSteps.first.tabIndex;
    state = state.copyWith(
      stage: OnboardingStage.tutorial,
      stepIndex: 0,
    );
  }

  void nextStep() {
    final nextIdx = state.stepIndex + 1;
    if (nextIdx >= tutorialSteps.length) {
      finishTutorial();
      return;
    }
    _ref.read(mainTabIndexProvider.notifier).state = tutorialSteps[nextIdx].tabIndex;
    state = state.copyWith(stepIndex: nextIdx);
  }

  void previousStep() {
    if (state.stepIndex <= 0) return;
    final prevIdx = state.stepIndex - 1;
    _ref.read(mainTabIndexProvider.notifier).state = tutorialSteps[prevIdx].tabIndex;
    state = state.copyWith(stepIndex: prevIdx);
  }

  Future<void> finishTutorial() async {
    await _markTutorialDoneAndProceed();
  }

  Future<void> skipOnboarding() async {
    await _markTutorialDoneAndProceed();
  }

  Future<void> _markTutorialDoneAndProceed() async {
    final uid = state.userId;
    final isReplay = state.isReplay;

    _ref.read(mainTabIndexProvider.notifier).state = 0;

    if (uid != null && uid.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(tutorialKey(uid), true);

        if (Firebase.apps.isNotEmpty &&
            FirebaseAuth.instance.currentUser?.uid == uid) {
          unawaited(
            FirebaseFirestore.instance
                .collection('users')
                .doc(uid)
                .set({'hasCompletedTutorial': true}, SetOptions(merge: true))
                .timeout(const Duration(milliseconds: 900))
                .catchError((_) {}),
          );
        }

        final balanceDone = prefs.getBool(balanceKey(uid)) ?? false;
        final txs =
            _ref.read(transactionsProvider).asData?.value ?? const <TransactionModel>[];

        if (!isReplay && !balanceDone && txs.isEmpty && mounted) {
          state = state.copyWith(
            stage: OnboardingStage.initialBalance,
            stepIndex: 0,
          );
          return;
        }
      } catch (_) {}
    }

    if (mounted) {
      state = state.copyWith(
        stage: OnboardingStage.idle,
        stepIndex: 0,
        isReplay: false,
      );
    }
  }

  void completeInitialBalance() {
    if (!mounted) return;
    state = state.copyWith(
      stage: OnboardingStage.idle,
      stepIndex: 0,
      isReplay: false,
    );
  }

  void replayTutorial({required String? uid, required String userName}) {
    _ref.read(mainTabIndexProvider.notifier).state = 0;
    state = OnboardingState(
      stage: OnboardingStage.welcome,
      stepIndex: 0,
      isReplay: true,
      userId: uid,
      userName: userName.trim().isNotEmpty ? userName.trim() : 'Pengguna SmartFi',
    );
  }

  void resetSessionCache() {
    _checkedUserId = null;
    state = const OnboardingState();
  }
}

final onboardingProvider =
    StateNotifierProvider<OnboardingNotifier, OnboardingState>((ref) {
  return OnboardingNotifier(ref);
});
