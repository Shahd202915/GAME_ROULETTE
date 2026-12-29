
import 'package:flutter/material.dart';
import 'main.dart';

class GameDetailsPage extends StatelessWidget {
  final String gameName;
  final List<String> categories;

  const GameDetailsPage({
    super.key,
    required this.gameName,
    required this.categories,
  });

  @override
  Widget build(BuildContext context) {
    final imagePath = getGameImage(gameName);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Game Details',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF211D30),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              // GAME COVER
              Center(
                child: Container(
                  width: 210,
                  height: 280,
                  decoration: BoxDecoration(
                    color: const Color(0xFF211D30),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF8955D9),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8955D9)
                            .withValues(alpha: 0.25),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: imagePath.isNotEmpty
                        ? Image.asset(
                      imagePath,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.sports_esports,
                          size: 85,
                          color: Color(0xFFB99AFF),
                        );
                      },
                    )
                        : const Icon(
                      Icons.sports_esports,
                      size: 85,
                      color: Color(0xFFB99AFF),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              const Text(
                'GAME NAME',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                gameName,
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB99AFF),
                ),
              ),

              const SizedBox(height: 30),

              // GAME INFORMATION
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF211D30),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF39245B),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Color(0xFFB99AFF),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Game Information',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    const Text(
                      'Game Title',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      gameName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 22),

                    const Text(
                      'Categories',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: categories.map((category) {
                        return Chip(
                          label: Text(category),
                          backgroundColor:
                          const Color(0xFF39245B),
                          labelStyle: const TextStyle(
                            color: Color(0xFFB99AFF),
                            fontWeight: FontWeight.w600,
                          ),
                          side: BorderSide.none,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              // BACK BUTTON
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Back to Game Library'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8955D9),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
