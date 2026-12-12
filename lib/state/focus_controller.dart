import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';
import '../core/formatters.dart';
import '../models/focus_session.dart';
import '../services/firestore_service.dart';
import '../services/focus_notification_service.dart';
import '../services/local_session_store.dart';

enum FocusStatus {
  idle,
  running,
  paused,
  completedPendingSync,
  completed,
}

class FocusController extends ChangeNotifier with WidgetsBindingObserver {
  FocusController({
    required this._firestoreService,
    required this._localStore,
    FocusNotificationService? notificationService,
  }) : _notificationService =
            notificationService ?? FocusNotificationService() {
    WidgetsBinding.instance.addObserver(this);
  }

  static const List<int> durationPresetsMinutes = [25, 45, 60];
  static const List<String> subjectTagPresets = [
    'Exam Prep',
    'Coding',
    'Reading',
    'Assignment',
    'Revision',
  ];
  static const _uuid = Uuid();

  final FirestoreService _firestoreService;
  final LocalSessionStore _localStore;
  final FocusNotificationService _notificationService;

  final Stopwatch _stopwatch = Stopwatch();
  Timer? _ticker;
  Timer? _lifecycleCheckTimer;

  String? _uid;
  String? _deviceId;
  String? _sessionId;
  DateTime? _startedAt;

  int _selectedMinutes = 25;
  int _defaultMinutes = 25;
  int _lastCustomMinutes = 15;
  String _selectedSubjectTag = 'Exam Prep';
  int _baseElapsedSeconds = 0;
  int _appSwitches = 0;
  FocusStatus _status = FocusStatus.idle;
  bool _isSyncing = false;
  bool _keepScreenOn = false;
  String? _statusNote;
  String? _conflictMessage;
  int? _lastEarnedPoints;
  int _celebrationTick = 0;
  SessionCompletionResult? _lastCompletionResult;
  int _lastCompletedMinutes = 0;
  String _lastCompletedSubject = 'Study';
  String? _lastCompletedSessionId;

  int get selectedMinutes => _selectedMinutes;
  int get defaultMinutes => _defaultMinutes;
  int get lastCustomMinutes => _lastCustomMinutes;
  bool get isCustomSelected => !durationPresetsMinutes.contains(_selectedMinutes);
  String get selectedSubjectTag => _selectedSubjectTag;
  int get targetSeconds => _selectedMinutes * 60;
  int get celebrationTick => _celebrationTick;
  SessionCompletionResult? get lastCompletionResult => _lastCompletionResult;
  int get lastCompletedMinutes => _lastCompletedMinutes;
  String get lastCompletedSubject => _lastCompletedSubject;
  String? get lastCompletedSessionId => _lastCompletedSessionId;
  int get elapsedSeconds {
    final total = _baseElapsedSeconds + _stopwatch.elapsed.inSeconds;
    return total > targetSeconds ? targetSeconds : total;
  }

  int get remainingSeconds {
    final remaining = targetSeconds - elapsedSeconds;
    return remaining < 0 ? 0 : remaining;
  }

  double get progress {
    if (targetSeconds == 0) return 0;
    return (elapsedSeconds / targetSeconds).clamp(0.0, 1.0);
  }

  FocusStatus get status => _status;
  bool get isRunning => _status == FocusStatus.running;
  bool get isPaused => _status == FocusStatus.paused;
  bool get isIdle => _status == FocusStatus.idle;
  bool get isSyncing => _isSyncing;
  bool get keepScreenOn => _keepScreenOn;
  int get appSwitches => _appSwitches;
  String? get statusNote => _statusNote;
  String? get conflictMessage => _conflictMessage;
  int? get lastEarnedPoints => _lastEarnedPoints;

  String get defaultStatusLine {
    if (_statusNote != null) return _statusNote!;
    switch (_status) {
      case FocusStatus.idle:
        return 'Focus lock ready • Leaving app pauses timer';
      case FocusStatus.running:
        return 'Focus lock ON • App switches: $_appSwitches';
      case FocusStatus.paused:
        return _appSwitches > 0
            ? 'Paused • Left app $_appSwitches ${_appSwitches == 1 ? 'time' : 'times'}'
            : 'Paused • Tap Resume when ready';
      case FocusStatus.completedPendingSync:
        return 'Timer finished • Tap Claim XP to sync';
      case FocusStatus.completed:
        final pts = _lastEarnedPoints ??
            FocusSession.calculatePoints(_selectedMinutes);
        return 'Completed • +$pts XP earned';
    }
  }

  Future<void> bindUser(String? uid) async {
    if (_uid == uid) return;
    _stopTickerAndStopwatch();
    _uid = uid;
    _status = FocusStatus.idle;
    _baseElapsedSeconds = 0;
    _appSwitches = 0;
    _sessionId = null;
    _startedAt = null;
    _statusNote = null;
    _conflictMessage = null;
    _lastEarnedPoints = null;

    if (uid == null) {
      notifyListeners();
      return;
    }

    _deviceId ??= await _localStore.getOrCreateDeviceId();
    _defaultMinutes = await _localStore.getDefaultDurationMinutes();
    _lastCustomMinutes = await _localStore.getLastCustomMinutes();
    _keepScreenOn = await _localStore.getKeepScreenOn();
    if (!durationPresetsMinutes.contains(_defaultMinutes)) {
      _lastCustomMinutes = _defaultMinutes;
    }

    final saved = await _localStore.loadTimerSnapshot(uid);
    if (saved != null) {
      _sessionId = saved.sessionId;
      _selectedMinutes = saved.targetMinutes;
      _selectedSubjectTag = saved.subjectTag;
      _baseElapsedSeconds = saved.elapsedSeconds.clamp(0, targetSeconds);
      _appSwitches = saved.appSwitches;
      _startedAt = saved.startedAt;
      if (_baseElapsedSeconds >= targetSeconds) {
        _status = FocusStatus.completedPendingSync;
        _statusNote = 'Session recovered after restart • Tap Claim XP';
      } else {
        _status = FocusStatus.paused;
        _statusNote = saved.wasRunning
            ? 'Restored paused after app restart'
            : 'Paused session restored';
      }
    } else {
      _selectedMinutes = _defaultMinutes;
    }
    _syncKeepScreenOn();
    notifyListeners();
  }

  void _syncKeepScreenOn() {
    final shouldHold = _keepScreenOn && _status == FocusStatus.running;
    unawaited(_notificationService.setKeepScreenOn(shouldHold));
  }

  Future<bool> toggleKeepScreenOn() async {
    _keepScreenOn = !_keepScreenOn;
    _syncKeepScreenOn();
    notifyListeners();
    await _localStore.setKeepScreenOn(_keepScreenOn);
    return _keepScreenOn;
  }

  void selectDuration(int minutes) {
    if (_status == FocusStatus.running ||
        _status == FocusStatus.paused ||
        _status == FocusStatus.completedPendingSync) {
      return;
    }
    _selectedMinutes = minutes.clamp(1, 480);
    _baseElapsedSeconds = 0;
    _appSwitches = 0;
    _status = FocusStatus.idle;
    _statusNote = null;
    _conflictMessage = null;
    _lastEarnedPoints = null;
    _syncKeepScreenOn();
    notifyListeners();
  }

  Future<void> applyCustomDuration(
    int minutes, {
    required bool saveAsDefault,
  }) async {
    if (_status == FocusStatus.running ||
        _status == FocusStatus.paused ||
        _status == FocusStatus.completedPendingSync) {
      return;
    }
    final clamped = minutes.clamp(1, 480);
    _lastCustomMinutes = clamped;
    _selectedMinutes = clamped;
    _baseElapsedSeconds = 0;
    _appSwitches = 0;
    _status = FocusStatus.idle;
    _statusNote = null;
    _conflictMessage = null;
    _lastEarnedPoints = null;
    _syncKeepScreenOn();
    notifyListeners();

    unawaited(_localStore.setLastCustomMinutes(clamped));
    if (saveAsDefault) {
      _defaultMinutes = clamped;
      unawaited(_localStore.setDefaultDurationMinutes(clamped));
    }
  }

  void selectSubjectTag(String tag) {
    if (_status == FocusStatus.running ||
        _status == FocusStatus.completedPendingSync) {
      return;
    }
    _selectedSubjectTag = tag;
    notifyListeners();
    if (_status == FocusStatus.paused) {
      unawaited(_persistSnapshot(wasRunning: false));
    }
  }

  void clearConflict() {
    _conflictMessage = null;
    notifyListeners();
  }

  /// Starts immediately (optimistic, 0ms) and verifies the single-device lock
  /// asynchronously in the background so there is never a loading spinner on Start.
  Future<void> startSession({bool forceTakeover = false}) async {
    final uid = _uid;
    if (uid == null || _status == FocusStatus.running) return;

    final newSessionId = _uuid.v4();
    _sessionId = newSessionId;
    _startedAt = DateTime.now();
    _baseElapsedSeconds = 0;
    _appSwitches = 0;
    _status = FocusStatus.running;
    _statusNote = null;
    _conflictMessage = null;
    _lastEarnedPoints = null;
    _startTickerAndStopwatch();
    _syncKeepScreenOn();
    notifyListeners();

    unawaited(_notificationService.requestPermission());
    unawaited(_notificationService.cancelAll());
    unawaited(_persistSnapshot(wasRunning: true));
    unawaited(
      _verifyActiveSessionLock(
        uid: uid,
        sessionId: newSessionId,
        forceTakeover: forceTakeover,
      ),
    );
  }

  Future<void> _verifyActiveSessionLock({
    required String uid,
    required String sessionId,
    required bool forceTakeover,
  }) async {
    try {
      _deviceId ??= await _localStore.getOrCreateDeviceId();
      await _firestoreService.claimActiveSession(
        uid: uid,
        sessionId: sessionId,
        deviceId: _deviceId!,
        forceTakeover: forceTakeover,
      );
    } on SessionConflictException catch (e) {
      if (_sessionId == sessionId && _status == FocusStatus.running) {
        await pauseSession(reason: e.message);
        _conflictMessage = e.message;
        notifyListeners();
      }
    } catch (_) {
      // Allow offline focus cleanly; XP transaction still validates on completion.
    }
  }

  Future<void> pauseSession({String? reason, bool dueToAppSwitch = false}) async {
    if (_status != FocusStatus.running) return;
    _baseElapsedSeconds = elapsedSeconds;
    _stopTickerAndStopwatch();
    if (dueToAppSwitch) {
      _appSwitches += 1;
    }
    _status = FocusStatus.paused;
    _statusNote = reason;
    _syncKeepScreenOn();
    notifyListeners();
    unawaited(_persistSnapshot(wasRunning: false));
  }

  Future<void> resumeSession() async {
    if (_status != FocusStatus.paused) return;
    _lifecycleCheckTimer?.cancel();
    _statusNote = null;
    _conflictMessage = null;
    _status = FocusStatus.running;
    _startTickerAndStopwatch();
    _syncKeepScreenOn();
    notifyListeners();
    unawaited(_notificationService.cancelAll());
    unawaited(_persistSnapshot(wasRunning: true));
  }

  /// Discards immediately with zero blocking spinner.
  Future<void> cancelSession() async {
    final uid = _uid;
    final sessionId = _sessionId;
    _lifecycleCheckTimer?.cancel();
    _stopTickerAndStopwatch();
    _baseElapsedSeconds = 0;
    _appSwitches = 0;
    _sessionId = null;
    _startedAt = null;
    _status = FocusStatus.idle;
    _statusNote = null;
    _conflictMessage = null;
    _lastEarnedPoints = null;
    _syncKeepScreenOn();
    notifyListeners();

    unawaited(_notificationService.cancelAll());
    unawaited(_localStore.clearTimerSnapshot());
    if (uid != null && sessionId != null) {
      unawaited(
        _firestoreService
            .releaseActiveSession(uid: uid, sessionId: sessionId)
            .catchError((_) {}),
      );
    }
  }

  Future<void> completeSession() async {
    final uid = _uid;
    final sessionId = _sessionId;
    if (uid == null || sessionId == null || _isSyncing) return;

    final totalElapsed = elapsedSeconds;
    if (totalElapsed < targetSeconds) return;

    final wasPendingSync = _status == FocusStatus.completedPendingSync;
    _lifecycleCheckTimer?.cancel();
    unawaited(_notificationService.cancelAll());
    _stopTickerAndStopwatch();
    _baseElapsedSeconds = targetSeconds;

    final completedMinutes = _selectedMinutes;
    final completedSubject = _selectedSubjectTag;
    final completedSwitches = _appSwitches;
    final expectedPoints = FocusSession.calculatePoints(completedMinutes);

    if (!wasPendingSync) {
      // Optimistic 0ms completion so the celebration fires the instant 00:00 hits
      _status = FocusStatus.completed;
      _lastEarnedPoints = expectedPoints;
      _lastCompletionResult = SessionCompletionResult(
        pointsAwarded: expectedPoints,
        alreadyRecorded: false,
        newStreak: 1,
      );
      _lastCompletedMinutes = completedMinutes;
      _lastCompletedSubject = completedSubject;
      _lastCompletedSessionId = sessionId;
      _celebrationTick += 1;
      _statusNote = 'Completed • +$expectedPoints XP';
      _conflictMessage = null;
      _syncKeepScreenOn();
      notifyListeners();

      unawaited(
        _syncCompletionInBackground(
          uid: uid,
          sessionId: sessionId,
          durationMinutes: completedMinutes,
          elapsedSeconds: totalElapsed,
          appSwitches: completedSwitches,
          subjectTag: completedSubject,
        ),
      );
      return;
    }

    // Manual retry from completedPendingSync
    _isSyncing = true;
    _statusNote = 'Syncing session...';
    _conflictMessage = null;
    notifyListeners();

    await _syncCompletionInBackground(
      uid: uid,
      sessionId: sessionId,
      durationMinutes: completedMinutes,
      elapsedSeconds: totalElapsed,
      appSwitches: completedSwitches,
      subjectTag: completedSubject,
      triggerCelebrationOnSuccess: true,
    );
  }

  Future<void> _syncCompletionInBackground({
    required String uid,
    required String sessionId,
    required int durationMinutes,
    required int elapsedSeconds,
    required int appSwitches,
    required String subjectTag,
    bool triggerCelebrationOnSuccess = false,
  }) async {
    try {
      _deviceId ??= await _localStore.getOrCreateDeviceId();
      final result = await _firestoreService.completeSessionAndAwardPoints(
        uid: uid,
        sessionId: sessionId,
        durationMinutes: durationMinutes,
        elapsedSeconds: elapsedSeconds,
        deviceId: _deviceId!,
        appSwitches: appSwitches,
        subjectTag: subjectTag,
      );

      await _localStore.clearTimerSnapshot();
      if (_sessionId == sessionId || _status == FocusStatus.completedPendingSync) {
        _status = FocusStatus.completed;
        _lastEarnedPoints = result.pointsAwarded;
        _statusNote = result.alreadyRecorded
            ? 'Already recorded • Duplicate XP blocked'
            : 'Completed • +${result.pointsAwarded} XP (streak ${result.newStreak}d)';
      }
      if (triggerCelebrationOnSuccess &&
          !result.alreadyRecorded &&
          result.pointsAwarded > 0) {
        _lastCompletionResult = result;
        _lastCompletedMinutes = durationMinutes;
        _lastCompletedSubject = subjectTag;
        _lastCompletedSessionId = sessionId;
        _celebrationTick += 1;
      }
    } on SessionConflictException catch (e) {
      if (_sessionId == sessionId) {
        _status = FocusStatus.completedPendingSync;
        _conflictMessage = e.message;
        _statusNote = 'Device lock conflict';
        await _persistSnapshot(wasRunning: false);
      }
    } catch (_) {
      if (_sessionId == sessionId) {
        _status = FocusStatus.completedPendingSync;
        _statusNote = 'Offline • Tap Claim XP when back online';
        await _persistSnapshot(wasRunning: false);
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  void resetAfterCompletion() {
    _stopTickerAndStopwatch();
    _baseElapsedSeconds = 0;
    _appSwitches = 0;
    _sessionId = null;
    _startedAt = null;
    _status = FocusStatus.idle;
    _statusNote = null;
    _conflictMessage = null;
    _lastEarnedPoints = null;
    _syncKeepScreenOn();
    notifyListeners();
  }

  void _startTickerAndStopwatch() {
    _stopwatch
      ..reset()
      ..start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_status != FocusStatus.running) return;
      if (elapsedSeconds >= targetSeconds) {
        completeSession();
        return;
      }
      if (elapsedSeconds % 5 == 0) {
        _persistSnapshot(wasRunning: true);
      }
      notifyListeners();
    });
  }

  void _stopTickerAndStopwatch() {
    _ticker?.cancel();
    _ticker = null;
    _stopwatch
      ..stop()
      ..reset();
  }

  Future<void> _persistSnapshot({required bool wasRunning}) async {
    final uid = _uid;
    final sessionId = _sessionId;
    final startedAt = _startedAt;
    if (uid == null || sessionId == null || startedAt == null) return;
    await _localStore.saveTimerSnapshot(
      SavedTimerSnapshot(
        uid: uid,
        sessionId: sessionId,
        targetMinutes: _selectedMinutes,
        elapsedSeconds: elapsedSeconds,
        appSwitches: _appSwitches,
        startedAt: startedAt,
        wasRunning: wasRunning,
        subjectTag: _selectedSubjectTag,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lifecycleCheckTimer?.cancel();
      unawaited(_notificationService.cancelAll());
      if (_status == FocusStatus.running) {
        if (elapsedSeconds >= targetSeconds) {
          completeSession();
        } else {
          if (_statusNote == 'Focusing while screen locked') {
            _statusNote = null;
          }
          notifyListeners();
        }
      }
      return;
    }

    if (_status != FocusStatus.running) return;
    if (state == AppLifecycleState.paused) {
      _lifecycleCheckTimer?.cancel();
      _lifecycleCheckTimer = Timer(const Duration(milliseconds: 220), () async {
        if (_status != FocusStatus.running) return;
        final lockedOrOff = await _notificationService.isScreenLockedOrOff();
        if (_status != FocusStatus.running) return;

        if (lockedOrOff) {
          // Screen turned off / locked: student isn't scrolling, so keep
          // counting and show a live chronometer notification.
          _statusNote = 'Focusing while screen locked';
          notifyListeners();
          unawaited(_persistSnapshot(wasRunning: true));
          unawaited(
            _notificationService.showRunningLocked(
              subjectTag: _selectedSubjectTag,
              remainingSeconds: remainingSeconds,
              durationMinutes: _selectedMinutes,
            ),
          );
        } else {
          // Switched away to another app while unlocked: enforce Section 8
          // anti-cheat by auto-pausing and alerting in the notification tray.
          final leftFormatted = formatClockSeconds(remainingSeconds);
          await pauseSession(
            dueToAppSwitch: true,
            reason: 'Auto-paused when you left the app',
          );
          unawaited(
            _notificationService.showPausedAppSwitch(
              subjectTag: _selectedSubjectTag,
              remainingClock: leftFormatted,
            ),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycleCheckTimer?.cancel();
    _stopTickerAndStopwatch();
    super.dispose();
  }
}
