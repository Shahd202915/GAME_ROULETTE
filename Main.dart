import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'database_helper.dart';
import 'game_details_page.dart';
import 'navigation_screen.dart';
import 'statistics_page.dart';

// COLORS
const Color backgroundColor = Color(0xFF12111A);
const Color cardColor = Color(0xFF211D30);
const Color purpleColor = Color(0xFF8955D9);
const Color lightPurple = Color(0xFFB99AFF);

// PASSWORD SECURITY
String generateSalt() {
  final random = Random.secure();
  final bytes = List<int>.generate(32, (_) => random.nextInt(256));
  return base64UrlEncode(bytes);
}

String hashPassword(String password, String salt) {
  final bytes = utf8.encode('$salt:$password');
  return sha256.convert(bytes).toString();
}

// GAME IMAGES
String getGameImage(String game) {
  switch (game.toLowerCase()) {
    case 'astroneer':
      return 'assets/images/Astroneer.jpg';
    case 'overcooked 2':
      return 'assets/images/overcooked2.jpg';
    case 'phasmophobia':
      return 'assets/images/phasmophobia.jpg';
    case 'red dead redemption 2':
      return 'assets/images/red dead redemption 2.jpg';
    case 'outlast trials':
    case 'the outlast trials':
      return 'assets/images/The_Outlast_Trials_cover.jpg';
    case 'grand theft auto v':
      return 'assets/images/Grand_Theft_Auto_V.png';
    default:
      return '';
  }
}

// MAIN FUNCTION - FIREBASE INITIALIZATION
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const GameRouletteApp());
}

// MAIN APP
class GameRouletteApp extends StatelessWidget {
  const GameRouletteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Game Roulette',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: backgroundColor,
        colorScheme: ColorScheme.fromSeed(
          seedColor: purpleColor,
          brightness: Brightness.dark,
        ),
      ),
      home: const SessionGate(),
    );
  }
}

// CHECK SAVED LOGIN SESSION
class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  Widget startScreen = const Scaffold(
    backgroundColor: backgroundColor,
    body: Center(
      child: CircularProgressIndicator(color: purpleColor),
    ),
  );

  @override
  void initState() {
    super.initState();
    checkSession();
  }

  Future<void> checkSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('remembered_user_id');

      if (userId != null) {
        final user = await DatabaseHelper.instance.getUserById(userId);

        if (!mounted) return;

        if (user != null) {
          setState(() {
            startScreen = MainAppScreen(user: user);
          });
        } else {
          await prefs.remove('remembered_user_id');

          if (!mounted) return;

          setState(() {
            startScreen = const AuthScreen();
          });
        }
      } else {
        if (!mounted) return;

        setState(() {
          startScreen = const AuthScreen();
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        startScreen = const AuthScreen();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return startScreen;
  }
}

// LOGIN AND SIGN UP
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final usernameController = TextEditingController();

  bool isSignUp = false;
  bool isLoading = false;
  bool hidePassword = true;
  bool rememberMe = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    usernameController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: cardColor,
      ),
    );
  }


  Future<void> submit() async {
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;
    final username = usernameController.text.trim();

    if (email.isEmpty ||
        password.isEmpty ||
        (isSignUp && username.isEmpty)) {
      showMessage('Please fill in all fields.');
      return;
    }

    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Please enter a valid email address.');
      return;
    }

    if (password.length < 6) {
      showMessage('Password must be at least 6 characters.');
      return;
    }

    setState(() => isLoading = true);

    try {
      final db = DatabaseHelper.instance;
      final auth = FirebaseAuth.instance;

      if (isSignUp) {
        // CREATE ACCOUNT USING FIREBASE
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final firebaseUser = credential.user;

        if (firebaseUser == null) {
          throw Exception('Firebase account could not be created.');
        }

        await firebaseUser.updateDisplayName(username);
        await FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .set({
          'username': username,
          'email': email,
          'role': 'user',
          'createdAt': FieldValue.serverTimestamp(),
        }
        );

        // CHECK IF A LOCAL PROFILE ALREADY EXISTS
        Map<String, dynamic>? localUser =
        await db.getUserByEmail(email);

        // CREATE LOCAL PROFILE IF NEEDED
        if (localUser == null) {
          final salt = generateSalt();
          final passwordHash = hashPassword(password, salt);

          final userId = await db.createAccount(
            username: username,
            email: email,
            passwordHash: passwordHash,
            salt: salt,
          );

          localUser = await db.getUserById(userId);
        }

        if (localUser != null && mounted) {
          await openUser(localUser, remember: false);
        } else {
          showMessage('Account created, but local profile could not be loaded. Please log in.');
        }
      } else {
        // LOGIN USING FIREBASE FIRST
        try {
          final credential = await auth.signInWithEmailAndPassword(
            email: email,
            password: password,
          );

          if (credential.user == null) {
            throw Exception('Login failed.');
          }

          // FIND LOCAL PROFILE
          Map<String, dynamic>? localUser =
          await db.getUserByEmail(email);

          // CREATE LOCAL PROFILE IF IT DOES NOT EXIST
          if (localUser == null) {
            final salt = generateSalt();
            final passwordHash = hashPassword(password, salt);

            final userId = await db.createAccount(
              username: credential.user!.displayName ?? email.split('@')[0],
              email: email,
              passwordHash: passwordHash,
              salt: salt,
            );

            localUser = await db.getUserById(userId);
          }

          if (localUser != null && mounted) {
            await openUser(localUser, remember: rememberMe);
          } else {
            showMessage('Could not load your account profile.');
          }
        } on FirebaseAuthException catch (e) {
          // OLD LOCAL ACCOUNTS: FALLBACK TO SQLITE
          if (e.code == 'user-not-found') {
            final localUser = await db.getUserByEmail(email);

            if (localUser == null) {
              showMessage('Account not found. Please sign up.');
            } else {
              final salt = localUser['salt'] as String;
              final savedHash = localUser['password_hash'] as String;
              final enteredHash = hashPassword(password, salt);

              if (savedHash != enteredHash) {
                showMessage('Incorrect password.');
              } else if (mounted) {
                await openUser(localUser, remember: rememberMe);
              }
            }
          } else if (e.code == 'wrong-password' ||
              e.code == 'invalid-credential') {
            showMessage('Incorrect email or password.');
          } else if (e.code == 'too-many-requests') {
            showMessage('Too many attempts. Please try again later.');
          } else if (e.code == 'network-request-failed') {
            showMessage('Please check your internet connection.');
          } else {
            showMessage('Login error: ${e.message ?? e.code}');
          }
        }
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        showMessage('This email is already registered. Please log in.');
      } else if (e.code == 'invalid-email') {
        showMessage('Please enter a valid email address.');
      } else if (e.code == 'weak-password') {
        showMessage('Password is too weak. Use at least 6 characters.');
      } else if (e.code == 'network-request-failed') {
        showMessage('Please check your internet connection.');
      } else {
        showMessage('Authentication error: ${e.message ?? e.code}');
      }
    } catch (e) {
      showMessage('An error occurred: $e');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }



  Future<void> openUser(
      Map<String, dynamic> user, {
        required bool remember,
      }) async {
    final prefs = await SharedPreferences.getInstance();

    if (remember) {
      await prefs.setInt('remembered_user_id', user['id'] as int);
    } else {
      await prefs.remove('remembered_user_id');
    }

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => MainAppScreen(user: user),
      ),
    );
  }

  // CUSTOM INPUT FIELD
  Widget buildInput({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    bool isPassword = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: isPassword && hidePassword,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54),
        prefixIcon: Icon(icon, color: lightPurple),
        filled: true,
        fillColor: backgroundColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(
            color: Colors.white.withValues(alpha: 0.10),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: purpleColor,
            width: 1.7,
          ),
        ),
        suffixIcon: isPassword
            ? IconButton(
          onPressed: () {
            setState(() {
              hidePassword = !hidePassword;
            });
          },
          icon: Icon(
            hidePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            color: Colors.white54,
          ),
        )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF211633),
              backgroundColor,
              Color(0xFF171323),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 25,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: [
                    // LOGO
                    Container(
                      width: 105,
                      height: 105,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF56358A),
                            Color(0xFF251936),
                          ],
                        ),
                        border: Border.all(
                          color: purpleColor,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: purpleColor.withValues(alpha: 0.35),
                            blurRadius: 28,
                            spreadRadius: 3,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.casino_rounded,
                        size: 58,
                        color: lightPurple,
                      ),
                    ),

                    const SizedBox(height: 22),

                    const Text(
                      'GAME ROULETTE',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: lightPurple,
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Your next game starts here!',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 35),

                    // AUTH CARD
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFF56358A),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 25,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            isSignUp
                                ? 'CREATE ACCOUNT'
                                : 'WELCOME BACK',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                              color: lightPurple,
                            ),
                          ),

                          const SizedBox(height: 9),

                          Text(
                            isSignUp
                                ? 'Create your account and start playing.'
                                : 'Login to continue your gaming journey.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 28),

                          if (isSignUp) ...[
                            buildInput(
                              label: 'Username',
                              icon: Icons.person_outline,
                              controller: usernameController,
                            ),
                            const SizedBox(height: 17),
                          ],

                          buildInput(
                            label: 'Email Address',
                            icon: Icons.email_outlined,
                            controller: emailController,
                            keyboardType: TextInputType.emailAddress,
                          ),

                          const SizedBox(height: 17),

                          buildInput(
                            label: 'Password',
                            icon: Icons.lock_outline,
                            controller: passwordController,
                            isPassword: true,
                          ),

                          // REMEMBER ME
                          if (!isSignUp) ...[
                            const SizedBox(height: 10),
                            CheckboxListTile(
                              value: rememberMe,
                              onChanged: isLoading
                                  ? null
                                  : (value) {
                                setState(() {
                                  rememberMe = value ?? false;
                                });
                              },
                              activeColor: purpleColor,
                              checkColor: Colors.white,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity:
                              ListTileControlAffinity.leading,
                              title: const Text(
                                'Remember Me',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 18),

                          // MAIN BUTTON
                          SizedBox(
                            height: 53,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: purpleColor,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor:
                                purpleColor.withValues(alpha: 0.5),
                                elevation: 5,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                width: 23,
                                height: 23,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                                  : Text(
                                isSignUp
                                    ? 'CREATE ACCOUNT'
                                    : 'LOGIN',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          Row(
                            children: [
                              Expanded(
                                child: Divider(
                                  color: Colors.white.withValues(alpha: 0.15),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'OR',
                                  style: TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(
                                  color: Colors.white.withValues(alpha: 0.15),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          // SWITCH LOGIN / SIGNUP
                          OutlinedButton(
                            onPressed: () {
                              setState(() {
                                isSignUp = !isSignUp;
                                hidePassword = true;
                                rememberMe = false;
                              });
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: lightPurple,
                              side: const BorderSide(
                                color: purpleColor,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 15,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: Text(
                              isSignUp
                                  ? 'ALREADY HAVE AN ACCOUNT? LOGIN'
                                  : "DON'T HAVE AN ACCOUNT? SIGN UP",
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    const Text(
                      'PIXELPLAY TECHNOLOGIES',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 7),

                    const Text(
                      'Version 1.0.0',
                      style: TextStyle(
                        color: Colors.white30,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
// MAIN USER SCREEN
class MainAppScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const MainAppScreen({
    super.key,
    required this.user,
  });

  @override
  State<MainAppScreen> createState() => _MainAppScreenState();
}

class _MainAppScreenState extends State<MainAppScreen> {
  Map<String, List<String>> gameCategories = {};
  Set<String> favoriteGames = {};
  bool isLoading = true;

  int get userId => widget.user['id'] as int;
  String get username => widget.user['username'] as String;
  String get email => widget.user['email'] as String;

  final List<String> categories = [
    'Action',
    'Adventure',
    'Horror',
    'RPG',
    'Multiplayer',
  ];

  List<String> get games => gameCategories.keys.toList();

  @override
  void initState() {
    super.initState();
    loadGames();
  }

  Future<void> loadGames() async {
    try {
      final loadedGames =
      await DatabaseHelper.instance.getGames(userId);

      final loadedFavorites =
      await DatabaseHelper.instance.getFavoriteGames(userId);

      if (!mounted) return;

      setState(() {
        gameCategories = loadedGames;
        favoriteGames = loadedFavorites;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      showMessage('Error loading games: $e');
    }
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ADD GAME
  Future<void> addGame() async {
    final nameController = TextEditingController();
    String selectedCategory = categories.first;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: cardColor,
              title: const Text('Add New Game'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Game Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(),
                    ),
                    items: categories.map((category) {
                      return DropdownMenuItem(
                        value: category,
                        child: Text(category),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          selectedCategory = value;
                        });
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, true),
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != true) {
      nameController.dispose();
      return;
    }

    final name = nameController.text.trim();
    nameController.dispose();

    if (name.isEmpty) return;

    if (games.any(
          (game) => game.toLowerCase() == name.toLowerCase(),
    )) {
      showMessage('This game already exists!');
      return;
    }

    try {
      await DatabaseHelper.instance.insertGame(
        userId,
        name,
        selectedCategory,
      );

      if (!mounted) return;

      setState(() {
        gameCategories[name] = [selectedCategory];
      });

      showMessage('Game added successfully!');
    } catch (e) {
      showMessage('Error adding game: $e');
    }
  }

  // EDIT GAME
  Future<void> editGame(String oldName) async {
    final nameController = TextEditingController(text: oldName);

    List<String> selectedCategories =
    List<String>.from(gameCategories[oldName] ?? []);

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: cardColor,
              title: const Text('Edit Game'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Game Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Select Categories',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    ...categories.map((category) {
                      return CheckboxListTile(
                        value: selectedCategories.contains(category),
                        title: Text(category),
                        activeColor: purpleColor,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (checked) {
                          setDialogState(() {
                            if (checked == true) {
                              selectedCategories.add(category);
                            } else {
                              selectedCategories.remove(category);
                            }
                          });
                        },
                      );
                    }),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, true),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != true) {
      nameController.dispose();
      return;
    }

    final newName = nameController.text.trim();
    nameController.dispose();

    if (newName.isEmpty || selectedCategories.isEmpty) {
      showMessage('Enter a name and select at least one category.');
      return;
    }

    final duplicate = games.any(
          (game) =>
      game.toLowerCase() == newName.toLowerCase() &&
          game != oldName,
    );

    if (duplicate) {
      showMessage('This game name already exists!');
      return;
    }

    try {
      await DatabaseHelper.instance.updateGame(
        userId,
        oldName,
        newName,
        selectedCategories,
      );

      if (!mounted) return;

      setState(() {
        gameCategories.remove(oldName);
        gameCategories[newName] = selectedCategories;

        if (favoriteGames.remove(oldName)) {
          favoriteGames.add(newName);
        }
      });

      showMessage('Game updated successfully!');
    } catch (e) {
      showMessage('Error updating game: $e');
    }
  }

  // DELETE GAME
  Future<void> deleteGame(String game) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardColor,
          title: const Text('Delete Game'),
          content: Text('Are you sure you want to delete "$game"?'),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
              ),
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      await DatabaseHelper.instance.deleteGame(userId, game);

      if (!mounted) return;

      setState(() {
        gameCategories.remove(game);
        favoriteGames.remove(game);
      });

      showMessage('Game deleted successfully!');
    } catch (e) {
      showMessage('Error deleting game: $e');
    }
  }

  // FAVORITES
  Future<void> toggleFavorite(String game) async {
    final wasFavorite = favoriteGames.contains(game);

    setState(() {
      if (wasFavorite) {
        favoriteGames.remove(game);
      } else {
        favoriteGames.add(game);
      }
    });

    try {
      if (wasFavorite) {
        await DatabaseHelper.instance.removeFavorite(userId, game);
      } else {
        await DatabaseHelper.instance.addFavorite(userId, game);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        if (wasFavorite) {
          favoriteGames.add(game);
        } else {
          favoriteGames.remove(game);
        }
      });

      showMessage('Error updating favorite: $e');
    }
  }

  void showGameDetails(String game) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameDetailsPage(
          gameName: game,
          categories: List<String>.from(
            gameCategories[game] ?? [],
          ),
        ),
      ),
    );
  }

  Widget buildGameCard(String game) {
    final imagePath = getGameImage(game);
    final isFavorite = favoriteGames.contains(game);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF39245B)),
      ),
      child: ListTile(
        onTap: () => showGameDetails(game),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 5,
        ),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 55,
            height: 55,
            child: imagePath.isNotEmpty
                ? Image.asset(
              imagePath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.sports_esports,
                color: lightPurple,
              ),
            )
                : const Icon(
              Icons.sports_esports,
              color: lightPurple,
            ),
          ),
        ),
        title: Text(
          game,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          (gameCategories[game] ?? []).join(' • '),
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 12,
          ),
        ),
        trailing: Wrap(
          spacing: 0,
          children: [
            IconButton(
              tooltip: 'Favorite',
              onPressed: () => toggleFavorite(game),
              icon: Icon(
                isFavorite ? Icons.favorite : Icons.favorite_border,
                color: isFavorite ? Colors.pinkAccent : Colors.white54,
              ),
            ),
            IconButton(
              tooltip: 'Edit',
              onPressed: () => editGame(game),
              icon: const Icon(
                Icons.edit_outlined,
                color: lightPurple,
              ),
            ),
            IconButton(
              tooltip: 'Delete',
              onPressed: () => deleteGame(game),
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.redAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }


  // LOGOUT
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('remembered_user_id');

    if (FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const AuthScreen(),
      ),
          (route) => false,
    );
  }

  // MAIN APP BUILD
  @override
  Widget build(BuildContext context) {
    return NavigationScreen(
      homePage: HomePage(
        games: games,
        categories: categories,
        gameCategories: gameCategories,
        username: username,
        isLoading: isLoading,
      ),
      libraryPage: GameLibraryPage(
        games: games,
        categories: categories,
        gameCategories: gameCategories,
        favoriteGames: favoriteGames,
        isLoading: isLoading,
        onAdd: addGame,
        onEdit: editGame,
        onDelete: deleteGame,
        buildGameCard: buildGameCard,
      ),
      favoritesPage: FavoritesPage(
        games: favoriteGames.toList(),
        isLoading: isLoading,
        buildGameCard: buildGameCard,
      ),

      settingsPage: SettingsPage(
        username: username,
        email: email,
        onLogout: logout,
        onAdmin: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminDashboardPage(),
            ),
          );
        },
      ),
      statisticsPage: StatisticsPage(
        games: games,
        categories: categories,
        gameCategories: gameCategories,
        favoriteGames: favoriteGames,
      ),
    );
  }
}

// HOME PAGE


// HOME PAGE
class HomePage extends StatefulWidget {
  final List<String> games;
  final List<String> categories;
  final Map<String, List<String>> gameCategories;
  final String username;
  final bool isLoading;

  const HomePage({
    super.key,
    required this.games,
    required this.categories,
    required this.gameCategories,
    required this.username,
    required this.isLoading,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late AnimationController spinController;

  String selectedGame = 'Ready to Play?';
  String? selectedCategory;
  bool isSpinning = false;

  List<String> spinGames = [];
  String? spinWinner;
  int lastSpinStep = -1;

  @override
  void initState() {
    super.initState();
    spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    );
    spinController.addListener(updateRoulette);
  }

  @override
  void dispose() {
    spinController.dispose();
    super.dispose();
  }

  void updateRoulette() {
    if (spinGames.isEmpty) return;

    final progress = Curves.easeOutCubic.transform(
      spinController.value,
    );

    const totalSteps = 24;
    final currentStep = (progress * totalSteps).floor();

    if (currentStep != lastSpinStep && currentStep < totalSteps) {
      lastSpinStep = currentStep;

      if (mounted) {
        setState(() {
          selectedGame = spinGames[currentStep % spinGames.length];
        });
      }
    }

    if (spinController.isCompleted && mounted) {
      setState(() {
        selectedGame = spinWinner ?? selectedGame;
        isSpinning = false;
      });
    }
  }

  void spinRoulette() {
    final availableGames = widget.games.where((game) {
      return selectedCategory == null ||
          (widget.gameCategories[game] ?? [])
              .contains(selectedCategory);
    }).toList();

    if (availableGames.isEmpty) return;
    if (isSpinning) return;

    final random = Random();
    spinGames = List<String>.from(availableGames);
    spinWinner = availableGames[
    random.nextInt(availableGames.length)
    ];
    lastSpinStep = -1;

    setState(() => isSpinning = true);
    spinController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GAME ROULETTE',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                        color: lightPurple,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'PixelPlay Technologies',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                CircleAvatar(
                  backgroundColor: Color(0xFF39245B),
                  child: Icon(
                    Icons.videogame_asset,
                    color: lightPurple,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            Text(
              'Welcome Back, ${widget.username}!',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Ready to discover your next game?',
              style: TextStyle(color: Colors.white60),
            ),

            const SizedBox(height: 25),

            // ROULETTE
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF39245B),
                    Color(0xFF211D30),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: purpleColor),
                boxShadow: [
                  BoxShadow(
                    color: purpleColor.withValues(alpha: 0.18),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Text(
                    'LET THE ROULETTE DECIDE!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                      color: lightPurple,
                    ),
                  ),

                  const SizedBox(height: 20),

                  AnimatedBuilder(
                    animation: spinController,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: isSpinning
                            ? spinController.value * pi * 10
                            : 0,
                        child: child,
                      );
                    },
                    child: const Icon(
                      Icons.casino,
                      size: 75,
                      color: lightPurple,
                    ),
                  ),

                  const SizedBox(height: 15),

                  Text(
                    selectedGame,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 22),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: isSpinning || widget.isLoading
                          ? null
                          : spinRoulette,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(
                        isSpinning ? 'SPINNING...' : 'SPIN NOW',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: purpleColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            const Text(
              'Your Game Collection',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              '${widget.games.length} games available',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Choose a category',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.categories.map((category) {
                final selected = selectedCategory == category;

                return ChoiceChip(
                  label: Text(category),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      selectedCategory =
                      selected ? null : category;
                      selectedGame = 'Ready to Play?';
                    });
                  },
                  selectedColor: purpleColor,
                  backgroundColor: cardColor,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : lightPurple,
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 25),

            if (widget.isLoading)
              const Center(
                child: CircularProgressIndicator(
                  color: purpleColor,
                ),
              )
            else if (widget.games.isEmpty)
              const Center(
                child: Text(
                  'No games available yet.',
                  style: TextStyle(color: Colors.white54),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.sports_esports,
                      color: lightPurple,
                      size: 35,
                    ),
                    SizedBox(width: 15),
                    Expanded(
                      child: Text(
                        'Open Game Library to manage your games.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// GAME LIBRARY
class GameLibraryPage extends StatefulWidget {
  final List<String> games;
  final List<String> categories;
  final Map<String, List<String>> gameCategories;
  final Set<String> favoriteGames;
  final bool isLoading;
  final VoidCallback onAdd;
  final Function(String) onEdit;
  final Function(String) onDelete;
  final Widget Function(String) buildGameCard;

  const GameLibraryPage({
    super.key,
    required this.games,
    required this.categories,
    required this.gameCategories,
    required this.favoriteGames,
    required this.isLoading,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.buildGameCard,
  });

  @override
  State<GameLibraryPage> createState() => _GameLibraryPageState();
}

class _GameLibraryPageState extends State<GameLibraryPage> {
  final TextEditingController searchController =
  TextEditingController();

  String searchQuery = '';
  String? selectedCategory;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<String> get filteredGames {
    return widget.games.where((game) {
      final matchesSearch = game
          .toLowerCase()
          .contains(searchQuery.toLowerCase());

      final matchesCategory = selectedCategory == null ||
          (widget.gameCategories[game] ?? [])
              .contains(selectedCategory);

      return matchesSearch && matchesCategory;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Game Library',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: lightPurple,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Manage and explore your games',
              style: TextStyle(color: Colors.white54),
            ),

            const SizedBox(height: 22),

            // SEARCH GAMES
            TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search games...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: lightPurple,
                ),

                // CLEAR SEARCH BUTTON
                suffixIcon: searchQuery.isNotEmpty
                    ? IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white54,
                  ),
                  onPressed: () {
                    searchController.clear();
                    setState(() {
                      searchQuery = '';
                    });
                  },
                )
                    : null,

                filled: true,
                fillColor: cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: widget.onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Add New Game'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: purpleColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 22),

            const Text(
              'Filter by category',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 10),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: selectedCategory == null,
                  onSelected: (_) {
                    setState(() {
                      selectedCategory = null;
                    });
                  },
                  selectedColor: purpleColor,
                ),

                ...widget.categories.map((category) {
                  return ChoiceChip(
                    label: Text(category),
                    selected: selectedCategory == category,
                    onSelected: (_) {
                      setState(() {
                        selectedCategory =
                        selectedCategory == category
                            ? null
                            : category;
                      });
                    },
                    selectedColor: purpleColor,
                  );
                }),
              ],
            ),

            const SizedBox(height: 22),

            Text(
              'All Games (${filteredGames.length})',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 15),

            if (widget.isLoading)
              const Center(
                child: CircularProgressIndicator(
                  color: purpleColor,
                ),
              )
            else if (filteredGames.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(25),
                  child: Text(
                    'No games found.',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
              )
            else
              ...filteredGames.map(widget.buildGameCard),
          ],
        ),
      ),
    );
  }
}

// FAVORITES PAGE
class FavoritesPage extends StatelessWidget {
  final List<String> games;
  final bool isLoading;
  final Widget Function(String) buildGameCard;

  const FavoritesPage({
    super.key,
    required this.games,
    required this.isLoading,
    required this.buildGameCard,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'My Favorites',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: lightPurple,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Your favorite games in one place',
              style: TextStyle(color: Colors.white54),
            ),

            const SizedBox(height: 25),

            if (isLoading)
              const Center(
                child: CircularProgressIndicator(
                  color: purpleColor,
                ),
              )
            else if (games.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.favorite_border,
                        size: 65,
                        color: lightPurple,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'No Favorites Yet',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Add games to your favorites from the Game Library.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
                Text(
                  '${games.length} favorite games',
                  style: const TextStyle(color: Colors.white54),
                ),
                const SizedBox(height: 15),
                ...games.map(buildGameCard),
              ],
          ],
        ),
      ),
    );
  }
}

// SETTINGS PAGE
class SettingsPage extends StatelessWidget {
  final String username;
  final String email;
  final VoidCallback onLogout;
  final VoidCallback onAdmin;

  const SettingsPage({
    super.key,
    required this.username,
    required this.email,
    required this.onLogout,
    required this.onAdmin,
  });

  Widget settingItem(
      IconData icon,
      String title,
      String subtitle,
      ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF39245B)),
      ),
      child: Row(
        children: [
          Icon(icon, color: lightPurple, size: 28),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Settings',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: lightPurple,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Your account and application information',
              style: TextStyle(color: Colors.white54),
            ),

            const SizedBox(height: 25),

            // USER PROFILE
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: purpleColor),
              ),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 35,
                    backgroundColor: Color(0xFF39245B),
                    child: Icon(
                      Icons.person,
                      size: 38,
                      color: lightPurple,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    username,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    email,
                    style: const TextStyle(color: Colors.white54),
                  ),
                ],
              ),
            ),

const SizedBox(height: 20),

SizedBox(
width: double.infinity,
height: 48,
child: ElevatedButton.icon(
onPressed: onAdmin,
icon: const Icon(Icons.admin_panel_settings),
label: const Text('ADMIN DASHBOARD'),
style: ElevatedButton.styleFrom(
backgroundColor: purpleColor,
foregroundColor: Colors.white,
),
),
),

const SizedBox(height: 12),


const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      backgroundColor: cardColor,
                      title: const Text('Logout'),
                      content: const Text(
                        'Are you sure you want to log out?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () =>
                              Navigator.pop(dialogContext, false),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: () =>
                              Navigator.pop(dialogContext, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                          ),
                          child: const Text('Logout'),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) onLogout();
                },
                icon: const Icon(Icons.logout),
                label: const Text('LOGOUT'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 30),

            Center(
              child: Container(
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: purpleColor),
                ),
                child: const Icon(
                  Icons.casino,
                  color: lightPurple,
                  size: 65,
                ),
              ),
            ),

            const SizedBox(height: 18),

            const Center(
              child: Text(
                'GAME ROULETTE',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: lightPurple,
                  letterSpacing: 1.5,
                ),
              ),
            ),

            const Center(
              child: Text(
                'Version 1.0.0',
                style: TextStyle(color: Colors.white54),
              ),
            ),

            const SizedBox(height: 30),

            settingItem(
              Icons.info_outline,
              'About Application',
              'Game Roulette helps you choose your next game.',
            ),

            settingItem(
              Icons.business,
              'Developer',
              'PixelPlay Technologies',
            ),

            settingItem(
              Icons.school,
              'Project',
              'Mobile Application Development',
            ),

            settingItem(
              Icons.palette_outlined,
              'Application Theme',
              'Dark Gaming - Purple Neon',
            ),

            const SizedBox(height: 20),

            const Center(
              child: Text(
                'Thank you for using Game Roulette!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: lightPurple,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in with an admin account.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF12111A),
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        backgroundColor: const Color(0xFF211D30),
      ),
      body: FutureBuilder(
        future: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get(),
        builder: (context, adminSnapshot) {
          if (adminSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final emailHash = sha256
              .convert(
            utf8.encode(user.email?.trim().toLowerCase() ?? ''),
          )
              .toString();

          if (emailHash !=
              'f6342b131bb6307d70845a0a9b7d7b6337142ed700787fc72cae1737963af059') {
            return const Center(
              child: Text(
                'Access denied. Admin only.',
                style: TextStyle(color: Colors.redAccent),
              ),
            );
          }

          return StreamBuilder(
            stream: FirebaseFirestore.instance
                .collection('users')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text('Error: ${snapshot.error}'),
                );
              }

              final users = snapshot.data?.docs ?? [];

              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Users: ${users.length}',
                      style: const TextStyle(
                        color: lightPurple,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.builder(
                        itemCount: users.length,
                        itemBuilder: (context, index) {
                          final data = users[index].data();

                          return Card(
                            color: cardColor,
                            child: ListTile(
                              leading: const Icon(
                                Icons.person,
                                color: lightPurple,
                              ),
                              title: Text(
                                data['username'] ?? 'Unknown',
                              ),
                              subtitle: Text(
                                data['email'] ?? '',
                              ),
                              trailing: Text(
                                data['role'] ?? 'user',
                                style: const TextStyle(
                                  color: lightPurple,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
