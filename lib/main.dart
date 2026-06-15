import 'package:demo_p/features/widgets/permission_screen.dart';
import 'package:demo_p/features/widgets/onboarding_screen.dart';
import 'package:demo_p/features/auth/provider/auth_provider.dart';
import 'package:demo_p/features/auth/view/auth_gate.dart';
import 'package:demo_p/features/widgets/global_doctor_overlay.dart';
import 'package:demo_p/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0xFF017CB6),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );

  // Ensures Android respects Flutter edge-to-edge UI
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Posture App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home:  AuthGate(),

      // The builder wraps the entire Navigator stack.
      // A Consumer reads auth state here so the overlay is shown only for
      // authenticated users and is removed immediately on logout / session
      // expiry — with no per-screen handling required anywhere else.
      builder: (BuildContext ctx, Widget? child) {
        return Consumer(
          builder: (context, ref, _) {
            final isAuthenticated = ref.watch(
              authProvider.select((a) => a.isAuthenticated),
            );

            return Stack(
              children: [
                // The full navigator (all routes) is always present.
                child!,

                // Doctor overlay is only in the tree when the user is
                // authenticated. Entering the tree → shown; leaving → gone.
                if (isAuthenticated)
                  const Positioned.fill(child: GlobalDoctorOverlay()),
              ],
            );
          },
        );
      },
    );
  }
}
