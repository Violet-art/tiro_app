import 'package:flutter/material.dart';

class QuotesComparison extends StatefulWidget {
  const QuotesComparison({super.key});

  @override
  State<QuotesComparison> createState() =>
      _QuotesComparisonState();
}

class _QuotesComparisonState
    extends State<QuotesComparison> {

  int? selectedQuote;

  final List<Map<String, dynamic>> quotes = [
    {
      'worker': 'John Plumbing',
      'rating': 4.8,
      'price': 500,
      'eta': '1 day',
      'experience': '5 years',
    },
    {
      'worker': 'Mike Services',
      'rating': 4.5,
      'price': 450,
      'eta': '2 days',
      'experience': '3 years',
    },
    {
      'worker': 'Sarah Repairs',
      'rating': 4.9,
      'price': 650,
      'eta': 'Same day',
      'experience': '8 years',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare Quotes'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: quotes.length,
        itemBuilder: (context, index) {
          final quote = quotes[index];
          final isSelected =
              selectedQuote == index;

          return Card(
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
            child: InkWell(
              borderRadius:
                  BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  selectedQuote = index;
                });
              },
              child: Padding(
                padding:
                    const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [

                    Row(
                      children: [
                        const CircleAvatar(
                          child: Icon(
                            Icons.person,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                            children: [
                              Text(
                                quote['worker'],
                                style:
                                    const TextStyle(
                                  fontSize: 18,
                                  fontWeight:
                                      FontWeight
                                          .bold,
                                ),
                              ),

                              Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    color:
                                        Colors.amber,
                                    size: 18,
                                  ),
                                  const SizedBox(
                                      width: 4),
                                  Text(
                                    quote[
                                            'rating']
                                        .toString(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        Text(
                          'BWP ${quote['price']}',
                          style:
                              const TextStyle(
                            fontSize: 20,
                            fontWeight:
                                FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'ETA: ${quote['eta']}',
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        const Icon(
                          Icons.work,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Experience: ${quote['experience']}',
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          ScaffoldMessenger.of(
                                  context)
                              .showSnackBar(
                            SnackBar(
                              content: Text(
                                'Selected ${quote['worker']}',
                              ),
                            ),
                          );
                        },
                        child: const Text(
                          'Select Worker',
                        ),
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