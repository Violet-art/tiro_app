import 'package:flutter/material.dart';

import '../utils/constants.dart';

class ServiceCategories extends StatelessWidget {
  const ServiceCategories({super.key});

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Plumbing':
        return Icons.plumbing;
      case 'Electrical':
        return Icons.electrical_services;
      case 'Cleaning':
        return Icons.cleaning_services;
      case 'Painting':
        return Icons.format_paint;
      case 'Carpentry':
        return Icons.handyman;
      case 'Gardening':
        return Icons.grass;
      case 'Mechanics':
        return Icons.car_repair;
      case 'Beauty':
        return Icons.face;
      case 'Tutoring':
        return Icons.school;
      case 'Moving Services':
        return Icons.local_shipping;
      default:
        return Icons.miscellaneous_services;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Service Categories'),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(
          AppConstants.defaultPadding,
        ),
        gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.1,
        ),
        itemCount:
            AppConstants.serviceCategories.length,
        itemBuilder: (context, index) {
          final category =
              AppConstants.serviceCategories[index];

          return Card(
            elevation: 2,
            child: InkWell(
              borderRadius:
                  BorderRadius.circular(16),
              onTap: () {
                ScaffoldMessenger.of(context)
                    .showSnackBar(
                  SnackBar(
                    content: Text(
                      '$category selected',
                    ),
                  ),
                );
              },
              child: Padding(
                padding:
                    const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    Icon(
                      _getCategoryIcon(category),
                      size: 48,
                    ),

                    const SizedBox(height: 16),

                    Text(
                      category,
                      textAlign:
                          TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}