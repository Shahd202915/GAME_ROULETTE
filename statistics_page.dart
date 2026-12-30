
import 'package:flutter/material.dart';

const Color bgColor = Color(0xFF12111A);
const Color cardColor = Color(0xFF211D30);
const Color purpleColor = Color(0xFF8955D9);
const Color lightPurple = Color(0xFFB99AFF);

class StatisticsPage extends StatelessWidget {
  final List<String> games;
  final List<String> categories;
  final Map<String, List<String>> gameCategories;
  final Set<String> favoriteGames;

  const StatisticsPage({
    super.key,
    required this.games,
    required this.categories,
    required this.gameCategories,
    required this.favoriteGames,
  });

  @override
  Widget build(BuildContext context) {
    final totalGames = games.length;
    final totalFavorites = favoriteGames.length;
    final favoritePercentage = totalGames == 0
        ? 0.0
        : (totalFavorites / totalGames) * 100;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('Game Statistics'),
        backgroundColor: cardColor,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'YOUR GAME COLLECTION',
            style: TextStyle(
              color: lightPurple,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: _statCard(
                  'Total Games',
                  '$totalGames',
                  Icons.sports_esports,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  'Favorites',
                  '$totalFavorites',
                  Icons.favorite,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          _statCard(
            'Favorite Percentage',
            '${favoritePercentage.toStringAsFixed(1)}%',
            Icons.percent,
          ),

          const SizedBox(height: 28),

          const Text(
            'GAMES BY CATEGORY',
            style: TextStyle(
              color: lightPurple,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          ...categories.map((category) {
            final count = games.where((game) {
              return gameCategories[game]?.contains(category) ?? false;
            }).length;

            final percentage = totalGames == 0
                ? 0.0
                : count / totalGames;

            return Card(
              color: cardColor,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          category,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '$count games',
                          style: const TextStyle(
                            color: lightPurple,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: percentage,
                      backgroundColor: Colors.white12,
                      color: purpleColor,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${(percentage * 100).toStringAsFixed(1)}%',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: lightPurple, size: 28),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
