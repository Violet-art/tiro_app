import 'package:flutter/material.dart';
import 'worker_profile.dart';
import 'worker_list_screen.dart';

class ClientDashboard extends StatelessWidget {
  final Function(String) onNavigate;

  const ClientDashboard({
    super.key,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final featuredCategories = [
      {"name": "Plumbers", "icon": "🔧", "color": const Color(0xFFDBEAFE)},
      {"name": "Electricians", "icon": "⚡", "color": const Color(0xFFFEF9C3)},
      {"name": "Painters", "icon": "🎨", "color": const Color(0xFFE9D5FF)},
      {"name": "Carpenters", "icon": "🪚", "color": const Color(0xFFFED7AA)},
      {"name": "Gardeners", "icon": "🌱", "color": const Color(0xFFDCFCE7)},
      {"name": "Mechanics", "icon": "🔧", "color": const Color(0xFFFECACA)},
    ];

    final popularWorkers = [
      {
        "name": "Kgosi Modise",
        "profession": "Plumber",
        "rating": 4.8,
        "reviews": 127,
        "verified": true,
      },
      {
        "name": "Thato Serame",
        "profession": "Electrician",
        "rating": 4.9,
        "reviews": 203,
        "verified": true,
      },
      {
        "name": "Lesego Moeng",
        "profession": "Carpenter",
        "rating": 4.7,
        "reviews": 89,
        "verified": true,
      },
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),

      // HEADER
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 50, 20, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Find Workers",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          "Gaborone, Botswana",
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    Stack(
                      children: [
                        IconButton(
                          onPressed: () =>
                              onNavigate("notifications"),
                          icon: const Icon(Icons.notifications,
                              color: Colors.white),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFFF97316),
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      ],
                    )
                  ],
                ),

                const SizedBox(height: 10),

                // SEARCH
                GestureDetector(
                  onTap: () => onNavigate("categories"),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const TextField(
                      enabled: false,
                      decoration: InputDecoration(
                        hintText: "Search for workers or services...",
                        border: InputBorder.none,
                        icon: Icon(Icons.search),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // BODY
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Featured Services",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: featuredCategories.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                    ),
                    itemBuilder: (context, index) {
                      final item = featuredCategories[index];

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WorkerListScreen(category: item["name"] as String),
                            ),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: item["color"] as Color,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                item["icon"] as String,
                                style: const TextStyle(fontSize: 28),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                item["name"] as String,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    "Popular Workers",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Column(
                    children: popularWorkers.map((worker) {
                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WorkerProfile(
                                workerName: worker["name"] as String,
                                role: worker["profession"] as String,
                                rating: (worker["rating"] as num).toDouble(),
                                reviews: worker["reviews"] as int,
                              ),
                            ),
                          );
                        },
                        child: Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person),
                            ),
                            title: Row(
                              children: [
                                Text(worker["name"] as String),
                                const SizedBox(width: 5),
                                if (worker["verified"] == true)
                                  const Icon(Icons.check_circle,
                                      color: Colors.green, size: 16),
                              ],
                            ),
                            subtitle:
                                Text(worker["profession"] as String),
                            trailing: Column(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.star,
                                    color: Colors.orange, size: 16),
                                Text(
                                  "${worker["rating"]}",
                                  style: const TextStyle(fontSize: 12),
                                )
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),

      // BOTTOM NAV
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        selectedItemColor: const Color(0xFF22C55E),
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          if (index == 1) onNavigate("clientBookings");
          if (index == 2) onNavigate("notifications");
          if (index == 3) onNavigate("profile");
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today), label: "Bookings"),
          BottomNavigationBarItem(
              icon: Icon(Icons.notifications), label: "Notifications"),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}