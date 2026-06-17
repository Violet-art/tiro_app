import 'package:flutter/material.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notifications = [
      {
        'title': 'New Quote Received',
        'message':
            'John Plumbing submitted a quote for your job.',
        'icon': Icons.attach_money,
        'color': Colors.green,
      },
      {
        'title': 'Booking Confirmed',
        'message':
            'Your booking with Sarah Cleaning is confirmed.',
        'icon': Icons.calendar_today,
        'color': Colors.blue,
      },
      {
        'title': 'New Message',
        'message':
            'You have a new message from Mike Electrician.',
        'icon': Icons.chat,
        'color': Colors.orange,
      },
      {
        'title': 'Job Completed',
        'message':
            'Please rate your recent service.',
        'icon': Icons.check_circle,
        'color': Colors.purple,
      },
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: notifications.isEmpty
          ? const Center(
              child: Text(
                'No notifications available',
              ),
            )
          : ListView.builder(
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notification =
                    notifications[index];

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          notification['color']
                              as Color,
                      child: Icon(
                        notification['icon']
                            as IconData,
                        color: Colors.white,
                      ),
                    ),
                    title: Text(
                      notification['title']
                          as String,
                      style: const TextStyle(
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      notification['message']
                          as String,
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                    ),
                    onTap: () {
                      // Open notification details
                    },
                  ),
                );
              },
            ),
    );
  }
}