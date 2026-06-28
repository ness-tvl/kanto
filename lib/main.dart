import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const KantoApp());
}

class KantoApp extends StatelessWidget {
  const KantoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kanto',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF22C55E)),
        useMaterial3: true,
      ),
      home: const AuthWrapper(),
    );
  }
}

// ==================== МОДЕЛЬ ПРЕДМЕТА ====================
class Subject {
  final String id;
  final String name;
  final double grade;
  final double credits;
  final Map<String, dynamic>? schedule;

  Subject({
    required this.id,
    required this.name,
    required this.grade,
    required this.credits,
    this.schedule,
  });

  factory Subject.fromMap(String id, Map<String, dynamic> data) {
    return Subject(
      id: id,
      name: data['name'] ?? '',
      grade: (data['grade'] ?? 0.0).toDouble(),
      credits: (data['credits'] ?? 0.0).toDouble(),
      schedule: data['schedule'] is Map
          ? Map<String, dynamic>.from(data['schedule'] as Map)
          : null,
    );
  }
}

// ==================== НИЖНЕЕ МЕНЮ НАВИГАЦИИ ====================
class MainNavigator extends StatefulWidget {
  const MainNavigator({super.key});

  @override
  State<MainNavigator> createState() => _MainNavigatorState();
}

class _MainNavigatorState extends State<MainNavigator> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(),
    const EnterDataScreen(),
    const ResultScreen(),
    const AIGPAAnalyticsScreen(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        selectedItemColor: const Color(0xFF22C55E),
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Главная'),
          BottomNavigationBarItem(icon: Icon(Icons.edit_note), label: 'Данные'),
          BottomNavigationBarItem(
            icon: Icon(Icons.analytics),
            label: 'Результат',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.psychology),
            label: 'AI GPA',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Профиль'),
        ],
      ),
    );
  }
}

// ==================== АВТОРИЗАЦИЯ И РЕДИРЕКТ ====================
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;

        if (user == null) {
          return const LoginScreen();
        }

        if (user.email == 'kantoadmin31@gmail.com') {
          return const DeveloperPanel();
        }

        return const MainNavigator();
      },
    );
  }
}

// ==================== РЕГИСТРАЦИЯ / ВХОД ====================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final nicknameController = TextEditingController();

  bool isLogin = true;
  bool loading = false;
  String error = '';

  Future<void> handleAuth() async {
    setState(() => loading = true);
    error = '';

    if (emailController.text.isEmpty ||
        !emailController.text.endsWith('@gmail.com')) {
      setState(() => error = 'Используйте только @gmail.com');
      setState(() => loading = false);
      return;
    }

    if (passwordController.text.length < 6) {
      setState(() => error = 'Пароль должен быть минимум 6 символов');
      setState(() => loading = false);
      return;
    }

    if (!isLogin && nicknameController.text.trim().isEmpty) {
      setState(() => error = 'Введите никнейм');
      setState(() => loading = false);
      return;
    }

    try {
      if (isLogin) {
        // Вход
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text.trim(),
        );
      } else {
        // Регистрация
        final userCredential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: emailController.text.trim(),
              password: passwordController.text.trim(),
            );

        final String nickname = nicknameController.text.trim();

        // === Главное изменение ===
        await userCredential.user?.updateDisplayName(nickname);
        await userCredential.user?.reload(); // Обновляем данные пользователя

        // Сохраняем дополнительную информацию в Firestore
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userCredential.user!.uid)
            .set({
              'nickname': nickname,
              'email': emailController.text.trim(),
              'createdAt': FieldValue.serverTimestamp(),
            });
      }

      // Переход на главный экран после успеха
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.school, size: 100, color: Color(0xFF22C55E)),
              const SizedBox(height: 16),
              const Text(
                'Kanto',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Plan Your Grades',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const SizedBox(height: 40),

              if (!isLogin)
                TextField(
                  controller: nicknameController,
                  decoration: const InputDecoration(labelText: 'Никнейм'),
                ),
              if (!isLogin) const SizedBox(height: 16),

              TextField(
                controller: emailController,
                decoration: const InputDecoration(
                  labelText: 'Email (@gmail.com)',
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),

              TextField(
                controller: passwordController,
                decoration: const InputDecoration(
                  labelText: 'Пароль (минимум 6 символов)',
                ),
                obscureText: true,
              ),

              const SizedBox(height: 30),

              ElevatedButton(
                onPressed: loading ? null : handleAuth,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF22C55E),
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        isLogin ? 'Войти' : 'Зарегистрироваться',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),

              TextButton(
                onPressed: () => setState(() => isLogin = !isLogin),
                child: Text(
                  isLogin ? 'Создать новый аккаунт' : 'Уже есть аккаунт? Войти',
                ),
              ),

              if (error.isNotEmpty)
                Text(error, style: const TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== ГЛАВНЫЙ ЭКРАН ====================
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 60, 20, 30),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF22C55E), Color(0xFF15803D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Welcome back,",
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.white70,
                            ),
                          ),
                          Text(
                            user?.displayName ?? "Student",
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Профиль скоро будет доступен"),
                            ),
                          );
                          // Можно позже открыть экран профиля
                        },
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.white24,
                          backgroundImage: user?.photoURL != null
                              ? NetworkImage(user!.photoURL!)
                              : null,
                          child: user?.photoURL == null
                              ? const Icon(
                                  Icons.person,
                                  size: 36,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  Row(
                    children: [
                      _buildStatCard("3.74", "Current GPA", Icons.trending_up),
                      const SizedBox(width: 12),
                      _buildStatCard(
                        "5",
                        "Classes",
                        Icons.school,
                        subtitle: "This Week",
                      ),
                      const SizedBox(width: 12),
                      _buildStatCard(
                        "8",
                        "Осталось",
                        Icons.assignment_late,
                        subtitle: "работ",
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                "Быстрые действия",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.55,
                children: [
                  _quickAction(
                    "Калькулятор",
                    Icons.calculate,
                    const Color(0xFF22C55E),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CalculatorChoiceScreen(),
                      ),
                    ),
                  ),
                  _quickAction(
                    "Мотивация",
                    Icons.emoji_events,
                    Colors.amber.shade700,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MotivationProgressScreen(),
                      ),
                    ),
                  ),
                  _quickAction(
                    "Мои предметы",
                    Icons.grade,
                    Colors.blue,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MySubjectsScreen(),
                      ),
                    ),
                  ),
                  _quickAction(
                    "AI GPA",
                    Icons.psychology,
                    Colors.deepPurple,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AIGPAAnalyticsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Сегодняшнее расписание",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _buildTodaySchedule(context),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _buildTodaySchedule(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .collection('subjects')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final subjects = snapshot.data!.docs
            .map(
              (doc) =>
                  Subject.fromMap(doc.id, doc.data() as Map<String, dynamic>),
            )
            .toList();

        final scheduledSubjects = subjects
            .where(
              (subject) =>
                  subject.schedule != null && subject.schedule!.isNotEmpty,
            )
            .toList();

        if (scheduledSubjects.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.08),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Center(
              child: Text(
                "Расписание пока пустое\nДобавьте предмет и настройте дни/время",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 15),
              ),
            ),
          );
        }

        return Column(
          children: scheduledSubjects.map((subject) {
            final scheduleInfo = _formatSchedule(subject.schedule!);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.08),
                    blurRadius: 15,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          scheduleInfo['days'] ?? '',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        scheduleInfo['time'] ?? '',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        "${subject.grade} • ${subject.credits} кр.",
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Map<String, String> _formatSchedule(Map<String, dynamic> schedule) {
    final days = schedule['days'];
    final time = schedule['time'];

    if (days is List || time is String) {
      return {
        'days': days is List ? days.join(', ') : '',
        'time': time?.toString() ?? '',
      };
    }

    final entries = <String>[];
    schedule.forEach((day, value) {
      if (value is List && value.isNotEmpty) {
        entries.add('${day.toString()}: ${value.join(', ')}');
      }
    });

    if (entries.isEmpty) {
      return {'days': 'Расписание задано', 'time': ''};
    }

    final first = entries.first;
    final parts = first.split(': ');

    return {
      'days': entries.take(2).join('\n'),
      'time': parts.length > 1 ? parts[1].split(', ').first : '',
    };
  }

  Widget _buildStatCard(
    String value,
    String title,
    IconData icon, {
    String subtitle = "",
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.25),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 26),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            if (subtitle.isNotEmpty)
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }

  Widget _quickAction(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 10),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 38, color: color),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scheduleItem(
    String title,
    String subtitle,
    String time,
    Color color,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 10),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 52,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(subtitle, style: const TextStyle(color: Colors.grey)),
              ],
            ),
          ),
          Text(time, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ==================== ЭКРАН "МОИ ПРЕДМЕТЫ" ====================
// ==================== ОТДЕЛЬНАЯ СТРАНИЦА РАСПИСАНИЯ ====================
class MotivationProgressScreen extends StatelessWidget {
  const MotivationProgressScreen({super.key});

  double _toDouble(dynamic value, [double fallback = 0.0]) {
    if (value == null) return fallback;
    if (value is int) return value.toDouble();
    if (value is double) return value;
    return double.tryParse(value.toString()) ?? fallback;
  }

  int _toInt(dynamic value, [int fallback = 0]) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }

  List<double> _gradesFromData(Map<String, dynamic> data) {
    final rawGrades = data['grades'];
    if (rawGrades is! List) return [];

    return rawGrades
        .map((value) => _toDouble(value, -1))
        .where((grade) => grade >= 0 && grade <= 100)
        .toList();
  }

  double _average(List<double> values) {
    if (values.isEmpty) return 0.0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  int _goodGradeStreak(List<double> grades) {
    int streak = 0;
    for (final grade in grades.reversed) {
      if (grade >= 70) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  String _motivationMessage(double average, int streak, int riskCount) {
    if (riskCount > 0) {
      return 'Фокус недели: убери хотя бы один рискованный предмет. Это быстрее всего поднимет GPA.';
    }
    if (streak >= 5) {
      return 'Серия отличная: $streak хороших оценок подряд. Сейчас главное не сбавлять темп.';
    }
    if (average >= 85) {
      return 'Ты держишь сильный уровень. Следующая цель — стабильность и меньше просадок.';
    }
    if (average >= 70) {
      return 'GPA в рабочей зоне. Добавь 2-3 сильные оценки, и запас станет заметно комфортнее.';
    }
    return 'Сейчас важен рывок: выбери один слабый предмет и подними ближайшую оценку выше 75.';
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('Не авторизован')));
    }

    final subjectsRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('subjects');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Мотивация и прогресс'),
        backgroundColor: Colors.amber,
        foregroundColor: Colors.black87,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: subjectsRef.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Добавьте предметы и оценки, чтобы открыть прогресс, уровни и достижения.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, color: Colors.grey),
                ),
              ),
            );
          }

          double weightedTotal = 0;
          double totalCredits = 0;
          int totalCompleted = 0;
          int riskCount = 0;
          int excellentGrades = 0;
          final allGrades = <double>[];
          String weakestSubject = 'Пока нет';
          double weakestScore = 101;

          for (final doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final grades = _gradesFromData(data);
            final savedAverage = data.containsKey('currentAverage')
                ? _toDouble(data['currentAverage'])
                : _toDouble(data['grade']);
            final completed = _toInt(data['completedAssignments'], 0);
            final hasFullExactHistory =
                grades.isNotEmpty && grades.length >= completed;
            final current = hasFullExactHistory
                ? _average(grades)
                : savedAverage;
            final credits = _toDouble(data['credits'], 1.0);
            final target = _toDouble(data['target'], 70.0);
            final totalAssignments = _toInt(data['totalAssignments'], 10);
            final done = hasFullExactHistory ? grades.length : completed;
            final remaining = (totalAssignments - done).clamp(0, 999).toInt();
            final needed = remaining > 0
                ? ((target * totalAssignments) - (current * done)) / remaining
                : target;

            weightedTotal += current * credits;
            totalCredits += credits;
            totalCompleted += done;
            allGrades.addAll(grades);
            excellentGrades += grades.where((grade) => grade >= 90).length;

            if (current < 50 || needed >= 85 || needed > 100) {
              riskCount++;
            }

            if (current < weakestScore) {
              weakestScore = current;
              weakestSubject = data['name']?.toString() ?? 'Предмет';
            }
          }

          final average = totalCredits > 0 ? weightedTotal / totalCredits : 0.0;
          final targetGpa = 70.0;
          final gpaProgress = (average / targetGpa).clamp(0.0, 1.0);
          final streak = _goodGradeStreak(allGrades);
          final xp =
              docs.length * 40 +
              totalCompleted * 20 +
              excellentGrades * 15 +
              streak * 10 +
              (average >= 70 ? 120 : 0) +
              (riskCount == 0 ? 80 : 0);
          final level = (xp ~/ 250) + 1;
          final levelProgress = (xp % 250) / 250;
          final nextLevelXp = 250 - (xp % 250);

          final achievements = [
            {
              'title': 'Первый шаг',
              'done': totalCompleted >= 1,
              'subtitle': 'Добавь первую оценку',
              'icon': Icons.flag,
            },
            {
              'title': 'Стабильный темп',
              'done': streak >= 3,
              'subtitle': '3 оценки подряд выше 70',
              'icon': Icons.local_fire_department,
            },
            {
              'title': 'GPA 70+',
              'done': average >= 70,
              'subtitle': 'Выйди в безопасную зону',
              'icon': Icons.trending_up,
            },
            {
              'title': 'Без риска',
              'done': riskCount == 0,
              'subtitle': 'Нет предметов с высоким риском',
              'icon': Icons.verified,
            },
            {
              'title': 'Отличник',
              'done': excellentGrades >= 3,
              'subtitle': '3 оценки 90+',
              'icon': Icons.workspace_premium,
            },
          ];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFC107), Color(0xFFFF8F00)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.emoji_events,
                            color: Colors.white,
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Уровень $level',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 30,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '$xp XP • до следующего уровня $nextLevelXp XP',
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      LinearProgressIndicator(
                        value: levelProgress,
                        minHeight: 12,
                        backgroundColor: Colors.white24,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        _motivationMessage(average, streak, riskCount),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                Row(
                  children: [
                    Expanded(
                      child: _metricCard(
                        'GPA',
                        average.toStringAsFixed(1),
                        Icons.school,
                        const Color(0xFF22C55E),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _metricCard(
                        'Серия',
                        '$streak',
                        Icons.local_fire_department,
                        Colors.deepOrange,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _metricCard(
                        'Оценок',
                        '$totalCompleted',
                        Icons.check_circle,
                        Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _metricCard(
                        'Риск',
                        '$riskCount',
                        Icons.warning_amber_rounded,
                        riskCount > 0 ? Colors.red : Colors.green,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                const Text(
                  'Прогресс до безопасного GPA',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: gpaProgress,
                    minHeight: 18,
                    backgroundColor: Colors.grey.shade200,
                    color: const Color(0xFF22C55E),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Цель: 70.0 • Сейчас: ${average.toStringAsFixed(1)}',
                  style: const TextStyle(color: Colors.black54),
                ),

                const SizedBox(height: 24),

                const Text(
                  'План на неделю',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                _planTile(
                  Icons.track_changes,
                  'Главный фокус',
                  weakestScore == 101
                      ? 'Добавь оценки для анализа'
                      : 'Подними "$weakestSubject" хотя бы на 5 баллов',
                ),
                _planTile(
                  Icons.add_task,
                  'Мини-цель',
                  'Добавь минимум 2 новые оценки, чтобы прогноз GPA стал точнее',
                ),
                _planTile(
                  Icons.bolt,
                  'Бонус XP',
                  riskCount > 0
                      ? 'Убери один красный риск и получи +80 XP'
                      : 'Сохрани статус без риска до следующей оценки',
                ),

                const SizedBox(height: 24),

                const Text(
                  'Достижения',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ...achievements.map(
                  (item) => _achievementTile(
                    item['title'] as String,
                    item['subtitle'] as String,
                    item['icon'] as IconData,
                    item['done'] as bool,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _metricCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(title, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _planTile(IconData icon, String title, String subtitle) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF22C55E)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
      ),
    );
  }

  Widget _achievementTile(
    String title,
    String subtitle,
    IconData icon,
    bool done,
  ) {
    final color = done ? const Color(0xFF22C55E) : Colors.grey;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.14),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: done ? Colors.black87 : Colors.black45,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: Icon(
          done ? Icons.check_circle : Icons.lock_outline,
          color: color,
        ),
      ),
    );
  }
}

class SubjectScheduleScreen extends StatefulWidget {
  final Subject subject;

  const SubjectScheduleScreen({super.key, required this.subject});

  @override
  State<SubjectScheduleScreen> createState() => _SubjectScheduleScreenState();
}

class _SubjectScheduleScreenState extends State<SubjectScheduleScreen> {
  final List<String> days = const [
    "Понедельник",
    "Вторник",
    "Среда",
    "Четверг",
    "Пятница",
    "Суббота",
  ];

  final List<String> timeSlots = const [
    "08:00 - 08:50",
    "09:00 - 09:50",
    "10:00 - 10:50",
    "11:00 - 11:50",
    "12:00 - 12:50",
    "13:00 - 13:50",
    "14:00 - 14:50",
    "15:00 - 15:50",
    "16:00 - 16:50",
    "17:00 - 17:50",
  ];

  Map<String, List<String>> selectedSchedule = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => loading = false);
      return;
    }

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('subjects')
        .doc(widget.subject.id)
        .get();

    final rawSchedule = doc.data()?['schedule'];

    if (rawSchedule is Map) {
      selectedSchedule = rawSchedule.map(
        (key, value) => MapEntry(
          key.toString(),
          value is List ? value.map((item) => item.toString()).toList() : [],
        ),
      );
    }

    if (mounted) setState(() => loading = false);
  }

  void _toggleDay(String day) {
    setState(() {
      if (selectedSchedule.containsKey(day)) {
        selectedSchedule.remove(day);
      } else {
        selectedSchedule[day] = [];
      }
    });
  }

  void _toggleTime(String day, String time) {
    setState(() {
      final times = selectedSchedule[day] ?? [];

      if (times.contains(time)) {
        times.remove(time);
        if (times.isEmpty) {
          selectedSchedule.remove(day);
        } else {
          selectedSchedule[day] = times;
        }
      } else {
        selectedSchedule[day] = [...times, time];
      }
    });
  }

  Future<void> _saveSchedule() async {
    final hasTime = selectedSchedule.values.any((times) => times.isNotEmpty);

    if (!hasTime) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Выберите хотя бы один день и время")),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('subjects')
        .doc(widget.subject.id)
        .update({
          'schedule': selectedSchedule,
          'updatedAt': FieldValue.serverTimestamp(),
        });

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Расписание успешно сохранено")),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Расписание • ${widget.subject.name}"),
        backgroundColor: const Color(0xFF22C55E),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    "Выберите дни и время проведения пар",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: days.length,
                    itemBuilder: (context, index) {
                      final day = days[index];
                      final isSelected = selectedSchedule.containsKey(day);
                      final selectedTimes = selectedSchedule[day] ?? [];

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: () => _toggleDay(day),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF22C55E).withOpacity(0.15)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFF22C55E)
                                      : Colors.grey.shade300,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isSelected
                                        ? Icons.check_box
                                        : Icons.check_box_outline_blank,
                                    color: isSelected
                                        ? const Color(0xFF22C55E)
                                        : Colors.grey,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    day,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (isSelected)
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 12,
                                bottom: 16,
                              ),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: timeSlots.map((time) {
                                  final isTimeSelected = selectedTimes.contains(
                                    time,
                                  );

                                  return FilterChip(
                                    label: Text(time),
                                    selected: isTimeSelected,
                                    onSelected: (_) => _toggleTime(day, time),
                                    backgroundColor: Colors.white,
                                    selectedColor: const Color(
                                      0xFF22C55E,
                                    ).withOpacity(0.2),
                                  );
                                }).toList(),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _saveSchedule,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF22C55E),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        "Сохранить расписание",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class MySubjectsScreen extends StatefulWidget {
  const MySubjectsScreen({super.key});

  @override
  State<MySubjectsScreen> createState() => _MySubjectsScreenState();
}

class _MySubjectsScreenState extends State<MySubjectsScreen> {
  late final CollectionReference subjectsRef;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    subjectsRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user?.uid)
        .collection('subjects');
  }

  void _addSubject() {
    _showSubjectDialog();
  }

  void _editSubject(Subject subject) {
    _showSubjectDialog(subject: subject);
  }

  void _showOptions(Subject subject) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text("Изменить предмет"),
              onTap: () {
                Navigator.pop(context);
                _editSubject(subject);
              },
            ),
            ListTile(
              leading: const Icon(Icons.calendar_today),
              title: const Text("Настроить расписание"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SubjectScheduleScreen(subject: subject),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text(
                "Удалить предмет",
                style: TextStyle(color: Colors.red),
              ),
              onTap: () async {
                Navigator.pop(context);
                await subjectsRef.doc(subject.id).delete();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSubjectDialog({Subject? subject}) {
    final nameController = TextEditingController(text: subject?.name);
    final gradeController = TextEditingController(
      text: subject?.grade.toString(),
    );
    final creditsController = TextEditingController(
      text: subject?.credits.toString(),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          subject == null ? "Добавить предмет" : "Редактировать предмет",
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: "Название предмета",
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: gradeController,
                decoration: const InputDecoration(labelText: "Оценка"),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: creditsController,
                decoration: const InputDecoration(labelText: "Кредиты"),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Отмена"),
          ),
          TextButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final grade = double.tryParse(gradeController.text) ?? 0.0;
              final credits = double.tryParse(creditsController.text) ?? 0.0;

              if (name.isEmpty || grade <= 0 || credits <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Заполните все поля правильно")),
                );
                return;
              }

              if (subject == null) {
                await subjectsRef.add({
                  'name': name,
                  'grade': grade,
                  'credits': credits,
                  'createdAt': FieldValue.serverTimestamp(),
                });
              } else {
                await subjectsRef.doc(subject.id).update({
                  'name': name,
                  'grade': grade,
                  'credits': credits,
                });
              }

              if (context.mounted) Navigator.pop(context);
            },
            child: Text(subject == null ? "Добавить" : "Сохранить"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Мои предметы"),
        backgroundColor: const Color(0xFF22C55E),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addSubject,
        backgroundColor: const Color(0xFF22C55E),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: subjectsRef.orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final subjects = snapshot.data!.docs
              .map(
                (doc) =>
                    Subject.fromMap(doc.id, doc.data() as Map<String, dynamic>),
              )
              .toList();

          if (subjects.isEmpty) {
            return const Center(
              child: Text(
                "Пока нет предметов\nНажмите + чтобы добавить",
                textAlign: TextAlign.center,
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              final subject = subjects[index];
              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  title: Text(
                    subject.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    "${subject.grade} × ${subject.credits} кредитов",
                  ),
                  trailing: Text(
                    (subject.grade * subject.credits).toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () => _showOptions(subject),
                  onLongPress: () => subjectsRef.doc(subject.id).delete(),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ==================== ЭКРАН ВЫБОРА КАЛЬКУЛЯТОРА ====================
class CalculatorChoiceScreen extends StatelessWidget {
  const CalculatorChoiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Выберите калькулятор"),
        backgroundColor: const Color(0xFF22C55E),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),
            const Text(
              "Какой расчёт вам нужен?",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),

            _buildCalculatorOption(
              context,
              title: "Текущая средняя оценка",
              subtitle:
                  "Классический расчёт\n(сколько нужно на оставшиеся работы)",
              icon: Icons.trending_up,
              color: const Color(0xFF22C55E),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EnterDataScreen()),
              ),
            ),

            const SizedBox(height: 16),

            _buildCalculatorOption(
              context,
              title: "GPA Calculator",
              subtitle:
                  "Расчёт общего среднего балла\nза все предметы и кредиты",
              icon: Icons.school,
              color: Colors.blue,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const GPACalculatorScreen()),
              ),
            ),

            const SizedBox(height: 16),

            _buildCalculatorOption(
              context,
              title: "Расчёт с весами",
              subtitle: "Учёт весов: 60% текущие + 40% экзамен",
              icon: Icons.percent,
              color: Colors.purple,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const WeightedCalculatorScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalculatorOption(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: Colors.grey.withOpacity(0.12), blurRadius: 15),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 32, color: color),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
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

// ==================== КАЛЬКУЛЯТОР С ВЕСАМИ ====================
class WeightedCalculatorScreen extends StatefulWidget {
  const WeightedCalculatorScreen({super.key});

  @override
  State<WeightedCalculatorScreen> createState() =>
      _WeightedCalculatorScreenState();
}

class _WeightedCalculatorScreenState extends State<WeightedCalculatorScreen> {
  final currentController = TextEditingController(text: '0');
  final targetController = TextEditingController(text: '70');
  final currentWeightController = TextEditingController(text: '60');
  final examWeightController = TextEditingController(text: '40');

  double? neededExam;
  String message = '';

  void calculate() {
    final current = double.tryParse(currentController.text) ?? 0;
    final target = double.tryParse(targetController.text) ?? 70;
    final currentWeight =
        (double.tryParse(currentWeightController.text) ?? 60) / 100;
    final examWeight = (double.tryParse(examWeightController.text) ?? 40) / 100;

    if (examWeight <= 0) {
      setState(() {
        neededExam = null;
        message = 'Вес экзамена должен быть больше 0';
      });
      return;
    }

    final result = (target - current * currentWeight) / examWeight;

    setState(() {
      neededExam = result.clamp(0.0, 100.0);

      if (result > 100) {
        message = 'Даже 100 на экзамене может быть недостаточно';
      } else if (result <= 0) {
        message = 'Цель уже достигнута';
      } else {
        message = 'Нужно набрать на экзамене';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Расчёт с весами'),
        backgroundColor: Colors.purple,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildInput(
              'Текущая средняя оценка',
              currentController,
              Icons.trending_up,
            ),
            const SizedBox(height: 16),
            _buildInput(
              'Целевая итоговая оценка',
              targetController,
              Icons.flag,
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildInput(
                    'Вес текущих %',
                    currentWeightController,
                    Icons.percent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildInput(
                    'Вес экзамена %',
                    examWeightController,
                    Icons.percent,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            ElevatedButton(
              onPressed: calculate,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purple,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 60),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Text(
                'Рассчитать',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),

            if (neededExam != null) ...[
              const SizedBox(height: 30),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Colors.purple, Color(0xFF7E22CE)],
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      neededExam!.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 64,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const Text(
                      'баллов',
                      style: TextStyle(fontSize: 18, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInput(
    String label,
    TextEditingController controller,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.grey.withOpacity(0.12), blurRadius: 16),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.purple, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: label,
                border: InputBorder.none,
              ),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== GPA КАЛЬКУЛЯТОР ====================
class GPACalculatorScreen extends StatelessWidget {
  const GPACalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text("Не авторизован")));
    }

    final CollectionReference subjectsRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('subjects');

    return Scaffold(
      appBar: AppBar(
        title: const Text("GPA Calculator"),
        backgroundColor: const Color(0xFF22C55E),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: subjectsRef.orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final subjects = snapshot.data!.docs
              .map(
                (doc) =>
                    Subject.fromMap(doc.id, doc.data() as Map<String, dynamic>),
              )
              .toList();

          double totalPoints = 0.0;
          double totalCredits = 0.0;

          for (var s in subjects) {
            totalPoints += s.grade * s.credits;
            totalCredits += s.credits;
          }

          final average = totalCredits > 0 ? totalPoints / totalCredits : 0.0;
          final gpa4 = _convertTo4Scale(average);

          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 30),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF22C55E), Color(0xFF15803D)],
                  ),
                ),
                child: Column(
                  children: [
                    const Text(
                      "Средний балл",
                      style: TextStyle(fontSize: 18, color: Colors.white70),
                    ),
                    Text(
                      average.toStringAsFixed(2),
                      style: const TextStyle(
                        fontSize: 68,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      "из 100 баллов • ${totalCredits.toStringAsFixed(1)} кредитов",
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(color: Colors.white38),
                    const SizedBox(height: 8),
                    Text(
                      "GPA (4.0) = ${gpa4.toStringAsFixed(2)}",
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Предметы",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "${subjects.length} шт.",
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: subjects.length,
                  itemBuilder: (context, index) {
                    final s = subjects[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(s.name),
                        subtitle: Text("${s.grade} × ${s.credits} кредитов"),
                        trailing: Text(
                          (s.grade * s.credits).toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  double _convertTo4Scale(double score) {
    if (score >= 95) return 4.0;
    if (score >= 90) return 3.7;
    if (score >= 85) return 3.3;
    if (score >= 80) return 3.0;
    if (score >= 75) return 2.7;
    if (score >= 70) return 2.3;
    if (score >= 65) return 2.0;
    if (score >= 60) return 1.7;
    if (score >= 55) return 1.3;
    if (score >= 50) return 1.0;
    return 0.0;
  }
}

// ==================== FRAME 2 - ВВОД ДАННЫХ ====================
class EnterDataScreen extends StatefulWidget {
  const EnterDataScreen({super.key});

  @override
  State<EnterDataScreen> createState() => _EnterDataScreenState();
}

class _EnterDataScreenState extends State<EnterDataScreen> {
  final currentAvgController = TextEditingController(text: '0');
  final completedController = TextEditingController(text: '0');
  final remainingController = TextEditingController(text: '0');
  final targetController = TextEditingController(text: '0');

  double? neededScore;

  void calculate() {
    final current = double.tryParse(currentAvgController.text) ?? 0;
    final completed = int.tryParse(completedController.text) ?? 0;
    final remaining = int.tryParse(remainingController.text) ?? 0;
    final target = double.tryParse(targetController.text) ?? 70;

    if (remaining <= 0) {
      setState(() => neededScore = target);
      return;
    }

    final totalNeeded = target * (completed + remaining);
    final alreadyGot = current * completed;
    final result = (totalNeeded - alreadyGot) / remaining;
    final needed = result.ceilToDouble().clamp(0.0, 100.0);

    setState(() => neededScore = needed);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ввод данных'),
        centerTitle: true,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF8FFF8), Colors.white],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Введите ваши данные',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Для точного расчёта',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const SizedBox(height: 32),

              _buildInputField(
                'Текущая средняя оценка',
                currentAvgController,
                Icons.trending_up,
              ),
              const SizedBox(height: 16),
              _buildInputField(
                'Получено оценок',
                completedController,
                Icons.check_circle_outline,
              ),
              const SizedBox(height: 16),
              _buildInputField(
                'Осталось оценок',
                remainingController,
                Icons.schedule,
              ),
              const SizedBox(height: 16),
              _buildInputField(
                'Целевая средняя',
                targetController,
                Icons.flag_outlined,
              ),

              const SizedBox(height: 40),

              ElevatedButton(
                onPressed: calculate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF22C55E),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 64),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 8,
                  shadowColor: const Color(0xFF22C55E).withOpacity(0.4),
                ),
                child: const Text(
                  'Рассчитать необходимые оценки',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),

              if (neededScore != null) ...[
                const SizedBox(height: 40),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF22C55E), Color(0xFF15803D)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'Нужно получать в среднем',
                        style: TextStyle(fontSize: 16, color: Colors.white70),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        neededScore!.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 68,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const Text(
                        'баллов на каждую оставшуюся работу',
                        style: TextStyle(fontSize: 16, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputField(
    String label,
    TextEditingController controller,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.12),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF22C55E), size: 32),
          const SizedBox(width: 20),
          Expanded(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: label,
                border: InputBorder.none,
                labelStyle: const TextStyle(fontSize: 16),
              ),
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== FRAME 3 - ПРОГРЕСС И АНАЛИЗ ====================
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Ваш прогресс')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('subjects')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text(
                'Пока нет предметов\nДобавьте их в профиле',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
            );
          }

          final subjects = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              final data = subjects[index].data() as Map<String, dynamic>;
              final name = data['name'] ?? 'Предмет';
              final target = (data['target'] ?? 70.0).toDouble();
              final current = (data['currentAverage'] ?? 0.0).toDouble();
              final total = data['totalAssignments'] ?? 10;
              final completed = data['completedAssignments'] ?? 0;
              final remaining = total - completed;

              final needed = remaining > 0
                  ? ((target * total) - (current * completed)) / remaining
                  : target;

              final Color neededColor = needed <= 75
                  ? Colors.green
                  : (needed <= 85 ? Colors.orange : Colors.red);

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SubjectDetailScreen(
                        subjectId: subjects[index].id,
                        name: name,
                        target: target,
                      ),
                    ),
                  ),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Текущая средняя',
                                  style: TextStyle(color: Colors.grey),
                                ),
                                Text(
                                  current.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Нужно минимум',
                                  style: TextStyle(color: Colors.grey),
                                ),
                                Text(
                                  needed.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: neededColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Text(
                              'Осталось оценок: ',
                              style: TextStyle(color: Colors.grey),
                            ),
                            Text(
                              remaining.toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ==================== ПОДРОБНЫЙ ЭКРАН ПРЕДМЕТА ====================
class SubjectDetailScreen extends StatelessWidget {
  final String subjectId;
  final String name;
  final double target;

  const SubjectDetailScreen({
    super.key,
    required this.subjectId,
    required this.name,
    required this.target,
  });

  double _readDouble(dynamic value) {
    if (value is int) return value.toDouble();
    if (value is double) return value;
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  int _readInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('subjects')
            .doc(subjectId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final grades =
              (data['grades'] as List<dynamic>?)
                  ?.map((value) => (value as num).toDouble())
                  .toList() ??
              [];
          final savedCompleted = _readInt(data['completedAssignments']);
          final hasFullExactHistory =
              grades.isNotEmpty && grades.length >= savedCompleted;
          final current = hasFullExactHistory
              ? grades.reduce((a, b) => a + b) / grades.length
              : (data['currentAverage'] ?? 0.0).toDouble();
          final completed = hasFullExactHistory
              ? grades.length
              : savedCompleted;
          final total = data['totalAssignments'] ?? 10;
          final remaining = total - completed;

          final needed = remaining > 0
              ? ((target * total) - (current * completed)) / remaining
              : target;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Card(
                  elevation: 5,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Текущая средняя',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                        Text(
                          current.toStringAsFixed(2),
                          style: const TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Цель: $target',
                          style: const TextStyle(fontSize: 18),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Выполнено оценок'),
                            Text(
                              '$completed / $total',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: total > 0 ? completed / total : 0,
                          backgroundColor: Colors.grey[300],
                          color: const Color(0xFF22C55E),
                          minHeight: 14,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: _infoCard(
                        'Нужно минимум',
                        needed.toStringAsFixed(1),
                        Colors.orange,
                      ),
                    ),
                    Expanded(
                      child: _infoCard(
                        'Осталось',
                        remaining.toString(),
                        Colors.blue,
                      ),
                    ),
                  ],
                ),

                if (grades.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'История точных оценок',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: grades
                                .map(
                                  (grade) => Chip(
                                    label: Text(grade.toStringAsFixed(1)),
                                    backgroundColor: grade < 50
                                        ? Colors.red.withOpacity(0.12)
                                        : grade < 70
                                        ? Colors.orange.withOpacity(0.12)
                                        : const Color(
                                            0xFF22C55E,
                                          ).withOpacity(0.12),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 30),

                ElevatedButton.icon(
                  onPressed: () =>
                      _addGrade(context, subjectId, current, completed),
                  icon: const Icon(Icons.add),
                  label: const Text('Добавить оценку'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    minimumSize: const Size(double.infinity, 56),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoCard(String title, String value, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addGrade(
    BuildContext context,
    String subjectId,
    double current,
    int completed,
  ) {
    final gradeController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Добавить оценку'),
        content: TextField(
          controller: gradeController,
          decoration: const InputDecoration(labelText: 'Оценка (0-100)'),
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              final newGrade = double.tryParse(gradeController.text) ?? 0;
              if (newGrade < 0 || newGrade > 100) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Оценка должна быть от 0 до 100'),
                  ),
                );
                return;
              }

              final subjectRef = FirebaseFirestore.instance
                  .collection('users')
                  .doc(FirebaseAuth.instance.currentUser!.uid)
                  .collection('subjects')
                  .doc(subjectId);

              await FirebaseFirestore.instance.runTransaction((
                transaction,
              ) async {
                final snapshot = await transaction.get(subjectRef);
                final data = snapshot.data() as Map<String, dynamic>? ?? {};
                final oldGrades =
                    (data['grades'] as List<dynamic>?)
                        ?.map((value) => (value as num).toDouble())
                        .toList() ??
                    [];
                final updatedGrades = [...oldGrades, newGrade];
                final oldAverage = _readDouble(data['currentAverage']);
                final oldCompleted = _readInt(data['completedAssignments']);
                final hasFullExactHistory =
                    oldGrades.isNotEmpty && oldGrades.length >= oldCompleted;
                final newCompleted = hasFullExactHistory
                    ? updatedGrades.length
                    : oldCompleted + 1;
                final newAverage = hasFullExactHistory
                    ? updatedGrades.reduce((a, b) => a + b) /
                          updatedGrades.length
                    : ((oldAverage * oldCompleted) + newGrade) / newCompleted;

                transaction.update(subjectRef, {
                  'grades': updatedGrades,
                  'currentAverage': newAverage,
                  'completedAssignments': newCompleted,
                });
              });

              Navigator.pop(dialogContext);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }
}

// ==================== AI GPA АНАЛИТИКА ====================
class AIGPAAnalyticsScreen extends StatelessWidget {
  const AIGPAAnalyticsScreen({super.key});

  double _toDouble(dynamic value, [double fallback = 0.0]) {
    if (value == null) return fallback;
    if (value is int) return value.toDouble();
    if (value is double) return value;
    return double.tryParse(value.toString()) ?? fallback;
  }

  int _toInt(dynamic value, [int fallback = 0]) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }

  List<double> _gradesFromData(Map<String, dynamic> data) {
    final rawGrades = data['grades'];
    if (rawGrades is! List) return [];

    return rawGrades
        .map((value) => _toDouble(value, -1))
        .where((grade) => grade >= 0 && grade <= 100)
        .toList();
  }

  double _average(List<double> grades) {
    if (grades.isEmpty) return 0.0;
    return grades.reduce((a, b) => a + b) / grades.length;
  }

  double _trend(List<double> grades) {
    if (grades.length < 4) return 0.0;
    final middle = (grades.length / 2).floor();
    final firstPart = grades.take(middle).toList();
    final lastPart = grades.skip(middle).toList();
    return _average(lastPart) - _average(firstPart);
  }

  String _trendText(List<double> grades) {
    if (grades.length < 4) return 'мало данных';
    final trend = _trend(grades);
    if (trend >= 7) return 'заметный рост';
    if (trend >= 3) return 'лёгкий рост';
    if (trend <= -7) return 'сильное падение';
    if (trend <= -3) return 'лёгкое падение';
    return 'стабильно';
  }

  String _stabilityText(List<double> grades) {
    if (grades.length < 3) return 'мало данных';
    final avg = _average(grades);
    final variance =
        grades
            .map((grade) => (grade - avg) * (grade - avg))
            .reduce((a, b) => a + b) /
        grades.length;
    final spread = math.sqrt(variance);

    if (spread <= 6) return 'оценки стабильные';
    if (spread <= 12) return 'есть небольшие скачки';
    return 'оценки сильно скачут';
  }

  String _lastGradesText(List<double> grades) {
    if (grades.isEmpty) return 'точных оценок пока нет';
    return grades
        .skip(grades.length > 5 ? grades.length - 5 : 0)
        .map((grade) => grade.toStringAsFixed(0))
        .join(', ');
  }

  String _gradePatternAdvice(
    double current,
    double target,
    double needed,
    int remaining,
    List<double> grades,
  ) {
    if (grades.isEmpty) {
      return _aiAdvice(current, target, needed, remaining);
    }

    final lowGrades = grades.where((grade) => grade < 50).length;
    final lastThree = grades
        .skip(grades.length > 3 ? grades.length - 3 : 0)
        .toList();
    final lastAverage = _average(lastThree);
    final trend = _trend(grades);
    final lastGrades = _lastGradesText(grades);

    if (lowGrades > 0 && current < 60) {
      return 'AI анализ: последние оценки: $lastGrades. Есть $lowGrades оценк(и) ниже 50, поэтому риск ретейка высокий. Сначала закрой самые слабые темы и держи следующие работы минимум на ${needed.clamp(70.0, 100.0).toStringAsFixed(0)}+.';
    }

    if (needed > 100) {
      return 'AI анализ: последние оценки: $lastGrades. Даже 100 на оставшихся работах может не хватить для цели ${target.toStringAsFixed(0)}. Нужны дополнительные баллы или пересмотр цели.';
    }

    if (trend <= -7) {
      return 'AI анализ: последние оценки: $lastGrades. Видно падение: новые оценки ниже старых примерно на ${trend.abs().toStringAsFixed(1)} балла. Риск растёт, ближайшие работы нужно писать выше ${needed.clamp(0.0, 100.0).toStringAsFixed(0)}.';
    }

    if (trend >= 7 && current < target) {
      return 'AI анализ: последние оценки: $lastGrades. Хороший рост, но средний балл ещё ниже цели. Если удержишь темп около ${lastAverage.toStringAsFixed(0)}, шанс выйти на цель высокий.';
    }

    if (needed >= 85) {
      return 'AI анализ: последние оценки: $lastGrades. Средний балл ${current.toStringAsFixed(1)}, а дальше нужно около ${needed.toStringAsFixed(1)}. Ошибок почти нельзя допускать.';
    }

    if (needed >= 75) {
      return 'AI анализ: последние оценки: $lastGrades. Ситуация рабочая, но расслабляться нельзя: держи следующие оценки не ниже ${needed.toStringAsFixed(0)}.';
    }

    if (remaining <= 0) {
      return current >= target
          ? 'AI анализ: последние оценки: $lastGrades. Цель достигнута, итоговая траектория нормальная.'
          : 'AI анализ: последние оценки: $lastGrades. Работы закончились, а средний ниже цели. Проверь пересдачу или дополнительные баллы.';
    }

    return 'AI анализ: последние оценки: $lastGrades. Тренд: ${_trendText(grades)}, ${_stabilityText(grades)}. Сейчас достаточно держать следующие работы примерно на ${needed.clamp(0.0, 100.0).toStringAsFixed(0)}+.';
  }

  double _convertTo4Scale(double score) {
    if (score >= 95) return 4.0;
    if (score >= 90) return 3.7;
    if (score >= 85) return 3.3;
    if (score >= 80) return 3.0;
    if (score >= 75) return 2.7;
    if (score >= 70) return 2.3;
    if (score >= 65) return 2.0;
    if (score >= 60) return 1.7;
    if (score >= 55) return 1.3;
    if (score >= 50) return 1.0;
    return 0.0;
  }

  String _riskTitle(double current, double needed, int remaining) {
    if (current < 50) return 'Высокий риск ретейка';
    if (needed > 100) return 'Цель почти недостижима';
    if (needed >= 85) return 'Высокий риск';
    if (needed >= 75) return 'Средний риск';
    if (remaining <= 0 && current < 70) return 'Нужна пересдача';
    return 'Стабильно';
  }

  String _aiAdvice(
    double current,
    double target,
    double needed,
    int remaining,
  ) {
    if (current < 50) {
      return 'AI совет: срочно подними средний балл. Начни с ближайших работ и уточни возможность добора баллов.';
    }

    if (needed > 100) {
      return 'AI совет: текущей траектории недостаточно для цели ${target.toStringAsFixed(1)}. Лучше пересчитать цель или искать дополнительные задания.';
    }

    if (needed >= 85) {
      return 'AI совет: риск высокий. На оставшихся работах нужно почти отличное выполнение. Сделай приоритетом этот предмет.';
    }

    if (needed >= 75) {
      return 'AI совет: риск есть, но всё контролируемо. Держи оценки выше ${needed.toStringAsFixed(1)} и не пропускай задания.';
    }

    if (remaining <= 0) {
      return current >= target
          ? 'AI совет: цель достигнута. Главное — сохранить результат.'
          : 'AI совет: заданий больше не осталось, результат ниже цели. Проверь возможность пересдачи или дополнительных баллов.';
    }

    return 'AI совет: всё идёт нормально. Продолжай держать средний темп и обновляй оценки после каждой работы.';
  }

  Color _riskColor(double current, double needed, int remaining) {
    if (current < 50 || needed > 100 || needed >= 85) return Colors.red;
    if (needed >= 75) return Colors.orange;
    if (remaining <= 0 && current < 70) return Colors.red;
    return const Color(0xFF22C55E);
  }

  IconData _riskIcon(double current, double needed, int remaining) {
    if (current < 50 || needed > 100 || needed >= 85) {
      return Icons.warning_amber_rounded;
    }
    if (needed >= 75) return Icons.priority_high;
    return Icons.verified_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('Не авторизован')));
    }

    final subjectsRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('subjects');

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI GPA Аналитика'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: subjectsRef.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Добавьте предметы, чтобы AI смог оценить GPA и риск ретейка',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, color: Colors.grey),
                ),
              ),
            );
          }

          double totalPoints = 0;
          double totalCredits = 0;
          int highRiskCount = 0;

          final analyzedSubjects = docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;

            final name = data['name'] ?? 'Предмет';
            final grades = _gradesFromData(data);
            final savedCompleted = _toInt(data['completedAssignments'], 0);
            final hasFullExactHistory =
                grades.isNotEmpty && grades.length >= savedCompleted;
            final current = hasFullExactHistory
                ? _average(grades)
                : data.containsKey('currentAverage')
                ? _toDouble(data['currentAverage'])
                : _toDouble(data['grade']);
            final credits = _toDouble(data['credits'], 1.0);
            final target = _toDouble(data['target'], 70.0);
            final totalAssignments = _toInt(data['totalAssignments'], 10);
            final completedAssignments = _toInt(
              data['completedAssignments'],
              current > 0 ? 1 : 0,
            );
            final completed = hasFullExactHistory
                ? grades.length
                : completedAssignments;

            final remaining = (totalAssignments - completed)
                .clamp(0, 999)
                .toInt();

            final needed = remaining > 0
                ? ((target * totalAssignments) - (current * completed)) /
                      remaining
                : target;

            final riskColor = _riskColor(current, needed, remaining);

            if (riskColor == Colors.red) {
              highRiskCount++;
            }

            totalPoints += current * credits;
            totalCredits += credits;

            return {
              'name': name,
              'current': current,
              'target': target,
              'credits': credits,
              'grades': grades,
              'remaining': remaining,
              'needed': needed,
              'riskColor': riskColor,
            };
          }).toList();

          final average = totalCredits > 0 ? totalPoints / totalCredits : 0.0;
          final gpa4 = _convertTo4Scale(average);

          String globalAdvice;
          if (average < 50) {
            globalAdvice =
                'AI предупреждение: общий балл ниже проходного уровня. Есть серьёзный риск ретейка.';
          } else if (highRiskCount > 0) {
            globalAdvice =
                'AI предупреждение: $highRiskCount предмет(а) требуют внимания. Начни с красных карточек.';
          } else if (average < 70) {
            globalAdvice =
                'AI совет: GPA пока ниже комфортного уровня. Подними слабые предметы до 70+.';
          } else {
            globalAdvice =
                'AI совет: GPA выглядит стабильно. Продолжай обновлять оценки, чтобы прогноз был точнее.';
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Colors.deepPurple, Color(0xFF6D28D9)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.psychology,
                        color: Colors.white,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'AI GPA прогноз',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      Text(
                        average.toStringAsFixed(2),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 58,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'GPA 4.0: ${gpa4.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        globalAdvice,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: _summaryCard(
                        'Предметов',
                        docs.length.toString(),
                        Icons.school,
                        Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _summaryCard(
                        'Риск',
                        highRiskCount.toString(),
                        Icons.warning_amber_rounded,
                        highRiskCount > 0 ? Colors.red : Colors.green,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Контроль оценок',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),

                const SizedBox(height: 12),

                ...analyzedSubjects.map((item) {
                  final name = item['name'] as String;
                  final current = item['current'] as double;
                  final target = item['target'] as double;
                  final remaining = item['remaining'] as int;
                  final needed = item['needed'] as double;
                  final riskColor = item['riskColor'] as Color;
                  final grades = item['grades'] as List<double>;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.12),
                          blurRadius: 14,
                        ),
                      ],
                      border: Border.all(color: riskColor.withOpacity(0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: riskColor.withOpacity(0.12),
                              child: Icon(
                                _riskIcon(current, needed, remaining),
                                color: riskColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Text(
                              _riskTitle(current, needed, remaining),
                              style: TextStyle(
                                color: riskColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _miniMetric(
                              'Текущая',
                              current.toStringAsFixed(1),
                              Colors.black87,
                            ),
                            _miniMetric(
                              'Цель',
                              target.toStringAsFixed(1),
                              Colors.blue,
                            ),
                            _miniMetric(
                              'Нужно',
                              needed.clamp(0.0, 100.0).toStringAsFixed(1),
                              riskColor,
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        LinearProgressIndicator(
                          value: (current / 100).clamp(0.0, 1.0),
                          minHeight: 10,
                          backgroundColor: Colors.grey[200],
                          color: riskColor,
                        ),

                        const SizedBox(height: 14),

                        if (grades.isNotEmpty) ...[
                          Text(
                            'Последние оценки: ${_lastGradesText(grades)}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Тренд: ${_trendText(grades)} • ${_stabilityText(grades)}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        Text(
                          _gradePatternAdvice(
                            current,
                            target,
                            needed,
                            remaining,
                            grades,
                          ),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black87,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _summaryCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(title, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _miniMetric(String title, String value, Color color) {
    return Column(
      children: [
        Text(title, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

// ==================== ЭКРАН ПРОФИЛЯ ====================
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final String uid = FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Профиль'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _showLogoutDialog,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF22C55E), width: 4),
                ),
                child: const CircleAvatar(
                  radius: 60,
                  backgroundColor: Color(0xFF22C55E),
                  child: Icon(Icons.person, size: 80, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                FirebaseAuth.instance.currentUser?.email ?? 'Пользователь',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(height: 40),

            const Text(
              'Ваши предметы',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('subjects')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Text('Пока нет предметов'),
                    ),
                  );
                }

                final subjects = snapshot.data!.docs;

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: subjects.length,
                  itemBuilder: (context, index) {
                    final data = subjects[index].data() as Map<String, dynamic>;
                    final name = data['name'] ?? '';
                    final target = (data['target'] ?? 70.0).toDouble();
                    final current = (data['currentAverage'] ?? 0.0).toDouble();
                    final total = data['totalAssignments'] ?? 10;
                    final completed = data['completedAssignments'] ?? 0;
                    final remaining = total - completed;
                    final needed = remaining > 0
                        ? ((target * total) - (current * completed)) / remaining
                        : target;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ListTile(
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Средняя: ${current.toStringAsFixed(1)} • Осталось: $remaining',
                        ),
                        trailing: Text(
                          needed.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF22C55E),
                          ),
                        ),
                        onTap: () => _addGrade(
                          subjects[index].id,
                          current,
                          completed,
                          total,
                        ),
                        onLongPress: () =>
                            _deleteSubject(subjects[index].id, name),
                      ),
                    );
                  },
                );
              },
            ),

            const SizedBox(height: 30),

            ElevatedButton.icon(
              onPressed: _addSubject,
              icon: const Icon(Icons.add),
              label: const Text('Добавить новый предмет'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Выйти из аккаунта?'),
        content: const Text('Вы уверены?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
            child: const Text('Выйти', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _addSubject() {
    final nameController = TextEditingController();
    final currentController = TextEditingController(text: '0');
    final completedController = TextEditingController(text: '0');
    final totalController = TextEditingController(text: '10');
    final targetController = TextEditingController(text: '70');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новый предмет'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Название предмета',
                ),
              ),
              TextField(
                controller: currentController,
                decoration: const InputDecoration(labelText: 'Текущая средняя'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: completedController,
                decoration: const InputDecoration(labelText: 'Получено оценок'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: totalController,
                decoration: const InputDecoration(labelText: 'Всего оценок'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: targetController,
                decoration: const InputDecoration(labelText: 'Цель'),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              try {
                final currentAverage =
                    double.tryParse(currentController.text) ?? 0.0;
                final completedAssignments =
                    int.tryParse(completedController.text) ?? 0;

                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .collection('subjects')
                    .add({
                      'name': nameController.text.trim(),
                      'currentAverage': currentAverage,
                      'completedAssignments': completedAssignments,
                      'totalAssignments':
                          int.tryParse(totalController.text) ?? 10,
                      'target': double.tryParse(targetController.text) ?? 70.0,
                      'grades': <double>[],
                      'createdAt': FieldValue.serverTimestamp(),
                    });

                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Сохранено')));
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Ошибка сохранения: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
  }

  void _addGrade(String subjectId, double current, int completed, int total) {
    final gradeController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Добавить оценку'),
        content: TextField(
          controller: gradeController,
          decoration: const InputDecoration(labelText: 'Оценка'),
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              final newGrade = double.tryParse(gradeController.text) ?? 0;
              if (newGrade < 0 || newGrade > 100) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Оценка должна быть от 0 до 100'),
                  ),
                );
                return;
              }

              final subjectRef = FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('subjects')
                  .doc(subjectId);

              await FirebaseFirestore.instance.runTransaction((
                transaction,
              ) async {
                final snapshot = await transaction.get(subjectRef);
                final data = snapshot.data() as Map<String, dynamic>? ?? {};
                final oldGrades =
                    (data['grades'] as List<dynamic>?)
                        ?.map((value) => (value as num).toDouble())
                        .toList() ??
                    [];
                final updatedGrades = [...oldGrades, newGrade];
                final oldAverage = data['currentAverage'] is num
                    ? (data['currentAverage'] as num).toDouble()
                    : double.tryParse(
                            data['currentAverage']?.toString() ?? '',
                          ) ??
                          0.0;
                final oldCompleted = data['completedAssignments'] is num
                    ? (data['completedAssignments'] as num).toInt()
                    : int.tryParse(
                            data['completedAssignments']?.toString() ?? '',
                          ) ??
                          0;
                final hasFullExactHistory =
                    oldGrades.isNotEmpty && oldGrades.length >= oldCompleted;
                final newCompleted = hasFullExactHistory
                    ? updatedGrades.length
                    : oldCompleted + 1;
                final newAverage = hasFullExactHistory
                    ? updatedGrades.reduce((a, b) => a + b) /
                          updatedGrades.length
                    : ((oldAverage * oldCompleted) + newGrade) / newCompleted;

                transaction.update(subjectRef, {
                  'grades': updatedGrades,
                  'currentAverage': newAverage,
                  'completedAssignments': newCompleted,
                });
              });
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  void _deleteSubject(String subjectId, String subjectName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить предмет?'),
        content: Text('Вы уверены, что хотите удалить "$subjectName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('subjects')
                  .doc(subjectId)
                  .delete();
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Предмет "$subjectName" удалён')),
                );
              }
            },
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

// ==================== ЧАТ ПОДДЕРЖКИ ====================
class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key});

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  final List<Map<String, dynamic>> messages = [];
  final TextEditingController messageController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  void _sendMessage() async {
    if (messageController.text.trim().isEmpty) return;

    final userMessage = messageController.text.trim();
    final user = FirebaseAuth.instance.currentUser!;

    await FirebaseFirestore.instance.collection('support_messages').add({
      'userId': user.uid,
      'email': user.email,
      'message': userMessage,
      'timestamp': FieldValue.serverTimestamp(),
      'replied': false,
    });

    setState(() {
      messages.add({'isUser': true, 'text': userMessage});
    });

    messageController.clear();
    scrollController.animateTo(
      scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );

    Future.delayed(const Duration(seconds: 1), () {
      setState(() {
        messages.add({
          'isUser': false,
          'text': 'Спасибо! Мы рассмотрим ваше сообщение в течение 1-2 дней.',
        });
      });
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Поддержка')),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? const Center(
                    child: Text(
                      'Напишите нам любое сообщение',
                      style: TextStyle(fontSize: 17, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      return Align(
                        alignment: msg['isUser']
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: msg['isUser']
                                ? const Color(0xFF22C55E)
                                : Colors.grey[200],
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            msg['text'],
                            style: TextStyle(
                              color: msg['isUser']
                                  ? Colors.white
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: messageController,
                    decoration: InputDecoration(
                      hintText: 'Напишите сообщение...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      filled: true,
                      fillColor: Colors.grey[100],
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                FloatingActionButton(
                  onPressed: _sendMessage,
                  backgroundColor: const Color(0xFF22C55E),
                  child: const Icon(Icons.send, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== РАБОЧИЙ ЭКРАН НАСТРОЕК ====================
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool notificationsEnabled = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Учётная запись',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            _settingsTile(
              Icons.person,
              'Изменить никнейм',
              FirebaseAuth.instance.currentUser?.displayName ?? 'Не установлен',
              () => _changeNickname(),
            ),

            const SizedBox(height: 30),

            const Text(
              'Уведомления',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            _settingsTile(
              Icons.notifications,
              'Напоминания о добавлении оценок',
              'Ежедневно',
              null,
              trailing: Switch(
                value: notificationsEnabled,
                onChanged: (val) {
                  setState(() => notificationsEnabled = val);
                },
              ),
            ),

            const SizedBox(height: 30),

            const Text(
              'Поддержка',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            _settingsTile(
              Icons.email,
              'Написать разработчику',
              'nurkennurbek6@gmail.com',
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SupportChatScreen()),
              ),
            ),

            const SizedBox(height: 40),

            Center(
              child: TextButton.icon(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                },
                icon: const Icon(Icons.logout, color: Colors.red),
                label: const Text(
                  'Выйти из аккаунта',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingsTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback? onTap, {
    Widget? trailing,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF22C55E)),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }

  void _changeNickname() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Изменить никнейм'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Новый никнейм'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                await FirebaseAuth.instance.currentUser?.updateDisplayName(
                  controller.text.trim(),
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Никнейм обновлён')),
                  );
                }
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  void _sendEmail() async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: 'nurkennurbek6@gmail.com',
      query:
          'subject=Обратная связь по Kanto&body=Здравствуйте, Nurken!%0A%0AПишу по поводу...',
    );

    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Не удалось открыть почту')));
    }
  }
}

// ==================== ПАНЕЛЬ РАЗРАБОТЧИКА ====================
class DeveloperPanel extends StatelessWidget {
  const DeveloperPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Панель разработчика'),
        backgroundColor: Colors.orange,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.admin_panel_settings, size: 120, color: Colors.orange),
            SizedBox(height: 24),
            Text(
              'Режим разработчика',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12),
            Text(
              'Здесь будут сообщения пользователей',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
