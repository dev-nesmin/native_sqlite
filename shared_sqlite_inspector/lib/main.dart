import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/connection_screen.dart';

void main() {
  runApp(const SharedSqliteDevToolsExtension());
}

class SharedSqliteDevToolsExtension extends StatelessWidget {
  const SharedSqliteDevToolsExtension({super.key});

  @override
  Widget build(BuildContext context) {
    return const DevToolsExtension(child: SQLiteInspectorApp());
  }
}

class SQLiteInspectorApp extends StatelessWidget {
  const SQLiteInspectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'shared_sqlite',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.from(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0277BD),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const Scaffold(body: ConnectionScreen()),
    );
  }
}
