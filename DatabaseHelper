
import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'game_roulette.db');

    _database = await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await _createUsersTable(db);
        await _createGamesTable(db);
        await _createFavoritesTable(db);

        await db.insert('users', {
          'id': 1,
          'username': 'legacy_user',
          'email': 'legacy@game-roulette.local',
          'password_hash': '',
          'salt': '',
          'is_legacy': 1,
        });

        final initialGames = {
          'Grand Theft Auto V': ['Action'],
          'Red Dead Redemption 2': ['Adventure'],
          'Phasmophobia': ['Horror', 'Multiplayer'],
          'Outlast Trials': ['Horror', 'Multiplayer'],
          'Overcooked 2': ['Multiplayer'],
          'Astroneer': ['Adventure', 'RPG', 'Multiplayer'],
        };

        final batch = db.batch();

        initialGames.forEach((name, categories) {
          batch.insert('games', {
            'name': name,
            'categories': jsonEncode(categories),
            'user_id': 1,
          });
        });

        await batch.commit(noResult: true);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await _migrateToVersion3(db);
        }
      },
    );

    return _database!;
  }

  static Future<void> _createUsersTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL,
        email TEXT NOT NULL COLLATE NOCASE UNIQUE,
        password_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        is_legacy INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _createGamesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE games (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE,
        categories TEXT NOT NULL,
        user_id INTEGER NOT NULL,
        UNIQUE(user_id, name)
      )
    ''');
  }

  static Future<void> _createFavoritesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE favorites (
        user_id INTEGER NOT NULL,
        game_name TEXT NOT NULL COLLATE NOCASE,
        PRIMARY KEY(user_id, game_name)
      )
    ''');
  }

  static Future<void> _migrateToVersion3(Database db) async {
    await _createUsersTable(db);

    await db.insert('users', {
      'id': 1,
      'username': 'legacy_user',
      'email': 'legacy@game-roulette.local',
      'password_hash': '',
      'salt': '',
      'is_legacy': 1,
    });

    await db.execute('ALTER TABLE games RENAME TO old_games');

    await _createGamesTable(db);

    await db.execute('''
      INSERT INTO games (id, name, categories, user_id)
      SELECT id, name, categories, 1 FROM old_games
    ''');

    await db.execute('DROP TABLE old_games');

    await db.execute('ALTER TABLE favorites RENAME TO old_favorites');

    await _createFavoritesTable(db);

    await db.execute('''
      INSERT INTO favorites (user_id, game_name)
      SELECT 1, game_name FROM old_favorites
    ''');

    await db.execute('DROP TABLE old_favorites');
  }

  // CREATE ACCOUNT
  Future<int> createAccount({
    required String username,
    required String email,
    required String passwordHash,
    required String salt,
  }) async {
    final db = await database;

    return await db.transaction((txn) async {
      final userId = await txn.insert('users', {
        'username': username.trim(),
        'email': email.trim().toLowerCase(),
        'password_hash': passwordHash,
        'salt': salt,
        'is_legacy': 0,
      });

      final existingUsers = await txn.rawQuery(
        'SELECT COUNT(*) AS total FROM users WHERE is_legacy = 0',
      );

      final total = existingUsers.first['total'] as int;

      // Transfer old games to the first registered account.
      if (total == 1) {
        await txn.update(
          'games',
          {'user_id': userId},
          where: 'user_id = 1',
        );

        await txn.update(
          'favorites',
          {'user_id': userId},
          where: 'user_id = 1',
        );

        await txn.delete(
          'users',
          where: 'id = 1 AND is_legacy = 1',
        );
      }

      return userId;
    });
  }

  // FIND USER BY EMAIL
  Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    final db = await database;

    final result = await db.query(
      'users',
      where: 'email = ? AND is_legacy = 0',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  // FIND USER BY ID
  Future<Map<String, dynamic>?> getUserById(int userId) async {
    final db = await database;

    final result = await db.query(
      'users',
      where: 'id = ? AND is_legacy = 0',
      whereArgs: [userId],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  // GET ALL GAMES FOR A USER
  Future<Map<String, List<String>>> getGames(int userId) async {
    final db = await database;

    final result = await db.query(
      'games',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'id ASC',
    );

    final Map<String, List<String>> games = {};

    for (final row in result) {
      games[row['name'] as String] = List<String>.from(
        jsonDecode(row['categories'] as String),
      );
    }

    return games;
  }

  // ADD GAME
  Future<void> insertGame(
      int userId,
      String name,
      String category,
      ) async {
    final db = await database;

    await db.insert('games', {
      'name': name.trim(),
      'categories': jsonEncode([category]),
      'user_id': userId,
    });
  }

  // UPDATE GAME
  Future<void> updateGame(
      int userId,
      String oldName,
      String newName,
      List<String> categories,
      ) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.update(
        'games',
        {
          'name': newName.trim(),
          'categories': jsonEncode(categories),
        },
        where: 'name = ? AND user_id = ?',
        whereArgs: [oldName, userId],
      );

      await txn.update(
        'favorites',
        {'game_name': newName.trim()},
        where: 'game_name = ? AND user_id = ?',
        whereArgs: [oldName, userId],
      );
    });
  }

  // DELETE GAME
  Future<void> deleteGame(int userId, String name) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete(
        'favorites',
        where: 'game_name = ? AND user_id = ?',
        whereArgs: [name, userId],
      );

      await txn.delete(
        'games',
        where: 'name = ? AND user_id = ?',
        whereArgs: [name, userId],
      );
    });
  }

  // GET FAVORITE GAMES
  Future<Set<String>> getFavoriteGames(int userId) async {
    final db = await database;

    final result = await db.query(
      'favorites',
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    return result
        .map((row) => row['game_name'] as String)
        .toSet();
  }

  // ADD GAME TO FAVORITES
  Future<void> addFavorite(int userId, String gameName) async {
    final db = await database;

    await db.insert(
      'favorites',
      {
        'user_id': userId,
        'game_name': gameName,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // REMOVE GAME FROM FAVORITES
  Future<void> removeFavorite(int userId, String gameName) async {
    final db = await database;

    await db.delete(
      'favorites',
      where: 'game_name = ? AND user_id = ?',
      whereArgs: [gameName, userId],
    );
  }
}
