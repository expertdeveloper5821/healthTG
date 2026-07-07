import 'package:demo_p/features/api_games/widgets/api_games_section.dart';
import 'package:demo_p/features/home/viewmodel/health_provider.dart';
import 'package:demo_p/features/home/widgets/home_header.dart';
import 'package:demo_p/features/home/widgets/modules_grid.dart';
import 'package:demo_p/features/home/widgets/upcoming_schedules_section.dart';
import 'package:demo_p/features/home/widgets/vital_signs_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Fetch on first frame so the provider context is fully ready.
    Future.microtask(() => ref.read(healthProvider.notifier).fetchHealthData());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Re-fetch when the user returns to the app so data stays current.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(healthProvider.notifier).fetchHealthData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF161819),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            /// HEADER
            const HomeHeader(),

            /// MAIN CONTENT
            Transform.translate(
              offset: const Offset(0, -22),
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF161819),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(30),
                    topRight: Radius.circular(30),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),

                    /// VITAL SIGNS TITLE
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Vital signs',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    /// VITAL SIGNS CARD — live data from Health Connect
                    const VitalSignsSection(),

                    const SizedBox(height: 30),

                    /// ALL MODULES TITLE
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'All modules',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    /// MODULES GRID
                    HomeModulesGrid(),

                    const SizedBox(height: 30),

                    /// API GAMES SECTION
                    const ApiGamesSection(),

                    const SizedBox(height: 30),
                    const UpcomingSchedulesSection(),
                    const SizedBox(height: 120),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
