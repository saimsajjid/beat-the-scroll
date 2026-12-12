import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/theme.dart';
import 'screens/app_shell.dart';
import 'screens/auth_screen.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'services/local_session_store.dart';
import 'services/location_service.dart';
import 'services/places_service.dart';
import 'state/auth_controller.dart';
import 'state/focus_controller.dart';
import 'state/places_controller.dart';
import 'state/progress_controller.dart';
import 'widgets/state_views.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.canvas,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  await initializeDateFormatting();

  String? firebaseError;
  try {
    await Firebase.initializeApp();
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
  } catch (e) {
    firebaseError = e.toString();
  }

  runApp(BeatTheScrollApp(firebaseInitError: firebaseError));
}

class BeatTheScrollApp extends StatefulWidget {
  const BeatTheScrollApp({super.key, this.firebaseInitError});

  final String? firebaseInitError;

  @override
  State<BeatTheScrollApp> createState() => _BeatTheScrollAppState();
}

class _BeatTheScrollAppState extends State<BeatTheScrollApp> {
  AuthController? _authController;
  FocusController? _focusController;
  PlacesController? _placesController;
  ProgressController? _progressController;
  String? _boundUid;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    if (widget.firebaseInitError == null) {
      final authService = AuthService();
      final firestoreService = FirestoreService();
      final localStore = LocalSessionStore();
      final locationService = LocationService();
      final placesService = PlacesService();

      _authController = AuthController(
        authService: authService,
        firestoreService: firestoreService,
      )..addListener(_syncBoundUser);
      _focusController = FocusController(
        firestoreService: firestoreService,
        localStore: localStore,
      );
      _placesController = PlacesController(
        locationService: locationService,
        placesService: placesService,
        firestoreService: firestoreService,
      );
      _progressController = ProgressController(
        firestoreService: firestoreService,
      );
      _syncBoundUser();
    }
  }

  void _syncBoundUser() {
    final uid = _authController?.user?.uid;
    if (_boundUid == uid) return;
    _boundUid = uid;
    _focusController?.bindUser(uid);
    _placesController?.bindUser(uid);
    _progressController?.bindUser(uid);
  }

  @override
  void dispose() {
    _authController?.removeListener(_syncBoundUser);
    _authController?.dispose();
    _focusController?.dispose();
    _placesController?.dispose();
    _progressController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Beat The Scroll',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: widget.firebaseInitError != null
          ? _FirebaseConfigPendingScreen(error: widget.firebaseInitError!)
          : ListenableBuilder(
              listenable: _authController!,
              builder: (context, _) {
                final auth = _authController!;
                final Widget content;
                if (!_splashDone || auth.isInitializing) {
                  content = SplashScreen(
                    key: const ValueKey('splash'),
                    isReady: !auth.isInitializing,
                    onFinished: () {
                      if (mounted) setState(() => _splashDone = true);
                    },
                  );
                } else if (!auth.isSignedIn) {
                  content = AuthScreen(
                    key: const ValueKey('auth'),
                    authController: auth,
                  );
                } else {
                  content = AppShell(
                    key: const ValueKey('shell'),
                    authController: auth,
                    focusController: _focusController!,
                    placesController: _placesController!,
                    progressController: _progressController!,
                  );
                }

                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: content,
                );
              },
            ),
    );
  }
}

class _FirebaseConfigPendingScreen extends StatelessWidget {
  const _FirebaseConfigPendingScreen({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: StateFeedbackCard(
            icon: Icons.cloud_off_rounded,
            title: 'Firebase setup needed',
            message:
                'Place google-services.json in android/app/ and rebuild to enable Authentication and Cloud Firestore.\n\n$error',
            isError: true,
          ),
        ),
      ),
    );
  }
}
