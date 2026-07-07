import 'package:flutter/material.dart';

class UpcomingSchedulesSection extends StatelessWidget {
  const UpcomingSchedulesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final items = _schedules();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        /// HEADER
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                "Upcoming Schedules",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontFamily: 'Inter',
                ),
              ),
              Text(
                "View all",
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        /// CARDS LIST
        SizedBox(
          height: 160,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 11),
            itemBuilder: (context, index) {
              final item = items[index];
              return _ScheduleCard(item: item);
            },
          ),
        ),
      ],
    );
  }

  static List<Map<String, dynamic>> _schedules() => [
        {
          "title": "Rush - Gesture racing ga...",
          "subtitle": "Started 10 min ago",
           "date": DateTime.now(),
          "image": "assets/Images/png/rush_game.png",
          "tag": "Live now",
          "tagColor": Colors.red,
        },
        {
          "title": "Grill Game - Make your o...",
          "subtitle": "11:00 AM",
           "date": DateTime.now(),
          "image": "assets/Images/png/memory_game.png",
          "tag": "Tuesday",
          "tagColor": Colors.blue,
        },
        {
          "title": "Elephant - Silhou...",
          "subtitle": "6:00 PM",
           "date": DateTime.now(),
          "image": "assets/Images/png/elephant_game.png",
          "tag": "In 2h",
          "tagColor": Colors.lightBlue,
        },
      ];
}

class _ScheduleCard extends StatelessWidget {
  final Map<String, dynamic> item;

  const _ScheduleCard({required this.item});

  String _formatDate(DateTime date) {
  const months = [
    "Jan", "Feb", "Mar", "Apr", "May", "Jun",
    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
  ];

  final monthYear = "${months[date.month - 1]} ${date.year}";

  final now = DateTime.now();

  final isToday =
      date.year == now.year &&
      date.month == now.month &&
      date.day == now.day;

  if (isToday) {
    return "Today, $monthYear";
  }

  return monthYear;
}
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 153,
      height: 146,
      decoration: BoxDecoration(
        color: const Color(0xFF1C1F21),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0x330094DA), // #0094DA4D
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// IMAGE
          Stack(
            children: [
             SizedBox(
  height: 94,
  width: double.infinity,
  child: ClipRRect(
    borderRadius: const BorderRadius.only(
      topLeft: Radius.circular(10),
      topRight: Radius.circular(10),
    ),
    child: Image.asset(
      item["image"],
      width: double.infinity,
      height: 94,
      fit: BoxFit.cover,
    ),
  ),
),

              /// TAG
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: item["tagColor"],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item["tag"],
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          /// TEXT
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item["title"],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                  /// DATE (NEW)
      Text(
        _formatDate(item["date"]),
       style: const TextStyle(
                    fontSize: 7,
                    color: Color(0XFF818181),
                  ),
      ),

      const SizedBox(height: 3),
                Text(
                  item["subtitle"],
                  style: const TextStyle(
                    fontSize: 7,
                    color: Color(0XFF818181),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}