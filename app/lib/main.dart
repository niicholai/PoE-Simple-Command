import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const PscApp());
}

class PscApp extends StatelessWidget {
  const PscApp({super.key});

  static const String title = 'PoE Simple Command';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: title,
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color(0xFF244855)),
      ),
      home: const _HomeScreen(),
    );
  }
}

class _HomeScreen extends StatelessWidget {
  const _HomeScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(PscApp.title)),
      body: const Center(child: Text(PscApp.title)),
    );
  }
}
