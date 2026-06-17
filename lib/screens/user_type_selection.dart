import 'package:flutter/material.dart';

import 'home_dashboard.dart';

class UserTypeSelection extends StatefulWidget {
  const UserTypeSelection({super.key});

  @override
  State<UserTypeSelection> createState() =>
      _UserTypeSelectionState();
}

class _UserTypeSelectionState
    extends State<UserTypeSelection> {

  String? selectedType;

  void _continue() {
    if (selectedType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please select a user type',
          ),
        ),
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const HomeDashboard(),
      ),
    );
  }

  Widget buildCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required String value,
  }) {
    final isSelected = selectedType == value;

    return InkWell(
      onTap: () {
        setState(() {
          selectedType = value;
        });
      },
      child: Card(
        elevation: isSelected ? 5 : 1,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected
                ? Theme.of(context)
                    .colorScheme
                    .primary
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [

              Icon(
                icon,
                size: 50,
              ),

              const SizedBox(height: 16),

              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose Account Type'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [

            const SizedBox(height: 20),

            const Text(
              'How would you like to use Tiro?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 30),

            buildCard(
              title: 'Customer',
              subtitle:
                  'Find trusted workers and post jobs.',
              icon: Icons.person_search,
              value: 'customer',
            ),

            const SizedBox(height: 16),

            buildCard(
              title: 'Worker',
              subtitle:
                  'Offer services and receive jobs.',
              icon: Icons.handyman,
              value: 'worker',
            ),

            const Spacer(),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _continue,
                child: const Text('Continue'),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}