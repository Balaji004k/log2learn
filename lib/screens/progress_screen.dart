import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';

class ProgressScreen extends StatefulWidget {
  @override
  _ProgressScreenState createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  int totalLogs = 0;
  int currentStreak = 0;
  Map<String, int> weeklyData = {};
  bool isLoading = true;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _loadProgressData();
  }

  Future<void> _loadProgressData() async {
    if (_currentUser == null) {
      setState(() => isLoading = false);
      return;
    }

    setState(() => isLoading = true);

    // Load local logs
    final prefs = await SharedPreferences.getInstance();
    final userKey = 'study_logs_${_currentUser!.uid}';
    List<String> localLogs = prefs.getStringList(userKey) ?? [];

    // Load Firestore logs
    List<String> firestoreLogs = await _getFirestoreLogs();

    // Combine logs
    final allLogs = [...firestoreLogs];

    // Map date -> list of logs for that date
    Map<String, List<Map<String, dynamic>>> dateLogs = {};
    for (String log in allLogs) {
      try {
        final entry = jsonDecode(log);
        String date = entry['date'].toString().split(' ')[0]; // yyyy-MM-dd
        dateLogs.putIfAbsent(date, () => []);
        dateLogs[date]!.add(entry);
      } catch (e) {
        print('Error parsing log: $e');
      }
    }

    // Total logs = sum of all logs
    totalLogs = dateLogs.values.fold(0, (sum, logs) => sum + logs.length);

    // Calculate streak
    currentStreak = 0;
    DateTime today = DateTime.now();
    for (int i = 0;; i++) {
      String dateStr = today.subtract(Duration(days: i)).toIso8601String().split('T')[0];
      if (dateLogs.containsKey(dateStr)) {
        currentStreak++;
      } else {
        break;
      }
    }

    // Prepare weekly data (last 7 days)
    weeklyData = {};
    for (int i = 6; i >= 0; i--) {
      DateTime day = today.subtract(Duration(days: i));
      String dayKey = day.toIso8601String().split('T')[0];
      weeklyData[dayKey] = dateLogs[dayKey]?.length ?? 0;
    }

    setState(() => isLoading = false);
  }

  Future<List<String>> _getFirestoreLogs() async {
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('study_logs')
          .where('userId', isEqualTo: _currentUser!.uid)
          .get();

      return querySnapshot.docs.map((doc) {
        final data = doc.data();
        return jsonEncode({
          'topic': data['topic'],
          'notes': data['notes'],
          'date': data['date'],
          'userId': data['userId'],
        });
      }).toList();
    } catch (e) {
      print('Error fetching Firestore logs: $e');
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Please sign in to view your progress'),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.pushReplacementNamed(context, '/auth');
                },
                child: Text('Sign In'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: isLoading
          ? Center(child: CircularProgressIndicator(color: Colors.deepPurple))
          : SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your Learning Journey',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple.shade800,
                        ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Track your progress and stay motivated',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  SizedBox(height: 24),
                  
                  // Stats Cards
                  Row(
                    children: [
                      Expanded(child: _buildStatCard(
                        title: 'Total Logs',
                        value: totalLogs,
                        icon: Icons.library_books,
                        color: Colors.deepPurple,
                      )),
                      SizedBox(width: 12),
                      Expanded(child: _buildStatCard(
                        title: 'Current Streak',
                        value: currentStreak,
                        icon: Icons.local_fire_department,
                        color: Colors.orange,
                      )),
                    ],
                  ),
                  SizedBox(height: 24),
                  
                  // Weekly Activity Chart
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.calendar_today, size: 20, color: Colors.deepPurple),
                              SizedBox(width: 8),
                              Text(
                                'Weekly Activity',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 16),
                          Container(
                            height: 200,
                            child: BarChart(
                              BarChartData(
                                barGroups: _buildBarGroups(),
                                borderData: FlBorderData(show: false),
                                titlesData: FlTitlesData(
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      getTitlesWidget: (value, meta) {
                                        final sortedKeys = weeklyData.keys.toList()..sort();
                                        final date = DateTime.parse(sortedKeys[value.toInt()]);
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 8.0),
                                          child: Text(
                                            ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][date.weekday - 1],
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  leftTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 30,
                                      getTitlesWidget: (value, meta) {
                                        return Text(
                                          value.toInt().toString(),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade600,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                ),
                                gridData: FlGridData(
                                  drawVerticalLine: false,
                                  horizontalInterval: 1,
                                  getDrawingHorizontalLine: (value) => FlLine(
                                    color: Colors.grey.shade200,
                                    strokeWidth: 1,
                                  ),
                                ),
                                barTouchData: BarTouchData(
                                  touchTooltipData: BarTouchTooltipData(
                                    tooltipBgColor: Colors.deepPurple,
                                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                      final sortedKeys = weeklyData.keys.toList()..sort();
                                      final date = sortedKeys[group.x.toInt()];
                                      return BarTooltipItem(
                                        '${weeklyData[date]} logs\n${date}',
                                        TextStyle(color: Colors.white),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 24),
                  
                  // Motivational Tip
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.lightbulb_outline, color: Colors.deepPurple),
                            SizedBox(width: 8),
                            Text(
                              'Pro Tip',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        Text(
                          currentStreak > 3
                              ? '🔥 Amazing streak! Keep going to build a strong learning habit.'
                              : 'Try to log at least once a day to build your learning streak!',
                          style: TextStyle(
                            color: Colors.grey.shade700,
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

  List<BarChartGroupData> _buildBarGroups() {
    final sortedKeys = weeklyData.keys.toList()..sort();
    return List.generate(sortedKeys.length, (index) {
      final key = sortedKeys[index];
      final value = weeklyData[key]!;
      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: value.toDouble(),
            color: value > 0 ? Colors.deepPurple : Colors.grey.shade300,
            width: 20,
            borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ],
      );
    });
  }

  Widget _buildStatCard({
    required String title,
    required int value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            SizedBox(height: 4),
            Text(
              value.toString(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
