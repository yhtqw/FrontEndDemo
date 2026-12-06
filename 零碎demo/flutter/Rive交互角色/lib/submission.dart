import 'dart:async';

import 'package:flutter/foundation.dart';

enum Phase { idle, submitting, success, failure }

typedef SubmissionSnapshot = ({Phase phase, int? feedbackId, String label});

enum SubmitResult { accepted, rejected }

class Submission extends ChangeNotifier {
  Submission({this.timeout = const Duration(seconds: 2)});

  final Duration timeout;
  static const _idle = (phase: Phase.idle, feedbackId: null, label: '等待提交');

  SubmissionSnapshot _snapshot = _idle;
  SubmissionSnapshot get snapshot => _snapshot;
  int _generation = 0;

  Future<void> submit(Future<SubmitResult> Function() send) async {
    if (snapshot.phase == Phase.submitting) return;

    final id = ++_generation;
    _publish((phase: Phase.submitting, feedbackId: null, label: '正在提交…'));

    late final Phase phase;
    late final String label;
    try {
      final result = await send().timeout(timeout);
      (phase, label) = switch (result) {
        SubmitResult.accepted => (Phase.success, '提交成功'),
        SubmitResult.rejected => (Phase.failure, '提交失败，请重试'),
      };
    } on TimeoutException {
      (phase, label) = (Phase.failure, '提交超时，请重试');
    } on Exception {
      (phase, label) = (Phase.failure, '提交失败，请重试');
    }

    // 页面只接受当前轮的结果。
    if (id != _generation) return;
    _publish((phase: phase, feedbackId: id, label: label));
  }

  void cancel() {
    ++_generation;
    _publish(_idle);
  }

  void _publish(SubmissionSnapshot next) {
    _snapshot = next;
    notifyListeners();
  }

  @override
  void dispose() {
    ++_generation;
    super.dispose();
  }
}
