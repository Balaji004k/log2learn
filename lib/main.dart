import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // ✅ Needed for kIsWeb
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'screens/main_screen.dart'; 
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/log_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/progress_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyDOACqXf0ZsorbvQlOYVnsqArPMt_fpKRE",
        authDomain: "log2learn-acd62.firebaseapp.com",
        projectId: "log2learn-acd62",
        storageBucket: "log2learn-acd62.appspot.com",
        messagingSenderId: "1070182335757",
        appId: "1:1070182335757:web:37ca9e5da488a8493adc44",
      ),
    );
  } else {
    await Firebase.initializeApp();
  }

  runApp(Log2LearnApp());
}

class Log2LearnApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Log2Learn',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        scaffoldBackgroundColor: Colors.grey[50],
        appBarTheme: AppBarTheme(
          elevation: 0,
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
          centerTitle: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(15),
            ),
          ),
        ),
        cardTheme: CardThemeData( // ✅ Fixed this line
          elevation: 2,
          margin: EdgeInsets.all(8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: Colors.deepPurple,
          elevation: 4,
        ),
      ),
      home: AuthWrapper(),
      routes: {
        '/home': (context) => MainScreen(),
        '/log': (context) => LogScreen(),
        '/quiz': (context) => QuizScreen(),
        '/progress': (context) => ProgressScreen(),
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.active) {
          final user = snapshot.data;
          return user == null ? AuthScreen() : MainScreen();
        }
        return Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}
