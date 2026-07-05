// lib/screens/exam/exam_screen.dart
//
// Security contract:
//   â€¢ App moves to background (paused/inactive/hidden) â†’ IMMEDIATE auto-submit
//   â€¢ Timer expires                                    â†’ auto-submit
//   â€¢ Back button pressed                              â†’ "Leave & Submit" dialog
//   â€¢ Every 20 s                                       â†’ autosave to exam_sessions table
//   â€¢ On submit                                        â†’ saves results + student_answers + notification
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/app_limits.dart';

import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';
import '../../config/app_config.dart';
import '../../utils/time_utils.dart';
import '../../utils/snack_utils.dart';
import '../student/result_detail_screen.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_jailbreak_detection/flutter_jailbreak_detection.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';

import 'package:kiosk_mode/kiosk_mode.dart';

import '../../widgets/exam/exam_top_bar.dart';
import '../../widgets/exam/exam_bottom_nav.dart';
import '../../widgets/exam/exam_overview_panel.dart';
import '../../widgets/exam/exam_ui_components.dart';
import '../../widgets/exam/exam_overlays.dart';

const _iosChannel = MethodChannel('com.bmsce.quizify/guided_access');

class ExamScreen extends StatefulWidget {
  final Exam exam;
  final String joinToken;
  const ExamScreen({super.key, required this.exam, required this.joinToken});
  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> with WidgetsBindingObserver {
  // â”€â”€ Data â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  List<Question> _questions   = [];
  List<dynamic>  _answers     = [];
  final Set<int>       _flagged     = {};

  // â”€â”€ Session â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  String?  _sessionId;
  DateTime? _sessionStartTime;
  int      _initialElapsed = 0;
  final Stopwatch _sessionStopwatch = Stopwatch();
  Timer?   _countdownTimer;
  Timer?   _autosaveTimer;
  late final ValueNotifier<int> _secondsLeft;

  // â”€â”€ UI â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  int     _currentIndex     = 0;
  bool    _isLoading        = true;
  bool    _isSubmitting     = false;
  bool    _autoSubmitting   = false; // default false; set true only when triggered
  bool    _isLockedOut      = false;
  bool    _showOverview     = false;
  bool    _isReadyToMonitor = false;
  String? _loadError;
  String  _autoSubmitReason = 'Submitting your exam...';
  int     _submitRetries    = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _secondsLeft = ValueNotifier<int>(widget.exam.durationMinutes * 60);
    _init();
  }

  // â”€â”€ Initialise â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Future<void> _init() async {
    final state = context.read<AppState>();
    final uid   = state.currentUser?.id;
    if (uid == null) { _setError('Not logged in. Please sign in again.'); return; }
    
    try {
      // 1. Jailbreak / Root Detection (Phase 2)
      bool isJailbroken = false;
      if (!kIsWeb) {
        try {
          isJailbroken = await FlutterJailbreakDetection.jailbroken;
        } catch (_) {
          // Detection library might fail on some devices — don't block
          isJailbroken = false;
        }
      }

      if (AppConfig.strictSecurityChecks && isJailbroken) {
        _setError('Security Risk: Your device appears to be rooted or jailbroken. For exam integrity, access is denied.');
        return;
      }

      if (!kIsWeb && Platform.isIOS) {
        try {
          final isGuidedAccess = await _iosChannel.invokeMethod<bool>('isGuidedAccessEnabled');
          if (isGuidedAccess != true) {
            _setError('Guided Access is required for exams. Please triple-click your side button to enable it, then try again.');
            return;
          }
        } catch (_) {}
      }

      // 2. Capture Device ID (Phase 2)
      String? deviceId;
      if (!kIsWeb) {
        try {
          final info = DeviceInfoPlugin();
          if (Platform.isAndroid) {
            final androidInfo = await info.androidInfo;
            deviceId = androidInfo.id; // Unique hardware ID
          } else if (Platform.isIOS) {
            final iosInfo = await info.iosInfo;
            deviceId = iosInfo.identifierForVendor;
          }
        } catch (_) {}
      }

      // 3. Block re-attempt
      final already = await state.examService.hasAttempted(widget.exam.id, uid);
      if (already) {
        _setError('You have already submitted this exam. Re-attempts are not allowed.');
        return;
      }

      // 4. Start Secure Session
      // The RPC handles timing checks (start_at / end_at) and device binding.
      // NOTE: password/joinToken is NOT sent — exam access was already verified
      // before reaching this screen via getExamByCodeOrPassword.
      ExamSession session;
      try {
        session = await state.sessionService.startSession(
          widget.exam.id, uid,
          deviceId: deviceId,
          password: widget.joinToken,
        );
      } on AppException catch (e) {
        _setError(e.message);
        return;
      } catch (e) {
        _setError(
          'Could not start exam session. Check your connection, exam timing, '
          'or use the same device you started on.',
        );
        return;
      }

      final activeSession = session;

      // 5. Fetch Shuffled Questions (Phase 2)
      final qs = await state.examService.getQuestions(widget.exam.id, shuffle: true);


      // RESTORE PROGRESS (Fixes shuffled grading + persistence)
      List<dynamic> restoredAnswers = List<dynamic>.filled(qs.length, null);
      final saved = activeSession.answers;
      for (var item in saved) {
        if (item.containsKey('q')) {
          final qId = item['q'];
          final qIdx = qs.indexWhere((element) => element.id == qId);
          if (qIdx != -1) restoredAnswers[qIdx] = item['a'];
        }
      }
      
      _sessionStartTime = activeSession.startedAt;
      final serverNow = activeSession.serverNow ?? DateTime.now();
      _initialElapsed = serverNow.difference(activeSession.startedAt).inSeconds;
      final maxDuration = widget.exam.durationMinutes * 60;
      _secondsLeft.value = (maxDuration - _initialElapsed).clamp(0, maxDuration);
      _sessionStopwatch.start();

      setState(() {
        _questions      = qs;
        _answers        = restoredAnswers;
        _sessionId      = activeSession.id;
        _isLoading      = false;
        _autoSubmitting = false; 
      });

      // 6. Hardened UI (release / strict builds only)
      if (!kIsWeb && AppConfig.examHardeningEnabled) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }

      _startCountdown();
      _startAutosave();

      if (Platform.isAndroid) {
        try {
          await startKioskMode();
        } catch (_) {}
      }
      
      // Delay enabling background monitoring to prevent Android immersive mode
      // transition from triggering a false 'paused' state.
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _isReadyToMonitor = true);
      });
    } on AppException catch (e) {
      _setError(e.message);
    } catch (_) {
      _setError('Failed to load exam. Check your connection or device security settings.');
    }
  }

  void _setError(String msg) {
    if (mounted) setState(() { _loadError = msg; _isLoading = false; });
  }

  // â”€â”€ Timers â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  // ── Timers ─────────────────────────────────────────────────────────────────
  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _sessionStartTime == null) return;
      
      final elapsed = _initialElapsed + _sessionStopwatch.elapsed.inSeconds;
      final maxDuration = widget.exam.durationMinutes * 60;
      final remaining = (maxDuration - elapsed).clamp(0, maxDuration);
      
      if (remaining <= 0) {
        _secondsLeft.value = 0;
        _triggerAutoSubmit(reason: 'Time\'s up! Your answers are being submitted.');
      } else {
        _secondsLeft.value = remaining;
      }
    });
  }

  void _startAutosave() {
    _autosaveTimer = Timer.periodic(
      const Duration(seconds: AppLimits.examAutosaveIntervalSeconds),
      (_) {
      _saveProgress();
    });
  }

  Future<void> _saveProgress() async {
    if (!mounted) return;
    if (_sessionId == null || _isSubmitting) return;
    try {
      await context.read<AppState>().sessionService.updateSession(
        _sessionId!,
        answers: _getMappedAnswers(),
      );
    } catch (e) {
      if (mounted) {
        showErrorSnack(context, 'Connection error: Progress not saved!');
      }
    }
  }

  List<Map<String, dynamic>> _getMappedAnswers() {
    return _questions.asMap().entries.map((e) {
      return {'q': e.value.id, 'a': _answers[e.key]};
    }).toList();
  }

  void _cancelTimers() {
    _sessionStopwatch.stop();
    _countdownTimer?.cancel();
    _autosaveTimer?.cancel();
    if (Platform.isAndroid) {
      try {
        stopKioskMode();
      } catch (_) {}
    }
    // Return to normal UI (Phase 3)
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  // â”€â”€ App lifecycle â†’ Warning then submit â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isReadyToMonitor || _isSubmitting || _autoSubmitting || _isLoading || _loadError != null) return;
    
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _triggerAutoSubmit(reason: 'App switched to background. Submitting exam.');
    }
  }

  void _triggerAutoSubmit({required String reason}) {
    if (_isSubmitting || _autoSubmitting) return;
    _cancelTimers();
    _saveProgress();
    setState(() {
      _autoSubmitReason = reason;
      _autoSubmitting = true;
      _isLockedOut = true;
    });
    // Show overlay for 2 s so student sees why, then submit
    Future.delayed(const Duration(milliseconds: 2000), _submitExam);
  }

  // â”€â”€ Submit â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Future<void> _submitExam() async {
    if (!mounted) return;
    if (_isSubmitting || _questions.isEmpty) return;
    setState(() { _isSubmitting = true; _autoSubmitting = false; });
    _cancelTimers();

    final state     = context.read<AppState>();
    final uid       = state.currentUser?.id;
    if (uid == null) { setState(() { _isSubmitting = false; }); return; }

    try {
      // Server computes time_taken_seconds from exam_sessions.started_at
      final result = await state.resultService.submitResult(
        examId:           widget.exam.id,
        userId:           uid,
        examTitle:        widget.exam.title,
        answers:          _getMappedAnswers(),
      );

      // Post result notification (non-fatal)
      try {
        await state.notificationService.createResultNotification(
          userId:    uid,
          examTitle: widget.exam.title,
          score:     result.score,
          passed:    result.passed,
        );
      } catch (_) {}

      if (mounted) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => ResultDetailScreen(
            result:    result,
            questions: _questions,
          ),
        ));
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() { 
          _isSubmitting = false; 
          if (!_isLockedOut) _autoSubmitting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.message,
              style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md)),
        ));
        if (!e.message.contains('already submitted')) {
          if (!_isLockedOut) {
            // Cancel any existing timers before restarting to prevent duplicates
            _countdownTimer?.cancel();
            _autosaveTimer?.cancel();
            _sessionStopwatch.start();
            _startCountdown();
            _startAutosave();
          } else {
            if (_submitRetries < 5) {
              _submitRetries++;
              setState(() { _autoSubmitReason = 'Submission failed. Retrying ($_submitRetries/5)...'; });
              Future.delayed(const Duration(seconds: 3), _submitExam);
            } else {
              setState(() { _autoSubmitReason = 'Submission failed permanently. Please contact your teacher.'; });
            }
          }
        }
      }
    }
  }

  // ── Computed ────────────────────────────────────────────────────────────────
  Color _getTimerColor(int seconds) {
    if (seconds < AppLimits.examTimerCriticalSeconds) return AppColors.error;
    if (seconds < AppLimits.examTimerWarningSeconds) return AppColors.warning;
    return AppColors.success;
  }
  int get _answeredCount => _answers.where((a) => a != null).length;

  @override
  void dispose() {
    _cancelTimers();
    _secondsLeft.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // â”€â”€ Build â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  @override
  Widget build(BuildContext context) {
    if (_isLoading)          return const ExamLoadingView();
    if (_loadError != null)  return ExamErrorView(message: _loadError!);
    if (_autoSubmitting) {
      return ExamAutoSubmitOverlay(reason: _autoSubmitReason);
    }

    final q        = _questions[_currentIndex];
    final progress = (_currentIndex + 1) / _questions.length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (!didPop) _showExitWarning();
      },
      child: GlowScaffold(
        child: SafeArea(
          child: Stack(children: [
            Column(children: [
              // Top bar & Progress wrapped in ValueListenableBuilder
              ValueListenableBuilder<int>(
                valueListenable: _secondsLeft,
                builder: (context, seconds, child) {
                  final timeStr = formatMmSs(seconds);
                  final timerColor = _getTimerColor(seconds);
                  
                  return Column(children: [
                    ExamTopBar(
                      title:         widget.exam.title,
                      currentQ:      _currentIndex + 1,
                      totalQ:        _questions.length,
                      timeStr:       timeStr,
                      timerColor:    timerColor,
                      answeredCount: _answeredCount,
                      onOverview:    () => setState(() => _showOverview = !_showOverview),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: AppColors.bgCardLight,
                            valueColor: AlwaysStoppedAnimation(timerColor),
                            minHeight: 4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('$_answeredCount / ${_questions.length} answered',
                            style: GoogleFonts.poppins(
                                fontSize: 10, color: AppColors.textMuted)),
                      ]),
                    ),
                  ]);
                },
              ),
              const SizedBox(height: AppSpacing.sm),

              // Question + options
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Question card
                      GlowCard(
                        enableBlur: false,
                        borderColor: AppColors.accentBlue.withValues(alpha: 0.35),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              ExamQBadge(index: _currentIndex),
                              const Spacer(),
                              if (_flagged.contains(_currentIndex))
                                const Icon(Icons.flag, color: AppColors.warning, size: 15),
                              const SizedBox(width: 6),
                              Text('${q.marks} mark${q.marks != 1 ? "s" : ""}',
                                  style: GoogleFonts.poppins(
                                      fontSize: 11, color: AppColors.textMuted)),
                            ]),
                            const SizedBox(height: 12),
                            Text(q.questionText, style: GoogleFonts.poppins(
                                fontSize: 16, fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary, height: 1.65)),
                            if (q.imageUrl != null) ...[
                              const SizedBox(height: 16),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                child: Image.network(
                                  q.imageUrl!,
                                  key: ValueKey('img_${q.id}'),
                                  height: 200,
                                  width: double.infinity,
                                  fit: BoxFit.contain,
                                  loadingBuilder: (_, child, progress) {
                                    if (progress == null) return child;
                                    return SizedBox(
                                      height: 200,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          value: progress.expectedTotalBytes != null
                                              ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                                              : null,
                                          color: AppColors.accentRoyal,
                                        ),
                                      ),
                                    );
                                  },
                                  errorBuilder: (_, __, ___) => GestureDetector(
                                    onTap: () => setState(() {}),
                                    child: Container(
                                      height: 100,
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: AppColors.bgCardLight.withValues(alpha: 0.5),
                                        borderRadius: BorderRadius.circular(AppRadius.md),
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
                                          const SizedBox(height: 4),
                                          Text('Tap to retry', style: GoogleFonts.poppins(fontSize: 10, color: AppColors.textMuted)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ).animate(key: ValueKey(_currentIndex)).fadeIn(duration: 280.ms),
                      const SizedBox(height: AppSpacing.md),

                      // Question content (Options OR Short Answer)
                      if (q.type == 'short_answer') ...[
                        GlowCard(
                          enableBlur: false,
                          borderColor: AppColors.accentBlue.withValues(alpha: 0.2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Your Answer', style: GoogleFonts.poppins(
                                  fontSize: 12, fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary)),
                              const SizedBox(height: 8),
                              TextFormField(
                                key: ValueKey('sa_$_currentIndex'),
                                initialValue: _answers[_currentIndex]?.toString() ?? '',
                                style: GoogleFonts.poppins(color: AppColors.textPrimary, fontSize: 15),
                                decoration: InputDecoration(
                                  hintText: 'Type your answer here...',
                                  hintStyle: GoogleFonts.poppins(color: AppColors.textMuted, fontSize: 13),
                                  filled: true,
                                  fillColor: AppColors.bgCardLight.withValues(alpha: 0.5),
                                  contentPadding: const EdgeInsets.all(AppSpacing.md),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                    borderSide: const BorderSide(color: AppColors.borderSubtle),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                    borderSide: const BorderSide(color: AppColors.accentRoyal, width: 1.5),
                                  ),
                                ),
                                onChanged: (v) => setState(() => _answers[_currentIndex] = v.trim().isEmpty ? null : v.trim()),
                              ),
                              const SizedBox(height: 8),
                              Text('Note: Grading is case-insensitive.',
                                  style: GoogleFonts.poppins(fontSize: 10, color: AppColors.textMuted)),
                            ],
                          ),
                        ).animate(key: ValueKey('sa_card_$_currentIndex')).fadeIn(duration: 300.ms),
                      ] else ...[
                        // MCQ / True-False grid
                        ...q.options.asMap().entries.map((e) {
                          final idx      = e.key;
                          final opt      = e.value;
                          final selected = _answers[_currentIndex] == idx;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _answers[_currentIndex] = idx);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  gradient: selected ? LinearGradient(colors: [
                                    AppColors.accentBlue.withValues(alpha: 0.22),
                                    AppColors.neonBlue.withValues(alpha: 0.10),
                                  ]) : null,
                                  color: selected ? null
                                      : AppColors.bgCardLight.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(AppRadius.md),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.accentRoyal : AppColors.borderSubtle,
                                    width: selected ? 1.5 : 1,
                                  ),
                                  boxShadow: selected ? AppShadows.glowPurple : null,
                                ),
                                child: Row(children: [
                                  ExamOptionCircle(
                                      letter: String.fromCharCode(65 + idx),
                                      selected: selected),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text(opt, style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: selected
                                          ? FontWeight.w600 : FontWeight.w400,
                                      color: selected
                                          ? AppColors.textPrimary : AppColors.textSecondary))),
                                  if (selected)
                                    const Icon(Icons.check_circle,
                                        color: AppColors.accentRoyal, size: 18),
                                ]),
                              ),
                            ).animate(
                                key: ValueKey('${_currentIndex}_$idx'),
                                delay: Duration(milliseconds: 40 * idx))
                                .fadeIn(duration: 200.ms).slideX(begin: 0.06, end: 0),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),

              // Bottom nav
              ExamBottomNav(
                currentIndex: _currentIndex,
                totalQ:       _questions.length,
                isFlagged:    _flagged.contains(_currentIndex),
                isSubmitting: _isSubmitting,
                onPrev:    () => setState(() => _currentIndex--),
                onNext:    () => setState(() => _currentIndex++),
                onFlag:    _toggleFlag,
                onSubmit:  _showSubmitDialog,
              ),
            ]),

            // Overview panel overlay
            if (_showOverview)
              ExamOverviewPanel(
                questions:    _questions,
                answers:      _answers,
                flagged:      _flagged,
                currentIndex: _currentIndex,
                onTap: (i) => setState(() {
                  _currentIndex  = i;
                  _showOverview  = false;
                }),
                onClose: () => setState(() => _showOverview = false),
              ),
          ]),
        ),
      ),
    );
  }

  // â”€â”€ Actions â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  void _toggleFlag() => setState(() {
    _flagged.contains(_currentIndex)
        ? _flagged.remove(_currentIndex)
        : _flagged.add(_currentIndex);
  });

  void _showSubmitDialog() {
    final skipped = _answers.where((a) => a == null).length;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.borderGlow),
        ),
        title: Text('Submit Exam?', style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        content: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExamDStat('Answered', '$_answeredCount / ${_questions.length}', AppColors.success),
          const SizedBox(height: 5),
          ExamDStat('Skipped',  '$skipped',
              skipped > 0 ? AppColors.warning : AppColors.textMuted),
          const SizedBox(height: 5),
          ExamDStat('Flagged',  '${_flagged.length}', AppColors.warning),
          const SizedBox(height: 12),
          Text('Once submitted, you cannot re-attempt.',
              style: GoogleFonts.poppins(fontSize: 12,
                  color: AppColors.textSecondary, height: 1.5)),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Continue',
                style: GoogleFonts.poppins(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () { 
              if (!_isSubmitting) {
                Navigator.pop(context); 
                _submitExam(); 
              }
            },
            child: Text('Submit Now', style: GoogleFonts.poppins(
                color: AppColors.accentRoyal, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showExitWarning() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
        ),
        title: Text('Leave Exam?', style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700, color: AppColors.error)),
        content: Text(
          'Leaving will auto-submit your current answers. This cannot be undone.',
          style: GoogleFonts.poppins(fontSize: 13,
              color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Stay in Exam', style: GoogleFonts.poppins(
                color: AppColors.accentRoyal, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () { 
              if (!_isSubmitting) {
                Navigator.pop(context); 
                _submitExam(); 
              }
            },
            child: Text('Leave & Submit', style: GoogleFonts.poppins(
                color: AppColors.error, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

