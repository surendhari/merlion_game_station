import 'package:flutter/material.dart';
import 'package:merlion_game_station/colors.dart';
import 'package:merlion_game_station/consolebooking.dart';

class ps4 extends StatelessWidget {
  const ps4({super.key});
  @override
  Widget build(BuildContext context) {
    // ❌ Removed MaterialApp, just return the page directly
    return const PS4ChildConsolesPage();
  }
}
 
class PS4ChildConsolesPage extends StatefulWidget {
  const PS4ChildConsolesPage({super.key});
  @override
  State<PS4ChildConsolesPage> createState() => _PS4ChildConsolesPageState();
}

class _PS4ChildConsolesPageState extends State<PS4ChildConsolesPage> {
  final List<Map<String, dynamic>> ps4ChildConsoles = [
    {
      "id": 3,
      "console_name": "PS4-1",
      "limited_person": 4,
      "console_icon": "https://www.merliontek.com/demo_gamecenter/storage/icons/JBz46Uktquuj6hgQ2mMwahCc5Rbh0ZLuBrVx9gGT.png",
      "status": 1
    },
    {
      "id": 10,
      "console_name": "PS4-2",
      "limited_person": 4,
      "console_icon": "https://www.merliontek.com/demo_gamecenter/storage/icons/87WcARPpXUNF1PNVv0AlTS225IamSUmUySHqGiOe.png",
      "status": 1
    },
    {
      "id": 5,
      "console_name": "PS4-3",
      "limited_person": 2,
      "console_icon": "https://www.merliontek.com/demo_gamecenter/storage/icons/NF9ZvpS0UasZ1C5EkLCXWavDjFSBuxVABuwmWKhz.png",
      "status": 1
    },    
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: const Text(
          "PS4 Consoles",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context), // ✅ Back works correctly now
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: GridView.builder(
          itemCount: ps4ChildConsoles.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
            mainAxisExtent: 180,
          ),
          itemBuilder: (context, index) {
            final console = ps4ChildConsoles[index];
            return _ConsoleTile(
              title: console["console_name"],
              imagePath: console["console_icon"] ?? "assets/images/default_console_image.png",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ConsoleBookingPage(
                      consoleName: console["console_name"],
                      consoleId: console["id"].toString(),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ConsoleTile extends StatelessWidget {
  final String title;
  final String imagePath;
  final VoidCallback onTap;

  const _ConsoleTile({
    required this.title,
    required this.imagePath,
    required this.onTap,
    //super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isNetwork = imagePath.startsWith("http");

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.grey.shade800,
            ),
            child: Center(
              child: isNetwork
                  ? Image.network(
                      imagePath,
                      width: 55,
                      height: 55,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(
                            Icons.videogame_asset,
                            color: Colors.white,
                            size: 30,
                          ),
                    )
                  : Image.asset(
                      imagePath,
                      width: 55,
                      height: 55,
                      fit: BoxFit.contain,
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
