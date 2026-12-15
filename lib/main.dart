import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';

import 'data/services/auth_service.dart';
import 'data/services/app_update_service.dart';

import 'screens/auth/login_screen.dart';
import 'screens/booking/payment_verification_screen.dart';
import 'screens/home/home_screen.dart';

import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  GoogleFonts.config.allowRuntimeFetching = true;

  // Disable Flutter web inspector instrumentation in debug mode.
  if (kDebugMode) {
    // ignore: undefined_prefixed_name
    debugInstrumentationEnabled = false;
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BroomBoom Cabs',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        fontFamily: GoogleFonts.outfit().fontFamily,
        scaffoldBackgroundColor: kBgMid,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAmber,
          primary: kAmberDeep,
          secondary: kAmber,
          surface: kCardBg,
        ),
        useMaterial3: true,
        appBarTheme: AppBarTheme(
          backgroundColor: kCardBg,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          iconTheme: const IconThemeData(color: kInk),
          titleTextStyle: GoogleFonts.outfit(
            color: kInk,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      home: const AppRoot(),
    );
  }
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  Widget? _targetScreen;

  @override
  void initState() {
    super.initState();
    _determineInitialScreen();
  }

  Future<void> _determineInitialScreen() async {
    // =====================================================
    // 0. CASHFREE PAYMENT RETURN URL HANDLING
    // =====================================================

    final uri = Uri.base;

    String? bookingId =
        uri.queryParameters['booking_id'] ??
        uri.queryParameters['bookingId'] ??
        uri.queryParameters['booking_reference'];

    String? orderId =
        uri.queryParameters['order_id'] ?? uri.queryParameters['orderId'];

    // Check fragment if hash-based routing is active.
    if ((bookingId == null || bookingId.isEmpty) && uri.hasFragment) {
      try {
        final frag = uri.fragment;

        final fragmentUri = Uri.parse(frag.startsWith('/') ? frag : '/$frag');

        bookingId ??=
            fragmentUri.queryParameters['booking_id'] ??
            fragmentUri.queryParameters['bookingId'] ??
            fragmentUri.queryParameters['booking_reference'];

        orderId ??=
            fragmentUri.queryParameters['order_id'] ??
            fragmentUri.queryParameters['orderId'];
      } catch (_) {}
    }

    // Fallback if Cashfree only returned order_id.
    if ((bookingId == null || bookingId.isEmpty) &&
        orderId != null &&
        orderId.isNotEmpty) {
      bookingId = orderId;
    }

    // =====================================================
    // 2. PAYMENT VERIFICATION SCREEN
    // =====================================================

    if (bookingId != null && bookingId.isNotEmpty) {
      if (mounted) {
        setState(() {
          _targetScreen = PaymentVerificationScreen(
            bookingId: bookingId!,
            orderId: orderId,
          );
        });
      }

      return;
    }

    // =====================================================
    // 1.5. CHECK MANDATORY APP UPDATE
    // =====================================================

    final isUpToDate = await AppUpdateService.checkForUpdate();

    if (!mounted) return;

    if (!isUpToDate) {
      setState(() {
        _targetScreen = UpdateRequiredScreen(
          onRetry: () async {
            if (mounted) {
              setState(() {
                _targetScreen = null;
              });
            }
            await _determineInitialScreen();
          },
        );
      });
      return;
    }

    // =====================================================
    // 2. CHECK EXISTING LOGIN SESSION
    // =====================================================

    final loggedIn = await AuthService.isLoggedIn();

    if (!mounted) return;

    if (loggedIn) {
      final phone = await AuthService.getUserPhone();

      if (mounted) {
        setState(() {
          _targetScreen = HomeScreen(phoneNumber: phone ?? '');
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _targetScreen = const LoginScreen();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_targetScreen == null) {
      return const Scaffold(
        backgroundColor: kBgMid,
        body: Center(child: CircularProgressIndicator(color: kAmberDeep)),
      );
    }

    return _targetScreen!;
  }
}

// =========================================================
// MANDATORY APP UPDATE SCREEN
// =========================================================

class UpdateRequiredScreen extends StatelessWidget {
  final Future<void> Function() onRetry;

  const UpdateRequiredScreen({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: kBgMid,

        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),

              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Update icon
                  Container(
                    height: 110,
                    width: 110,
                    decoration: BoxDecoration(
                      color: kAmber.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),

                    child: const Icon(
                      Icons.system_update_rounded,
                      size: 65,
                      color: kAmberDeep,
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Title
                  Text(
                    'Update Required',
                    style: GoogleFonts.outfit(
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                      color: kInk,
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Description
                  Text(
                    'A new version of BroomBoom Cabs is available.\n\n'
                    'Please update your app to enjoy the latest '
                    'features, improvements and bug fixes.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      height: 1.6,
                      color: kInk.withValues(alpha: 0.7),
                    ),
                  ),

                  const SizedBox(height: 35),

                  // Update button
                  SizedBox(
                    width: double.infinity,
                    height: 54,

                    child: ElevatedButton(
                      onPressed: onRetry,

                      style: ElevatedButton.styleFrom(
                        backgroundColor: kAmberDeep,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),

                      child: Text(
                        'UPDATE NOW',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  Text(
                    'Please update to continue using BroomBoom.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: kInk.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
