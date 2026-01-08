import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';

class QuizScreen extends StatefulWidget {
  @override
  _QuizScreenState createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  List<Map<String, dynamic>> _questions = [];
  int _currentQuestion = 0;
  int _score = 0;
  bool _showResult = false;
  bool _isLoading = false;
  String? _selectedMode;
  String? _errorMessage;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  final model = GenerativeModel(
    model: 'gemini-2.5-flash',
    apiKey: "AIzaSyAeIL2_KYdYufNvHKndSV54Kz-uP2odIaU",
  );

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Map<String, List<Map<String, dynamic>>> _questionCache = {};

  @override
  void initState() {
    super.initState();
    if (_currentUser == null) {
      _errorMessage = 'Please sign in to access quizzes';
    } else {
      _debugStudyLogs(); // Add debug on init
    }
  }

  // Debug function to check all study logs
  void _debugStudyLogs() async {
    if (_currentUser == null) return;
    
    try {
      final allLogs = await _firestore
          .collection('study_logs')
          .where('userId', isEqualTo: _currentUser!.uid)
          .get();
      
      print('=== ALL STUDY LOGS FOR USER ===');
      for (var doc in allLogs.docs) {
        final data = doc.data();
        print('${data['date']} - ${data['topic']} - ${data['notes']}');
      }
      print('=== END STUDY LOGS ===');
    } catch (e) {
      print('Error debugging logs: $e');
    }
  }

  Future<void> _saveTestResult() async {
    if (_questions.isEmpty || _currentUser == null) return;

    try {
      final topics = _questions
    .map((q) => q['question'])
    .whereType<String>()
    .join(', ');

final limitedTopics = topics.length > 100 ? topics.substring(0, 100) : topics;

      await _firestore.collection('test_scores').add({
  'score': _score,
  'totalQuestions': _questions.length,
  'percentage': (_score / _questions.length) * 100,
  'mode': _selectedMode,
  'topics': limitedTopics,
  'date': DateTime.now().toString().split(' ')[0],
  'timestamp': FieldValue.serverTimestamp(),
  'userId': _currentUser!.uid,
});

    } catch (e) {
      print('Error saving test result: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to save test result'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<List<QueryDocumentSnapshot>> _fetchTestScores() async {
    if (_currentUser == null) return [];

   try {
  final querySnapshot = await _firestore
      .collection('test_scores')
      .where('userId', isEqualTo: _currentUser!.uid)
      .get();

  final sortedDocs = querySnapshot.docs.toList()
    ..sort((a, b) => (b['timestamp'] as Timestamp)
        .compareTo(a['timestamp'] as Timestamp));

  return sortedDocs;
} catch (e) {
  print('Error fetching test scores: $e');
  return [];
}


  }

  void _showTestResults() async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to view your test history')),
      );
      return;
    }

    final scores = await _fetchTestScores();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your Test History'),
        content: Container(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: scores.length,
            itemBuilder: (context, index) {
              final score = scores[index].data() as Map<String, dynamic>;
              final percentage = score['percentage'] ?? 0;
              final color = percentage >= 75
                  ? Colors.green
                  : percentage >= 50
                      ? Colors.orange
                      : Colors.red;
                      
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${score['mode']?.toString().toUpperCase() ?? 'TEST'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.deepPurple,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${percentage.toStringAsFixed(0)}%',
                              style: TextStyle(color: color),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${score['score']}/${score['totalQuestions']} correct',
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Topics: ${score['topics']?.toString().substring(0, min(50, score['topics'].toString().length)) ?? 'N/A'}...',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Date: ${score['date'] ?? 'N/A'}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadQuiz(String mode) async {
    if (_currentUser == null) {
      setState(() => _errorMessage = 'Please sign in to take quizzes');
      return;
    }

    setState(() {
      _isLoading = true;
      _selectedMode = mode;
      _showResult = false;
      _questions = [];
      _currentQuestion = 0;
      _score = 0;
      _errorMessage = null;
    });

    final cacheKey = '${_currentUser!.uid}-$mode-${DateTime.now().toString().substring(0, 10)}';
    if (_questionCache.containsKey(cacheKey)) {
      setState(() {
        _questions = _questionCache[cacheKey]!;
        _isLoading = false;
      });
      return;
    }

    final range = _getDateRange(mode, DateTime.now());
    final targetQuestions = _getTargetQuestions(mode);

    print('Date range for $mode: ${_formatDate(range.start)} to ${_formatDate(range.end)}');

    final studyMaterial = await _fetchStudyMaterial(range);
    
    if (studyMaterial.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No study material found for $mode period (${_formatDate(range.start)} to ${_formatDate(range.end)}). '
                       'Please add study logs first.';
      });
      return;
    }

    print('Found ${studyMaterial.length} study entries for quiz generation');

    try {
      final quizQs = await _generateQuestions(studyMaterial, targetQuestions);
      
      if (quizQs.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to generate questions. Please try again later.';
        });
        return;
      }

      _questionCache[cacheKey] = quizQs;
      
      setState(() {
        _questions = quizQs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error generating quiz: ${e.toString()}';
      });
    }
  }

  Future<List<String>> _fetchStudyMaterial(DateTimeRange range) async {
    // Try Firestore first
    try {
      final firestoreLogs = await _fetchFirestoreLogs(range);
      if (firestoreLogs.isNotEmpty) return firestoreLogs;
    } catch (e) {
      print('Firestore fetch error: $e');
    }

    // Fallback to SharedPreferences
    return _fetchLocalLogs(range);
  }

  Future<List<String>> _fetchFirestoreLogs(DateTimeRange range) async {
    if (_currentUser == null) return [];

    // Format dates to match your Firebase format (YYYY-MM-DD)
    final startOfDay = DateTime(range.start.year, range.start.month, range.start.day, 0, 0, 0);
final endOfDay = DateTime(range.end.year, range.end.month, range.end.day, 23, 59, 59);

    try {


final querySnapshot = await _firestore
    .collection('study_logs')
    .where('userId', isEqualTo: _currentUser!.uid)
    .where('timestamp', isGreaterThanOrEqualTo: startOfDay)
    .where('timestamp', isLessThanOrEqualTo: endOfDay)
    .orderBy('timestamp', descending: true) // 🔑 add this
    .get();

     
      
      return querySnapshot.docs.map((doc) {
    final data = doc.data();
    final topic = data['topic'] ?? '';
    final note = data['note'] ?? '';
    return '$topic - $note'; // combine as one string
  }).where((t) => t.isNotEmpty).toList();

    } catch (e) {
      print('Error fetching Firestore logs: $e');
      return [];
    }
  }

  // Helper function to format dates as YYYY-MM-DD
  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Future<List<String>> _fetchLocalLogs(DateTimeRange range) async {
    if (_currentUser == null) return [];

    final prefs = await SharedPreferences.getInstance();
    final userKey = 'study_logs_${_currentUser!.uid}';
    final logs = prefs.getStringList(userKey) ?? [];
    
    return logs.where((log) {
      try {
        final entry = jsonDecode(log) as Map<String, dynamic>;
        final entryDate = DateTime.parse(entry['date']);
        return entryDate.isAfter(range.start) && entryDate.isBefore(range.end);
      } catch (e) {
        return false;
      }
    }).toList();
  }

  DateTimeRange _getDateRange(String mode, DateTime now) {
    // Use UTC to avoid timezone issues
    final utcNow = DateTime.utc(now.year, now.month, now.day);
    
    switch (mode) {
      case 'daily':
        return DateTimeRange(
          start: utcNow,
          end: utcNow.add(const Duration(days: 1)),
        );
      case 'weekly':
        return DateTimeRange(
          start: utcNow.subtract(const Duration(days: 7)),
          end: utcNow.add(const Duration(days: 1)),
        );
      case 'monthly':
        return DateTimeRange(
          start: utcNow.subtract(const Duration(days: 30)),
          end: utcNow.add(const Duration(days: 1)),
        );
      default:
        return DateTimeRange(start: utcNow, end: utcNow.add(const Duration(days: 1)));
    }
  }

  int _getTargetQuestions(String mode) {
    switch (mode) {
      case 'daily': return 5;
      case 'weekly': return 10;
      case 'monthly': return 15;
      default: return 5;
    }
  }

  Future<List<Map<String, dynamic>>> _generateQuestions(
    List<String> studyMaterial,
    int targetQuestions,
  ) async {
    final quizQs = <Map<String, dynamic>>[];
    final usedHashes = <String>{};
    int batchSize = min(5, targetQuestions);
    int attempts = 0;
    const maxAttempts = 3;

    while (quizQs.length < targetQuestions && attempts < maxAttempts) {
      try {
        final batch = await _generateQuestionBatch(
          studyMaterial,
          min(batchSize, targetQuestions - quizQs.length),
          usedHashes,
        );
        
        if (batch.isNotEmpty) {
          quizQs.addAll(batch);
        }
      } catch (e) {
        print('Batch generation attempt $attempts failed: $e');
      }
      
      attempts++;
      if (quizQs.length < targetQuestions) {
        await Future.delayed(const Duration(seconds: 2));
      }
    }

    return quizQs.take(targetQuestions).toList();
  }

 Future<List<Map<String, dynamic>>> _generateQuestionBatch(
  List<String> studyMaterial,
  int count,
  Set<String> usedHashes,
) async {
  try {
    final topics = studyMaterial.join(", ");

    final prompt = '''
Generate exactly $count multiple-choice questions on the following subjects: $topics.

⚡ Rules:
- Ask conceptual or practical questions about these subjects (e.g. if topic = Java, ask about Java syntax, OOP, JVM, exceptions, etc.).
- DO NOT ask meta-questions like "Which topic was studied?" or "What subject was logged?"
- Each question must test real knowledge about the subject itself.

Format each question EXACTLY like this:
---
Q: [The question text]
A) [Option 1]
B) [Option 2]
C) [Option 3]
D) [Option 4]
ANSWER: [Correct letter A-D]
---
''';

    final response = await model.generateContent(
      [Content.text(prompt)],
      generationConfig: GenerationConfig(
        maxOutputTokens: 2000,
        temperature: 0.7,
      ),
    );

    final text = response.text ?? '';
    if (text.isEmpty) return [];

    return text.split('---')
      .map((q) => q.trim())
      .where((q) => q.isNotEmpty)
      .map(_parseQuestionBlock)
      .where((q) => q != null)
      .map((q) => q!)
      .where((q) => usedHashes.add(_createQuestionHash(q)))
      .toList();
  } catch (e) {
    print('Question batch generation error: $e');
    return [];
  }
}


  String _createQuestionHash(Map<String, dynamic> question) {
    return '${question['question']}-${question['options'].join('-')}';
  }

  Map<String, dynamic>? _parseQuestionBlock(String block) {
    try {
      final lines = block.split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

      if (lines.length < 6) return null;

      if (!lines[0].startsWith('Q:')) return null;
      final question = lines[0].substring(2).trim();

      final options = <String>[];
      for (int i = 1; i <= 4; i++) {
        if (!lines[i].startsWith(RegExp(r'[A-D]\)'))) return null;
        options.add(lines[i].substring(2).trim());
      }

      if (!lines[5].startsWith('ANSWER:')) return null;
      final answerLetter = lines[5].substring(7).trim().toUpperCase();
      if (!['A', 'B', 'C', 'D'].contains(answerLetter)) return null;
      final answerIndex = answerLetter.codeUnitAt(0) - 'A'.codeUnitAt(0);

      return {
        'question': question,
        'options': options,
        'answer': options[answerIndex],
        'answerIndex': answerIndex,
      };
    } catch (e) {
      print('Failed to parse question block: $e');
      return null;
    }
  }

  void _submitAnswer(int selectedIndex) {
    if (_questions.isEmpty || _currentQuestion >= _questions.length) return;

    final correctIndex = _questions[_currentQuestion]['answerIndex'];
    if (selectedIndex == correctIndex) {
      _score++;
    }

    setState(() {
      if (_currentQuestion + 1 < _questions.length) {
        _currentQuestion++;
      } else {
        _showResult = true;
        _saveTestResult();
      }
    });
  }

  void _resetQuiz() {
    setState(() {
      _questions = [];
      _currentQuestion = 0;
      _score = 0;
      _showResult = false;
      _selectedMode = null;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Adaptive Quiz'),
          centerTitle: true,
          elevation: 0,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.deepPurple, Colors.purple],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.quiz, size: 60, color: Colors.deepPurple.shade200),
              const SizedBox(height: 20),
              const Text(
                'Please sign in to access quizzes',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.pushReplacementNamed(context, '/auth');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Sign In'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Adaptive Quiz'),
        centerTitle: true,
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.deepPurple, Colors.purple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: _showTestResults,
          ),
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: _debugStudyLogs,
            tooltip: 'Debug Study Logs',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Test Your Knowledge',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.deepPurple.shade800,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Select a time range to generate questions from your study logs',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 24),
            
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red, fontSize: 16),
                ),
              ),
            
            if (_isLoading)
              Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.deepPurple),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Generating quiz questions...',
                      style: TextStyle(color: Colors.deepPurple),
                    ),
                  ],
                ),
              )
            else if (_questions.isEmpty && !_showResult)
              Center(
                child: Column(
                  children: [
                    Icon(Icons.quiz, size: 60, color: Colors.deepPurple.shade200),
                    const SizedBox(height: 16),
                    const Text(
                      'Choose a quiz type to begin',
                      style: TextStyle(fontSize: 18),
                    ),
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _buildModeButton('Daily', Icons.today, Colors.deepPurple),
                        _buildModeButton('Weekly', Icons.calendar_view_week, Colors.purple),
                        _buildModeButton('Monthly', Icons.calendar_today, Colors.indigo),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Questions will be based on your actual study material',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              )
            else if (_showResult)
              _buildResultsCard()
            else
              _buildQuestionCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildModeButton(String text, IconData icon, Color color) {
    bool isSelected = _selectedMode == text.toLowerCase();
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: isSelected ? Colors.white : color),
          const SizedBox(width: 6),
          Text(text),
        ],
      ),
      selected: isSelected,
      onSelected: (_) => _loadQuiz(text.toLowerCase()),
      selectedColor: color,
      backgroundColor: color.withOpacity(0.1),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : color,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color.withOpacity(0.3)),
      ),
    );
  }

  Widget _buildQuestionCard() {
    final question = _questions[_currentQuestion];
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.help_outline, color: Colors.deepPurple),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Question ${_currentQuestion + 1}/${_questions.length}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    question['question'],
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: ListView.separated(
              itemCount: question['options'].length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return ElevatedButton(
                  onPressed: () => _submitAnswer(index),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 1,
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      question['options'][index],
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsCard() {
    final percentage = _questions.isEmpty ? 0 : (_score / _questions.length) * 100;
    final resultColor = percentage >= 75
        ? Colors.green
        : percentage >= 50
            ? Colors.orange
            : Colors.red;

    return Expanded(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                color: resultColor.withOpacity(0.1),
                shape: BoxShape.circle,
                border: Border.all(color: resultColor, width: 4),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${percentage.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: resultColor,
                      ),
                    ),
                    Text(
                      'Score',
                      style: TextStyle(
                        fontSize: 16,
                        color: resultColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'You got $_score out of ${_questions.length} correct!',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 16),
            if (percentage >= 75)
              Text(
                'Excellent work! 🎉',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: resultColor,
                ),
              )
            else if (percentage >= 50)
              Text(
                'Good effort! 👍',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: resultColor,
                ),
              )
            else
              Text(
                'Keep practicing! 💪',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: resultColor,
                ),
              ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _resetQuiz,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Start New Quiz'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}