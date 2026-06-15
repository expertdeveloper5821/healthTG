import 'package:demo_p/features/home/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:demo_p/features/screencast/widgets/cast_fab.dart';
class CustomBottomNav extends StatefulWidget {
  const CustomBottomNav({super.key});

  @override
  State<CustomBottomNav> createState() => _CustomBottomNavState();
}

class _CustomBottomNavState extends State<CustomBottomNav> {
  int selectedIndex = 0;

  final List<Widget> pages = [
    const HomeScreen(),

  
    const ModulesPage(),
    const SchedulePage(),
    const ProfilePage(),

    const Center(child: Text("Modules")),
    const Center(child: Text("Schedule")),
    const Center(child: Text("Profile")),
  ];

 final List<_NavItem> navItems = [
  _NavItem(
    imagePath: "assets/Images/png/home.png",
    label: "Home",
  ),
  _NavItem(
    imagePath: "assets/Images/png/modules.png",
    label: "Modules",
  ),
  _NavItem(
    imagePath: "assets/Images/png/schedule.png",
    label: "Schedule",
  ),
  _NavItem(
    imagePath: "assets/Images/png/profile.png",
    label: "Profile",
  ),
];
 
 @override
Widget build(BuildContext context) {
  return Scaffold(
    backgroundColor: Colors.transparent,

    body: Stack(
      children: [
        /// PAGE
        Positioned.fill(
          child: pages[selectedIndex],
        ),
// Positioned(
//   left: 20,
//   bottom: 120,
//   child: const CastFab(),
// ),
     
        Positioned(
          left: 17,
          right: 17,
          bottom: 22,
          child: SafeArea(
            child: Container(
              height: 81,
              decoration: BoxDecoration(
                color: const Color(0xff282A30).withOpacity(.99),
                borderRadius: BorderRadius.circular(90),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(
                  navItems.length,
                  (index) {
                    bool isSelected = selectedIndex == index;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedIndex = index;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: isSelected ? 66 : 60,
                        height: isSelected ? 66 : 60,
                        decoration: isSelected
                            ? const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xff027CB6),
                                    Color(0xff0098E0),
                                  ],
                                ),
                              )
                            : const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.transparent,
                              ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              navItems[index].imagePath,
                              width: 22,
                              height: 22,
                              color: Colors.white,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              navItems[index].label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),

      ],
    ),
  );
}
}

class _NavItem {
  final String imagePath;
  final String label;

  _NavItem({
    required this.imagePath,
    required this.label,
  });
}

/// TEMP MODULE PAGE
class ModulesPage extends StatelessWidget {
  const ModulesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text(
          "Home Page",
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
          ),
        ),
      ),
    );
  }
}
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text(
          "Home Page",
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
          ),
        ),
      ),
    );
  }
}
class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text(
          "Home Page",
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
          ),
        ),
      ),
    );
  }
}