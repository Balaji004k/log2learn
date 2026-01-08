import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HomeScreen extends StatelessWidget {
  final User? user = FirebaseAuth.instance.currentUser;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome to Log2Learn!',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 10),
              Text(
                user != null
                    ? 'Logged in as: ${user!.email ?? "Anonymous"}'
                    : 'Not logged in',
                style: TextStyle(fontSize: 16),
              ),
              SizedBox(height: 30),
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Icon(Icons.school, color: Colors.deepPurple),
                  title: Text('Start a New Quiz'),
                  onTap: () {
                    Navigator.pushNamed(context, '/quiz');
                  },
                ),
              ),
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Icon(Icons.edit_note, color: Colors.deepPurple),
                  title: Text('Log Your Learning'),
                  onTap: () {
                    Navigator.pushNamed(context, '/log');
                  },
                ),
              ),
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Icon(Icons.bar_chart, color: Colors.deepPurple),
                  title: Text('View Progress'),
                  onTap: () {
                    Navigator.pushNamed(context, '/progress');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
