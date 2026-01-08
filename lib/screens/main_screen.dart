import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_screen.dart';
import 'log_screen.dart';
import 'quiz_screen.dart';
import 'progress_screen.dart';
import 'package:flutter/foundation.dart';


class MainScreen extends StatefulWidget {
  @override
  _MainScreenState createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  final User user = FirebaseAuth.instance.currentUser!;

  final List<Widget> _screens = [
    HomeScreen(),
    LogScreen(),
    QuizScreen(),
    ProgressScreen(),
  ];

  void _onItemTapped(int index) {
  if (index == 1) {
    // Open LogScreen as full screen
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LogScreen()),
    );
  } else if (index == 2) {
    // Open QuizScreen as full screen
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuizScreen()),
    );
  } else {
    // Home or Progress just switch inside MainScreen
    setState(() {
      _selectedIndex = index;
    });
  }
}



  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: Text('Log2Learn'),
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            onPressed: _signOut,
            tooltip: 'Sign Out',
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: Duration(milliseconds: 300),
        child: _screens[_selectedIndex],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              spreadRadius: 0,
              blurRadius: 10,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          child: BottomNavigationBar(
            currentIndex: _selectedIndex,
            selectedItemColor: Colors.deepPurple,
            unselectedItemColor: Colors.grey,
            showUnselectedLabels: true,
            type: BottomNavigationBarType.fixed,
            elevation: 10,
            onTap: _onItemTapped,
            items: [
              BottomNavigationBarItem(
                icon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: _selectedIndex == 0
                        ? Colors.deepPurple.withOpacity(0.2)
                        : Colors.transparent,
                  ),
                  child: Icon(Icons.home_outlined, size: 24),
                ),
                activeIcon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.deepPurple.withOpacity(0.2),
                  ),
                  child: Icon(Icons.home_filled, size: 24),
                ),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: _selectedIndex == 1
                        ? Colors.deepPurple.withOpacity(0.2)
                        : Colors.transparent,
                  ),
                  child: Icon(Icons.edit_note, size: 24),
                ),
                activeIcon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.deepPurple.withOpacity(0.2),
                  ),
                  child: Icon(Icons.edit_note, size: 24),
                ),
                label: 'Log',
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: _selectedIndex == 2
                        ? Colors.deepPurple.withOpacity(0.2)
                        : Colors.transparent,
                  ),
                  child: Icon(Icons.quiz_outlined, size: 24),
                ),
                activeIcon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.deepPurple.withOpacity(0.2),
                  ),
                  child: Icon(Icons.quiz, size: 24),
                ),
                label: 'Quiz',
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: _selectedIndex == 3
                        ? Colors.deepPurple.withOpacity(0.2)
                        : Colors.transparent,
                  ),
                  child: Icon(Icons.bar_chart_outlined, size: 24),
                ),
                activeIcon: Container(
                  padding: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.deepPurple.withOpacity(0.2),
                  ),
                  child: Icon(Icons.bar_chart, size: 24),
                ),
                label: 'Progress',
              ),
            ],
          ),
        ),
      ),
    );
  }
}