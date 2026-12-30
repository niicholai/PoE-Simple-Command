import 'package:material_ui/material_ui.dart';

import 'src/planner/mvp_workflow.dart';
import 'src/ui/psc_mvp_screen.dart';
import 'src/ui/psc_theme.dart';

void main() {
  runApp(const PscApp());
}

class PscApp extends StatelessWidget {
  const PscApp({super.key, this.workflow});

  static const String title = pscAppTitle;

  final MvpWorkflow? workflow;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: title,
      debugShowCheckedModeBanner: false,
      theme: buildPscTheme(),
      home: PscMvpScreen(workflow: workflow),
    );
  }
}
