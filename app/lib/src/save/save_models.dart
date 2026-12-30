import '../planner/planner_state.dart';
import 'save_exceptions.dart';

final class SaveId {
  SaveId(this.value) {
    if (value.isEmpty || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value)) {
      throw SaveValidationException(
        'Save ID "$value" must contain only letters, digits, hyphens, and '
        'underscores.',
      );
    }
  }

  final String value;

  @override
  bool operator ==(Object other) => other is SaveId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

final class SavedPlanSummary {
  const SavedPlanSummary({
    required this.id,
    required this.name,
    required this.savedAt,
  });

  final SaveId id;
  final String name;
  final DateTime savedAt;
}

final class SavedPlanRecord {
  const SavedPlanRecord({
    required this.id,
    required this.name,
    required this.savedAt,
    required this.state,
  });

  final SaveId id;
  final String name;
  final DateTime savedAt;
  final PlannerState state;

  SavedPlanSummary get summary =>
      SavedPlanSummary(id: id, name: name, savedAt: savedAt);
}
