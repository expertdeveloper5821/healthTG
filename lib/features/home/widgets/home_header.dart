import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:demo_p/features/home/provider/home_camera_provider.dart';
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});
String _getGreeting() {
  final hour = DateTime.now().hour;

  if (hour >= 5 && hour < 12) {
    return "Good Morning";
  } else if (hour >= 12 && hour < 17) {
    return "Good Afternoon";
  } else if (hour >= 17 && hour < 21) {
    return "Good Evening";
  } else {
    return "Good Night";
  }
}
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 166,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xff0E7AB5),
            Color(0xff0095DA),
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 18,
          ),
          child: Row(
          
            children: [
         
              Expanded(
                child: Column(
                mainAxisAlignment: MainAxisAlignment.center,

                  crossAxisAlignment: CrossAxisAlignment.start,
                  children:  [
                  Text(
  _getGreeting(),
  style: const TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w400,
  ),
),

                    SizedBox(height: 1),

                    Text(
                      "Mr. Karan",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const _ProfileCard(),
            ],
          ),
        ),
      ),
    );
  }
}
class _ProfileCard extends ConsumerWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(homeCameraProvider);
    return Container(
      width: 170,
      height: 61,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(70),
        color: Colors.white.withOpacity(.12),
        border: Border.all(
          color: Colors.white.withOpacity(.15),
          width: 1,
        ),
      ),
      child: Row(
        children: [
           const SizedBox(width: 4),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(.25),
            ),
            child: ClipOval(
              child: controller != null &&
                      controller.value.isInitialized
                  ? CameraPreview(controller)
                  : const Center(
                      child: SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                    ),
            ),
          ),

          const SizedBox(width: 4),

          Container(
            width: 105,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(50),
              border: Border.all(
                color: Colors.white.withOpacity(.25),
              ),
              color: Colors.white.withOpacity(.05),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                const Icon(
                  Icons.notifications_none,
                  color: Colors.white,
                  size: 22,
                ),

                Container(
                  width: 1,
                  height: 20,
                  color: Colors.white.withOpacity(.3),
                ),

                const Row(
                  children: [
                    Text(
                      "D4",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_sharp,
                      color: Colors.white,
                      size: 18,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}