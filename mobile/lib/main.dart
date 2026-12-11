import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

void main() => runApp(const EnglishMasterApp());

class EnglishMasterApp extends StatelessWidget {
  const EnglishMasterApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'English Master',
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<dynamic> exams = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadExams();
  }

  Future<void> loadExams() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/api/v1/exams'));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      setState(() {
        exams = jsonDecode(response.body) as List<dynamic>;
        loading = false;
      });
    } catch (e) {
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('English Master')),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null
        ? Center(child: Text('无法连接学习服务：$error'))
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Choose your learning path', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              for (final exam in exams)
                Card(child: ListTile(
                  title: Text(exam['name_zh'] as String),
                  subtitle: Text(exam['name'] as String),
                  trailing: const Icon(Icons.arrow_forward_ios),
                )),
            ],
          ),
  );
}
