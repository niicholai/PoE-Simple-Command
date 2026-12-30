import '../calculator/calculator_contract.dart';
import 'gear_replacement_preview.dart';
import 'planner_preview_contract.dart';
import 'planner_state.dart';
import 'pob2_xml_importer.dart';
import 'support_replacement_preview.dart';

class PlannerEditException implements Exception {
  const PlannerEditException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

final class PlannerCommandValidationException extends PlannerEditException {
  const PlannerCommandValidationException(super.message, {super.cause});
}

final class StalePlannerCommandException extends PlannerEditException {
  const StalePlannerCommandException(super.message, {super.cause});
}

final class PlannerUndoException extends PlannerEditException {
  const PlannerUndoException(super.message, {super.cause});
}

final class PlannerCommand {
  PlannerCommand({required this.review, required this.label}) {
    if (label.trim().isEmpty) {
      throw const PlannerCommandValidationException(
        'Command label must not be empty.',
      );
    }
  }

  factory PlannerCommand.fromSupportReplacementPreview({
    required SupportReplacementPreview preview,
    required String label,
  }) {
    return PlannerCommand(review: preview, label: label);
  }

  factory PlannerCommand.fromGearReplacementPreview({
    required GearReplacementPreview preview,
    required String label,
  }) {
    return PlannerCommand(review: preview, label: label);
  }

  final PlannerPreviewReview review;
  final String label;

  RevisionId get targetRevisionId => review.targetRevisionId;
  PlannerRevision get candidateRevision => review.candidateRevision;
  CalculatorRequest get reviewedRequest => review.baselineRequest;
  CalculatorRequest get reviewedCandidateRequest => review.candidateRequest;
  Object get planInstanceToken => review.planInstanceToken;
  bool get isVerifiedReview => review.isVerifiedReview;
}

final class PlannerHistoryEntry {
  const PlannerHistoryEntry({
    required this.command,
    required this.previousWorking,
  });

  final PlannerCommand command;
  final PlannerRevision previousWorking;

  RevisionId get appliedRevisionId => command.candidateRevision.id;
  String get label => command.label;
}

final class PlannerEditHistory {
  const PlannerEditHistory({this.entries = const <PlannerHistoryEntry>[]});

  final List<PlannerHistoryEntry> entries;

  bool get isNotEmpty => entries.isNotEmpty;
  bool get isEmpty => entries.isEmpty;
  bool get canUndo => entries.isNotEmpty;
  int get length => entries.length;

  PlannerHistoryEntry? get nextUndo {
    if (entries.isEmpty) {
      return null;
    }
    return entries.last;
  }

  PlannerEditHistory push(PlannerHistoryEntry entry) {
    return PlannerEditHistory(
      entries: List<PlannerHistoryEntry>.unmodifiable(<PlannerHistoryEntry>[
        ...entries,
        entry,
      ]),
    );
  }

  PlannerEditHistory pop() {
    if (entries.isEmpty) {
      throw const PlannerUndoException('No applied edit is available to undo.');
    }
    return PlannerEditHistory(
      entries: List<PlannerHistoryEntry>.unmodifiable(
        entries.sublist(0, entries.length - 1),
      ),
    );
  }
}

final class PlannerWorkspace {
  const PlannerWorkspace({
    required this.state,
    this.history = const PlannerEditHistory(),
  });

  final PlannerState state;
  final PlannerEditHistory history;

  bool get canUndo => history.canUndo;

  PlannerWorkspace applyCommand(PlannerCommand command) {
    _validateCommand(command);
    final entry = PlannerHistoryEntry(
      command: command,
      previousWorking: state.working,
    );
    return PlannerWorkspace(
      state: state.withWorkingRevision(command.candidateRevision),
      history: history.push(entry),
    );
  }

  PlannerWorkspace undo() {
    final entry = history.nextUndo;
    if (entry == null) {
      throw const PlannerUndoException('No applied edit is available to undo.');
    }
    if (state.working.id != entry.appliedRevisionId) {
      throw PlannerUndoException(
        'The current working revision "${state.working.id.value}" does not '
        'match the last applied edit "${entry.appliedRevisionId.value}".',
      );
    }
    return PlannerWorkspace(
      state: state.withWorkingRevision(entry.previousWorking),
      history: history.pop(),
    );
  }

  void _validateCommand(PlannerCommand command) {
    if (!command.isVerifiedReview) {
      throw const PlannerCommandValidationException(
        'The review was not produced by a successful calculator evaluation. '
        'Preview again before applying.',
      );
    }
    if (command.reviewedRequest.buildRevision !=
        command.targetRevisionId.value) {
      throw const PlannerCommandValidationException(
        'Reviewed request buildRevision must match the target revision.',
      );
    }
    if (command.candidateRevision.parentId != command.targetRevisionId) {
      throw const PlannerCommandValidationException(
        'Candidate revision must derive from the reviewed target revision.',
      );
    }
    final planToken = command.planInstanceToken;
    if (!identical(planToken, state.instanceToken)) {
      throw const StalePlannerCommandException(
        'The reviewed plan is no longer the active plan instance. Re-preview '
        'before applying.',
      );
    }
    final working = state.working;
    if (command.targetRevisionId != working.id) {
      throw StalePlannerCommandException(
        'The reviewed revision "${command.targetRevisionId.value}" is not '
        'the current working revision "${working.id.value}". Re-preview '
        'before applying.',
      );
    }
    if (command.reviewedRequest.buildRevision != working.id.value) {
      throw const StalePlannerCommandException(
        'The reviewed calculation request targets a different revision.',
      );
    }
    if (command.reviewedRequest.input.format != working.input.format ||
        command.reviewedRequest.input.xml != working.input.xml) {
      throw const StalePlannerCommandException(
        'The reviewed build input no longer matches the current working '
        'revision. Re-preview before applying.',
      );
    }
    final selectedSkillGroupId = state.selectedSkillGroupId;
    if (selectedSkillGroupId == null) {
      throw const PlannerCommandValidationException(
        'No comparison skill group is selected.',
      );
    }
    final selectedGroup = working.snapshot.findSkillGroup(selectedSkillGroupId);
    if (selectedGroup == null) {
      throw PlannerCommandValidationException(
        'Selected skill group "${selectedSkillGroupId.value}" is not '
        'available in working revision "${working.id.value}".',
      );
    }
    if (command.reviewedRequest.skillGroup.index != selectedGroup.index) {
      throw const StalePlannerCommandException(
        'The reviewed skill group no longer matches the selected comparison '
        'skill group. Re-preview before applying.',
      );
    }
    if (command.reviewedRequest.scenario.enemyPreset !=
            state.scenario.enemyPreset ||
        command.reviewedRequest.scenario.areaLevel !=
            state.scenario.areaLevel) {
      throw const StalePlannerCommandException(
        'The reviewed scenario no longer matches the current scenario. '
        'Re-preview before applying.',
      );
    }
    if (command.reviewedRequest.engine.version != state.engine.version) {
      throw const StalePlannerCommandException(
        'The reviewed engine version no longer matches the current engine.',
      );
    }
    if (command.reviewedRequest.gameData.version != state.gameData.version) {
      throw const StalePlannerCommandException(
        'The reviewed game-data version no longer matches the current '
        'game data.',
      );
    }
    if (command.candidateRevision.id == working.id) {
      throw const PlannerCommandValidationException(
        'Candidate revision ID must differ from the current working revision.',
      );
    }
    _validateCandidateState(command, selectedGroup);
  }

  void _validateCandidateState(
    PlannerCommand command,
    SkillGroupSnapshot selectedGroup,
  ) {
    final candidate = command.candidateRevision;
    final candidateRequest = command.reviewedCandidateRequest;
    if (candidateRequest.buildRevision != candidate.id.value) {
      throw const StalePlannerCommandException(
        'The reviewed candidate request targets a different revision.',
      );
    }
    if (candidateRequest.input.format != candidate.input.format ||
        candidateRequest.input.xml != candidate.input.xml) {
      throw const StalePlannerCommandException(
        'The candidate revision does not match the reviewed candidate input. '
        'Re-preview before applying.',
      );
    }
    if (candidateRequest.skillGroup.index !=
            command.reviewedRequest.skillGroup.index ||
        candidateRequest.scenario.enemyPreset !=
            command.reviewedRequest.scenario.enemyPreset ||
        candidateRequest.scenario.areaLevel !=
            command.reviewedRequest.scenario.areaLevel ||
        candidateRequest.engine.version !=
            command.reviewedRequest.engine.version ||
        candidateRequest.gameData.version !=
            command.reviewedRequest.gameData.version) {
      throw const StalePlannerCommandException(
        'The reviewed candidate calculation context does not match the '
        'reviewed baseline context.',
      );
    }
    if (candidate.input.format != BuildInputFormat.pob2Xml) {
      throw PlannerCommandValidationException(
        'Candidate input format "${candidate.input.format.wireName}" is not '
        'supported.',
      );
    }
    final candidateGroup = candidate.snapshot.findSkillGroup(selectedGroup.id);
    if (candidateGroup == null) {
      throw PlannerCommandValidationException(
        'Candidate revision is missing the selected skill group '
        '"${selectedGroup.id.value}".',
      );
    }
    if (candidateGroup.index != candidateRequest.skillGroup.index) {
      throw PlannerCommandValidationException(
        'Candidate skill group index ${candidateGroup.index} does not match '
        'the reviewed skill group index '
        '${candidateRequest.skillGroup.index}.',
      );
    }
    if (candidateGroup.index != selectedGroup.index) {
      throw const PlannerCommandValidationException(
        'Candidate skill group index does not match the working revision.',
      );
    }
    final Pob2ImportResult imported;
    try {
      imported = const Pob2XmlImporter().importXml(
        candidate.input.xml,
        sourceName: 'candidate.xml',
      );
    } on Pob2ImportException catch (error) {
      throw PlannerCommandValidationException(
        'Candidate revision input XML is invalid: ${error.message}',
        cause: error,
      );
    }
    final importedGroup = imported.snapshot.findSkillGroup(selectedGroup.id);
    if (importedGroup == null) {
      throw const PlannerCommandValidationException(
        'Candidate input XML is missing the selected skill group.',
      );
    }
    if (importedGroup.index != candidateGroup.index ||
        importedGroup.activeSkill.displayName !=
            candidateGroup.activeSkill.displayName ||
        !_sameStrings(
          importedGroup.supports.map((gem) => gem.displayName),
          candidateGroup.supports.map((gem) => gem.displayName),
        )) {
      throw const PlannerCommandValidationException(
        'Candidate revision snapshot does not match its input XML.',
      );
    }
    if (!_sameSlots(imported.snapshot.slots, candidate.snapshot.slots)) {
      throw const PlannerCommandValidationException(
        'Candidate revision snapshot slots do not match its input XML.',
      );
    }
  }
}

bool _sameSlots(List<EquipmentSlot> left, List<EquipmentSlot> right) {
  if (left.length != right.length) {
    return false;
  }
  for (var index = 0; index < left.length; index += 1) {
    final a = left[index];
    final b = right[index];
    if (a.id != b.id ||
        a.displayLabel != b.displayLabel ||
        a.itemId != b.itemId ||
        a.itemName != b.itemName ||
        a.itemText != b.itemText ||
        a.itemUnavailable != b.itemUnavailable) {
      return false;
    }
  }
  return true;
}

bool _sameStrings(Iterable<String> left, Iterable<String> right) {
  final leftList = left.toList();
  final rightList = right.toList();
  if (leftList.length != rightList.length) {
    return false;
  }
  for (var index = 0; index < leftList.length; index += 1) {
    if (leftList[index] != rightList[index]) {
      return false;
    }
  }
  return true;
}
