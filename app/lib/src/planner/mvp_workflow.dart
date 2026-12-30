import '../calculator/calculator_contract.dart';
import '../calculator/calculator_engine.dart';
import '../calculator/process_calculator_engine.dart';
import '../guide/guide_build_parser.dart';
import '../save/planner_save_repository.dart';
import '../save/save_exceptions.dart';
import '../save/save_models.dart';
import 'gear_replacement_preview.dart';
import 'pob2_share_code.dart';
import 'pob2_xml_importer.dart';
import 'planner_commands.dart';
import 'planner_state.dart';
import 'support_replacement_preview.dart';

typedef Pob2FilePickerCallback = Future<String?> Function();
typedef GuideFilePickerCallback = Future<String?> Function();

enum MvpWorkflowPhase { idle, importing, previewing }

enum MvpWorkflowErrorKind {
  importFailed,
  calculationFailed,
  saveFailed,
  loadFailed,
  editFailed,
  sourceUnavailable,
}

enum PlannerSourceOption { characterSnapshot, newPassiveTree, guideFile }

extension PlannerSourceOptionDetails on PlannerSourceOption {
  String get label {
    return switch (this) {
      PlannerSourceOption.characterSnapshot =>
        'Character snapshot (PoB2 XML or share code)',
      PlannerSourceOption.newPassiveTree => 'New plan (passive tree)',
      PlannerSourceOption.guideFile => 'Guide file (Mobalytics/Maxroll)',
    };
  }

  bool get isAvailable =>
      this == PlannerSourceOption.characterSnapshot ||
      this == PlannerSourceOption.guideFile;

  String get unavailableReason {
    return switch (this) {
      PlannerSourceOption.characterSnapshot => '',
      PlannerSourceOption.newPassiveTree =>
        'New plan creation is added with passive tree editing in P09.',
      PlannerSourceOption.guideFile => '',
    };
  }
}

final class MvpWorkflowError {
  const MvpWorkflowError({
    required this.kind,
    required this.title,
    required this.message,
  });

  final MvpWorkflowErrorKind kind;
  final String title;
  final String message;
}

final class SupportChoice {
  const SupportChoice({
    required this.supportId,
    required this.gemId,
    required this.displayName,
    required this.template,
  });

  final GemId supportId;
  final String gemId;
  final String displayName;
  final SupportGemTemplate template;
}

const Object _unset = Object();

final class MvpWorkflowState {
  const MvpWorkflowState({
    this.plan,
    this.selectedPath,
    this.guideRecommendation,
    this.guidePath,
    this.targetChoices = const <SupportChoice>[],
    this.selectedTargetSupportId,
    this.replacementChoices = const <SupportChoice>[],
    this.selectedReplacementGemId,
    this.preview,
    this.selectedGearSlotId,
    this.selectedGearCandidateSlotId,
    this.gearPreview,
    this.phase = MvpWorkflowPhase.idle,
    this.error,
    this.savedPlans = const <SavedPlanSummary>[],
    this.currentSave,
    this.history = const PlannerEditHistory(),
    this.cleanWorkingRevisionId,
    this.cleanSelectedSkillGroupId,
    this.pendingSourceSwitch,
    this.pendingReopenSaveId,
    this.pendingShareCode,
  });

  final PlannerState? plan;
  final String? selectedPath;
  final GuideRecommendation? guideRecommendation;
  final String? guidePath;
  final List<SupportChoice> targetChoices;
  final String? selectedTargetSupportId;
  final List<SupportChoice> replacementChoices;
  final String? selectedReplacementGemId;
  final SupportReplacementPreview? preview;
  final String? selectedGearSlotId;
  final String? selectedGearCandidateSlotId;
  final GearReplacementPreview? gearPreview;
  final MvpWorkflowPhase phase;
  final MvpWorkflowError? error;
  final List<SavedPlanSummary> savedPlans;
  final SavedPlanSummary? currentSave;
  final PlannerEditHistory history;
  final RevisionId? cleanWorkingRevisionId;
  final SkillGroupId? cleanSelectedSkillGroupId;
  final PlannerSourceOption? pendingSourceSwitch;
  final SaveId? pendingReopenSaveId;
  final String? pendingShareCode;

  bool get isBusy => phase != MvpWorkflowPhase.idle;

  bool get hasPendingPlanChange =>
      pendingSourceSwitch != null ||
      pendingReopenSaveId != null ||
      pendingShareCode != null;

  bool get hasUnsavedEdits {
    final currentPlan = plan;
    if (currentPlan == null) {
      return false;
    }
    return cleanWorkingRevisionId != currentPlan.working.id ||
        cleanSelectedSkillGroupId != currentPlan.selectedSkillGroupId;
  }

  SupportChoice? get selectedTarget {
    final key = selectedTargetSupportId;
    if (key == null) {
      return null;
    }
    for (final choice in targetChoices) {
      if (choice.supportId.value == key) {
        return choice;
      }
    }
    return null;
  }

  SupportChoice? get selectedReplacement {
    final key = selectedReplacementGemId;
    if (key == null) {
      return null;
    }
    for (final choice in replacementChoices) {
      if (choice.gemId == key) {
        return choice;
      }
    }
    return null;
  }

  EquipmentSlot? get selectedGearSlot {
    final plan = this.plan;
    final key = selectedGearSlotId;
    if (plan == null || key == null) {
      return null;
    }
    for (final slot in plan.working.snapshot.slots) {
      if (slot.id.value == key) {
        return slot;
      }
    }
    return null;
  }

  EquipmentSlot? get selectedGearCandidateSlot {
    final plan = this.plan;
    final key = selectedGearCandidateSlotId;
    if (plan == null || key == null) {
      return null;
    }
    for (final slot in plan.working.snapshot.slots) {
      if (slot.id.value == key) {
        return slot;
      }
    }
    return null;
  }

  MvpWorkflowState copyWith({
    Object? plan = _unset,
    Object? selectedPath = _unset,
    Object? guideRecommendation = _unset,
    Object? guidePath = _unset,
    Object? targetChoices = _unset,
    Object? selectedTargetSupportId = _unset,
    Object? replacementChoices = _unset,
    Object? selectedReplacementGemId = _unset,
    Object? preview = _unset,
    Object? selectedGearSlotId = _unset,
    Object? selectedGearCandidateSlotId = _unset,
    Object? gearPreview = _unset,
    MvpWorkflowPhase? phase,
    Object? error = _unset,
    Object? savedPlans = _unset,
    Object? currentSave = _unset,
    Object? history = _unset,
    Object? cleanWorkingRevisionId = _unset,
    Object? cleanSelectedSkillGroupId = _unset,
    Object? pendingSourceSwitch = _unset,
    Object? pendingReopenSaveId = _unset,
    Object? pendingShareCode = _unset,
  }) {
    return MvpWorkflowState(
      plan: identical(plan, _unset) ? this.plan : plan as PlannerState?,
      selectedPath: identical(selectedPath, _unset)
          ? this.selectedPath
          : selectedPath as String?,
      guideRecommendation: identical(guideRecommendation, _unset)
          ? this.guideRecommendation
          : guideRecommendation as GuideRecommendation?,
      guidePath: identical(guidePath, _unset)
          ? this.guidePath
          : guidePath as String?,
      targetChoices: identical(targetChoices, _unset)
          ? this.targetChoices
          : List<SupportChoice>.unmodifiable(
              targetChoices as List<SupportChoice>,
            ),
      selectedTargetSupportId: identical(selectedTargetSupportId, _unset)
          ? this.selectedTargetSupportId
          : selectedTargetSupportId as String?,
      replacementChoices: identical(replacementChoices, _unset)
          ? this.replacementChoices
          : List<SupportChoice>.unmodifiable(
              replacementChoices as List<SupportChoice>,
            ),
      selectedReplacementGemId: identical(selectedReplacementGemId, _unset)
          ? this.selectedReplacementGemId
          : selectedReplacementGemId as String?,
      preview: identical(preview, _unset)
          ? this.preview
          : preview as SupportReplacementPreview?,
      selectedGearSlotId: identical(selectedGearSlotId, _unset)
          ? this.selectedGearSlotId
          : selectedGearSlotId as String?,
      selectedGearCandidateSlotId:
          identical(selectedGearCandidateSlotId, _unset)
          ? this.selectedGearCandidateSlotId
          : selectedGearCandidateSlotId as String?,
      gearPreview: identical(gearPreview, _unset)
          ? this.gearPreview
          : gearPreview as GearReplacementPreview?,
      phase: phase ?? this.phase,
      error: identical(error, _unset) ? this.error : error as MvpWorkflowError?,
      savedPlans: identical(savedPlans, _unset)
          ? this.savedPlans
          : List<SavedPlanSummary>.unmodifiable(
              savedPlans as List<SavedPlanSummary>,
            ),
      currentSave: identical(currentSave, _unset)
          ? this.currentSave
          : currentSave as SavedPlanSummary?,
      history: identical(history, _unset)
          ? this.history
          : history as PlannerEditHistory,
      cleanWorkingRevisionId: identical(cleanWorkingRevisionId, _unset)
          ? this.cleanWorkingRevisionId
          : cleanWorkingRevisionId as RevisionId?,
      cleanSelectedSkillGroupId: identical(cleanSelectedSkillGroupId, _unset)
          ? this.cleanSelectedSkillGroupId
          : cleanSelectedSkillGroupId as SkillGroupId?,
      pendingSourceSwitch: identical(pendingSourceSwitch, _unset)
          ? this.pendingSourceSwitch
          : pendingSourceSwitch as PlannerSourceOption?,
      pendingReopenSaveId: identical(pendingReopenSaveId, _unset)
          ? this.pendingReopenSaveId
          : pendingReopenSaveId as SaveId?,
      pendingShareCode: identical(pendingShareCode, _unset)
          ? this.pendingShareCode
          : pendingShareCode as String?,
    );
  }
}

final class MvpWorkflow {
  MvpWorkflow({
    required this.pickFile,
    this.pickGuideFile,
    required this.engineProvider,
    this.importer = const Pob2XmlImporter(),
    this.guideParser = const GuideBuildParser(),
    this.saveRepository,
    DateTime Function()? clock,
    Scenario? scenario,
    EngineVersion? engine,
    GameDataVersion? gameData,
  }) : _clock = clock ?? DateTime.now,
       scenario = scenario ?? Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
       engine = engine ?? EngineVersion('0.28.1'),
       gameData = gameData ?? GameDataVersion('1_0') {
    final repository = saveRepository;
    if (repository != null) {
      try {
        _state = MvpWorkflowState(savedPlans: repository.listSaves());
      } on SaveException {
        _state = const MvpWorkflowState();
      }
    }
  }

  final Pob2FilePickerCallback pickFile;
  final GuideFilePickerCallback? pickGuideFile;
  final CalculatorEngine Function() engineProvider;
  final Pob2XmlImporter importer;
  final GuideBuildParser guideParser;
  final PlannerSaveRepository? saveRepository;
  final DateTime Function() _clock;
  final Scenario scenario;
  final EngineVersion engine;
  final GameDataVersion gameData;

  final List<void Function()> _listeners = <void Function()>[];
  MvpWorkflowState _state = const MvpWorkflowState();
  int _previewSequence = 0;

  MvpWorkflowState get state => _state;

  bool get supportsSaving => saveRepository != null;

  bool get canUndoEdit => _state.history.canUndo;

  void addListener(void Function() listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  void _notify() {
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
  }

  Future<void> openFile() {
    return requestSourceSwitch(PlannerSourceOption.characterSnapshot);
  }

  Future<void> importShareCode(String code) async {
    if (_state.isBusy) {
      return;
    }
    final trimmed = code.trim();
    try {
      const Pob2ShareCodeDecoder().decodeXml(trimmed);
    } on Pob2ShareCodeException catch (error) {
      _state = _state.copyWith(
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.importFailed,
          title: 'Import failed',
          message: error.message,
        ),
      );
      _notify();
      return;
    } catch (error) {
      _state = _state.copyWith(
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.importFailed,
          title: 'Import failed',
          message: _describeError(error),
        ),
      );
      _notify();
      return;
    }
    if (_state.plan != null && _state.hasUnsavedEdits) {
      _state = _state.copyWith(
        pendingSourceSwitch: PlannerSourceOption.characterSnapshot,
        pendingReopenSaveId: null,
        pendingShareCode: trimmed,
        error: null,
      );
      _notify();
      return;
    }
    await _performShareCodeImport(trimmed);
  }

  Future<void> requestSourceSwitch(PlannerSourceOption source) async {
    if (_state.isBusy) {
      return;
    }
    if (!source.isAvailable) {
      _state = _state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.sourceUnavailable,
          title: 'Source unavailable',
          message:
              '${source.label} is not available yet. '
              '${source.unavailableReason}',
        ),
      );
      _notify();
      return;
    }
    if (_state.plan != null && _state.hasUnsavedEdits) {
      _state = _state.copyWith(
        pendingSourceSwitch: source,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: null,
      );
      _notify();
      return;
    }
    await _performSourceSwitch(source);
  }

  void cancelPendingSourceSwitch() {
    if (_state.isBusy || !_state.hasPendingPlanChange) {
      return;
    }
    _state = _state.copyWith(
      pendingSourceSwitch: null,
      pendingReopenSaveId: null,
      pendingShareCode: null,
    );
    _notify();
  }

  Future<void> discardAndSwitchSource() async {
    if (_state.isBusy) {
      return;
    }
    final pendingSource = _state.pendingSourceSwitch;
    final pendingReopen = _state.pendingReopenSaveId;
    final pendingShareCode = _state.pendingShareCode;
    if (pendingSource == null &&
        pendingReopen == null &&
        pendingShareCode == null) {
      return;
    }
    _state = _state.copyWith(
      pendingSourceSwitch: null,
      pendingReopenSaveId: null,
      pendingShareCode: null,
      error: null,
    );
    _notify();
    if (pendingShareCode != null) {
      await _performShareCodeImport(pendingShareCode);
    } else if (pendingSource != null) {
      await _performSourceSwitch(pendingSource);
    } else if (pendingReopen != null) {
      _performOpenSavedPlan(pendingReopen);
    }
  }

  Future<void> saveAndSwitchSource(String name) async {
    if (_state.isBusy) {
      return;
    }
    final state = _state;
    final pendingSource = state.pendingSourceSwitch;
    final pendingReopen = state.pendingReopenSaveId;
    final pendingShareCode = state.pendingShareCode;
    if (pendingSource == null &&
        pendingReopen == null &&
        pendingShareCode == null) {
      return;
    }
    final plan = state.plan;
    if (plan == null) {
      _state = state.copyWith(
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: const MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: 'Open or reopen a plan before saving.',
        ),
      );
      _notify();
      return;
    }
    final repository = saveRepository;
    if (repository == null) {
      _state = state.copyWith(
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: const MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: 'Save storage is not configured.',
        ),
      );
      _notify();
      return;
    }
    try {
      final trimmed = name.trim();
      final currentSave = state.currentSave;
      final SavedPlanRecord record;
      if (currentSave != null &&
          (trimmed.isEmpty ||
              trimmed.toLowerCase() == currentSave.name.toLowerCase())) {
        record = repository.updateExisting(id: currentSave.id, state: plan);
      } else {
        record = repository.saveNew(name: name, state: plan);
      }
      final savedPlans = _loadSavedPlans(fallback: record.summary);
      _state = state.copyWith(
        savedPlans: savedPlans,
        currentSave: record.summary,
        cleanWorkingRevisionId: plan.working.id,
        cleanSelectedSkillGroupId: plan.selectedSkillGroupId,
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: null,
      );
      _notify();
      if (pendingShareCode != null) {
        await _performShareCodeImport(pendingShareCode);
      } else if (pendingSource != null) {
        await _performSourceSwitch(pendingSource);
      } else if (pendingReopen != null) {
        _performOpenSavedPlan(pendingReopen);
      }
    } on SaveException catch (error) {
      _state = state.copyWith(
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: error.message,
        ),
      );
      _notify();
    } catch (error) {
      _state = state.copyWith(
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: _describeError(error),
        ),
      );
      _notify();
    }
  }

  Future<void> _performSourceSwitch(PlannerSourceOption source) async {
    if (!source.isAvailable) {
      _state = _state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.sourceUnavailable,
          title: 'Source unavailable',
          message:
              '${source.label} is not available yet. '
              '${source.unavailableReason}',
        ),
      );
      _notify();
      return;
    }
    _state = _state.copyWith(
      phase: MvpWorkflowPhase.importing,
      error: null,
      pendingSourceSwitch: null,
      pendingReopenSaveId: null,
      pendingShareCode: null,
    );
    _notify();

    String? path;
    try {
      final picker = source == PlannerSourceOption.guideFile
          ? pickGuideFile
          : pickFile;
      if (picker == null) {
        _state = _state.copyWith(
          phase: MvpWorkflowPhase.idle,
          error: const MvpWorkflowError(
            kind: MvpWorkflowErrorKind.importFailed,
            title: 'Import failed',
            message: 'Guide file selection is not configured.',
          ),
        );
        _notify();
        return;
      }
      path = await picker();
    } catch (error) {
      _state = _state.copyWith(
        phase: MvpWorkflowPhase.idle,
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.importFailed,
          title: 'Import failed',
          message: 'Could not open the file picker: ${_describeError(error)}',
        ),
      );
      _notify();
      return;
    }
    if (path == null) {
      _state = _state.copyWith(phase: MvpWorkflowPhase.idle);
      _notify();
      return;
    }

    if (source == PlannerSourceOption.guideFile) {
      try {
        final guide = guideParser.importFile(
          path,
          importedAt: _clock().toUtc(),
        );
        _applyGuideRecommendation(guide, path);
      } on GuideBuildException catch (error) {
        _setImportFailure(error.message);
      } catch (error) {
        _setImportFailure(_describeError(error));
      }
      _notify();
      return;
    }

    try {
      final imported = importer.importFile(path, importedAt: _clock().toUtc());
      _applyImportedPlan(imported, selectedPath: path);
    } on Pob2ImportException catch (error) {
      _setImportFailure(error.message);
    } on PlannerModelException catch (error) {
      _setImportFailure(error.message);
    } catch (error) {
      _setImportFailure(_describeError(error));
    }
    _notify();
  }

  Future<void> _performShareCodeImport(String code) async {
    _state = _state.copyWith(
      phase: MvpWorkflowPhase.importing,
      error: null,
      pendingSourceSwitch: null,
      pendingReopenSaveId: null,
      pendingShareCode: null,
    );
    _notify();

    try {
      final xml = const Pob2ShareCodeDecoder().decodeXml(code);
      final imported = importer.importXml(
        xml,
        sourceName: 'PoB2 share code',
        importedAt: _clock().toUtc(),
      );
      _applyImportedPlan(imported);
    } on Pob2ShareCodeException catch (error) {
      _setImportFailure(error.message);
    } on Pob2ImportException catch (error) {
      _setImportFailure(error.message);
    } on PlannerModelException catch (error) {
      _setImportFailure(error.message);
    } catch (error) {
      _setImportFailure(_describeError(error));
    }
    _notify();
  }

  void _applyImportedPlan(Pob2ImportResult imported, {String? selectedPath}) {
    var selectedSkillGroupId = imported.selectedSkillGroupId;
    if (selectedSkillGroupId == null ||
        imported.snapshot.findSkillGroup(selectedSkillGroupId) == null) {
      final groups = imported.snapshot.skillGroups;
      selectedSkillGroupId = groups.isEmpty ? null : groups.first.id;
    }
    final plan = PlannerState.fromReference(
      reference: imported.reference,
      workingId: RevisionId('working-1'),
      selectedSkillGroupId: selectedSkillGroupId,
      scenario: scenario,
      engine: engine,
      gameData: gameData,
    );
    final choices = _buildChoices(plan);
    _state = MvpWorkflowState(
      plan: plan,
      selectedPath: selectedPath,
      targetChoices: choices.targets,
      selectedTargetSupportId: choices.selectedTargetId,
      replacementChoices: choices.replacements,
      selectedReplacementGemId: choices.selectedReplacementGemId,
      savedPlans: _state.savedPlans,
      currentSave: null,
      cleanWorkingRevisionId: plan.working.id,
      cleanSelectedSkillGroupId: plan.selectedSkillGroupId,
    );
  }

  void _applyGuideRecommendation(GuideRecommendation guide, String path) {
    _state = MvpWorkflowState(
      guideRecommendation: guide,
      guidePath: path,
      savedPlans: _state.savedPlans,
    );
  }

  void _setImportFailure(String message) {
    _state = _state.copyWith(
      phase: MvpWorkflowPhase.idle,
      error: MvpWorkflowError(
        kind: MvpWorkflowErrorKind.importFailed,
        title: 'Import failed',
        message: message,
      ),
    );
  }

  void selectSkillGroup(String groupId) {
    if (_state.isBusy) {
      return;
    }
    final state = _state;
    final plan = state.plan;
    if (plan == null) {
      return;
    }
    final SkillGroupId id;
    try {
      id = SkillGroupId(groupId);
    } on PlannerModelException {
      return;
    }
    if (plan.selectedSkillGroupId == id) {
      return;
    }
    if (plan.working.snapshot.findSkillGroup(id) == null) {
      return;
    }
    final updatedPlan = PlannerState(
      reference: plan.reference,
      working: plan.working,
      selectedSkillGroupId: id,
      scenario: plan.scenario,
      engine: plan.engine,
      gameData: plan.gameData,
      instanceToken: plan.instanceToken,
    );
    final choices = _buildChoices(updatedPlan);
    _state = state.copyWith(
      plan: updatedPlan,
      targetChoices: choices.targets,
      selectedTargetSupportId: choices.selectedTargetId,
      replacementChoices: choices.replacements,
      selectedReplacementGemId: choices.selectedReplacementGemId,
      preview: null,
      gearPreview: null,
      error: null,
    );
    _notify();
  }

  void selectTargetSupport(String supportId) {
    if (_state.isBusy) {
      return;
    }
    if (_state.selectedTargetSupportId == supportId) {
      return;
    }
    if (!_state.targetChoices.any(
      (choice) => choice.supportId.value == supportId,
    )) {
      return;
    }
    _state = _state.copyWith(selectedTargetSupportId: supportId, preview: null);
    _notify();
  }

  void selectReplacementSupport(String gemId) {
    if (_state.isBusy) {
      return;
    }
    if (_state.selectedReplacementGemId == gemId) {
      return;
    }
    if (!_state.replacementChoices.any((choice) => choice.gemId == gemId)) {
      return;
    }
    _state = _state.copyWith(selectedReplacementGemId: gemId, preview: null);
    _notify();
  }

  void selectGearSlot(String slotId) {
    if (_state.isBusy) {
      return;
    }
    final plan = _state.plan;
    if (plan == null || _state.selectedGearSlotId == slotId) {
      return;
    }
    if (!plan.working.snapshot.slots.any((slot) => slot.id.value == slotId)) {
      return;
    }
    _state = _state.copyWith(
      selectedGearSlotId: slotId,
      gearPreview: null,
      error: null,
    );
    _notify();
  }

  void selectGearCandidateSlot(String slotId) {
    if (_state.isBusy) {
      return;
    }
    final plan = _state.plan;
    if (plan == null || _state.selectedGearCandidateSlotId == slotId) {
      return;
    }
    EquipmentSlot? source;
    for (final slot in plan.working.snapshot.slots) {
      if (slot.id.value == slotId) {
        source = slot;
        break;
      }
    }
    if (source == null ||
        source.itemUnavailable ||
        source.itemId == null ||
        source.itemName == null ||
        source.itemText == null) {
      return;
    }
    _state = _state.copyWith(
      selectedGearCandidateSlotId: slotId,
      gearPreview: null,
      error: null,
    );
    _notify();
  }

  void saveCurrentPlan(String name) {
    if (_state.isBusy) {
      return;
    }
    final plan = _state.plan;
    if (plan == null) {
      _state = _state.copyWith(
        error: const MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: 'Open or reopen a plan before saving.',
        ),
      );
      _notify();
      return;
    }
    final repository = saveRepository;
    if (repository == null) {
      _state = _state.copyWith(
        error: const MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: 'Save storage is not configured.',
        ),
      );
      _notify();
      return;
    }
    try {
      final record = repository.saveNew(name: name, state: plan);
      final savedPlans = _loadSavedPlans(fallback: record.summary);
      _state = _state.copyWith(
        savedPlans: savedPlans,
        currentSave: record.summary,
        cleanWorkingRevisionId: plan.working.id,
        cleanSelectedSkillGroupId: plan.selectedSkillGroupId,
        error: null,
      );
    } on SaveException catch (error) {
      _state = _state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: error.message,
        ),
      );
    } catch (error) {
      _state = _state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.saveFailed,
          title: 'Save failed',
          message: _describeError(error),
        ),
      );
    }
    _notify();
  }

  void openSavedPlan(SaveId id) {
    if (_state.isBusy) {
      return;
    }
    if (_state.plan != null && _state.hasUnsavedEdits) {
      _state = _state.copyWith(
        pendingReopenSaveId: id,
        pendingSourceSwitch: null,
        pendingShareCode: null,
        error: null,
      );
      _notify();
      return;
    }
    _performOpenSavedPlan(id);
  }

  void _performOpenSavedPlan(SaveId id) {
    final repository = saveRepository;
    if (repository == null) {
      _state = _state.copyWith(
        pendingSourceSwitch: null,
        pendingReopenSaveId: null,
        pendingShareCode: null,
        error: const MvpWorkflowError(
          kind: MvpWorkflowErrorKind.loadFailed,
          title: 'Reopen failed',
          message: 'Save storage is not configured.',
        ),
      );
      _notify();
      return;
    }
    try {
      final record = repository.open(id);
      final choices = _buildChoices(record.state);
      final savedPlans = _loadSavedPlans();
      _state = MvpWorkflowState(
        plan: record.state,
        targetChoices: choices.targets,
        selectedTargetSupportId: choices.selectedTargetId,
        replacementChoices: choices.replacements,
        selectedReplacementGemId: choices.selectedReplacementGemId,
        savedPlans: savedPlans,
        currentSave: record.summary,
        cleanWorkingRevisionId: record.state.working.id,
        cleanSelectedSkillGroupId: record.state.selectedSkillGroupId,
      );
    } on Pob2ImportException catch (error) {
      _setLoadFailure(error.message);
    } on SaveException catch (error) {
      _setLoadFailure(error.message);
    } catch (error) {
      _setLoadFailure(_describeError(error));
    }
    _notify();
  }

  void _setLoadFailure(String message) {
    _state = _state.copyWith(
      error: MvpWorkflowError(
        kind: MvpWorkflowErrorKind.loadFailed,
        title: 'Reopen failed',
        message: message,
      ),
    );
  }

  List<SavedPlanSummary> _loadSavedPlans({SavedPlanSummary? fallback}) {
    final repository = saveRepository;
    if (repository == null) {
      return _state.savedPlans;
    }
    try {
      return List<SavedPlanSummary>.unmodifiable(repository.listSaves());
    } on SaveException {
      if (fallback == null) {
        return _state.savedPlans;
      }
      final byId = <SaveId, SavedPlanSummary>{
        for (final summary in _state.savedPlans) summary.id: summary,
        fallback.id: fallback,
      };
      final plans = byId.values.toList();
      plans.sort((left, right) {
        final bySavedAt = right.savedAt.compareTo(left.savedAt);
        if (bySavedAt != 0) {
          return bySavedAt;
        }
        return left.id.value.compareTo(right.id.value);
      });
      return List<SavedPlanSummary>.unmodifiable(plans);
    }
  }

  Future<void> previewSelectedReplacement() async {
    if (_state.isBusy) {
      return;
    }
    final state = _state;
    final plan = state.plan;
    final selectedSkillGroupId = plan?.selectedSkillGroupId;
    final target = state.selectedTarget;
    final replacement = state.selectedReplacement;
    if (plan == null ||
        selectedSkillGroupId == null ||
        target == null ||
        replacement == null) {
      _state = state.copyWith(
        error: const MvpWorkflowError(
          kind: MvpWorkflowErrorKind.calculationFailed,
          title: 'Preview unavailable',
          message:
              'Select a comparison skill group and a support to replace with '
              'an imported replacement support before previewing.',
        ),
      );
      _notify();
      return;
    }

    _previewSequence += 1;
    final requestIdPrefix = 'mvp-preview-$_previewSequence';
    _state = state.copyWith(
      phase: MvpWorkflowPhase.previewing,
      preview: null,
      error: null,
    );
    _notify();

    try {
      final engine = engineProvider();
      final service = PlannerPreviewService(engine: engine);
      final preview = await service.previewSupportReplacement(
        state: plan,
        edit: ReplaceSupportEdit(
          skillGroupId: selectedSkillGroupId,
          replacedSupportId: target.supportId,
          replacement: replacement.template,
        ),
        requestIdPrefix: requestIdPrefix,
      );
      _state = _state.copyWith(
        phase: MvpWorkflowPhase.idle,
        preview: preview,
        error: null,
      );
    } catch (error) {
      _state = _state.copyWith(
        phase: MvpWorkflowPhase.idle,
        preview: null,
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.calculationFailed,
          title: 'Calculation failed',
          message: _describeError(error),
        ),
      );
    }
    _notify();
  }

  void discardPreview() {
    if (_state.isBusy || _state.preview == null) {
      return;
    }
    _state = _state.copyWith(preview: null);
    _notify();
  }

  void applyPreviewedEdit() {
    if (_state.isBusy) {
      return;
    }
    final state = _state;
    final plan = state.plan;
    final preview = state.preview;
    final selectedSkillGroupId = plan?.selectedSkillGroupId;
    if (plan == null || preview == null || selectedSkillGroupId == null) {
      _setEditFailure(
        'Apply failed',
        'Preview a replacement before applying an edit.',
      );
      _notify();
      return;
    }
    try {
      final group = plan.working.snapshot.findSkillGroup(selectedSkillGroupId);
      final replacedName = _supportDisplayName(
        group?.supports ?? const <SkillGemSnapshot>[],
        preview.edit.replacedSupportId,
      );
      final command = PlannerCommand.fromSupportReplacementPreview(
        preview: preview,
        label:
            'Replace $replacedName with '
            '${preview.edit.replacement.displayName}',
      );
      final workspace = PlannerWorkspace(
        state: plan,
        history: state.history,
      ).applyCommand(command);
      final choices = _buildChoices(workspace.state);
      _state = state.copyWith(
        plan: workspace.state,
        history: workspace.history,
        targetChoices: choices.targets,
        selectedTargetSupportId: choices.selectedTargetId,
        replacementChoices: choices.replacements,
        selectedReplacementGemId: choices.selectedReplacementGemId,
        preview: null,
        gearPreview: null,
        error: null,
      );
    } on PlannerEditException catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Apply failed',
          message: error.message,
        ),
      );
    } on Pob2ImportException catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Apply failed',
          message: error.message,
        ),
      );
    } catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Apply failed',
          message: _describeError(error),
        ),
      );
    }
    _notify();
  }

  Future<void> previewSelectedGearReplacement() async {
    if (_state.isBusy) {
      return;
    }
    final state = _state;
    final plan = state.plan;
    final slot = state.selectedGearSlot;
    final candidateSlot = state.selectedGearCandidateSlot;
    if (plan == null || slot == null || candidateSlot == null) {
      _state = state.copyWith(
        error: const MvpWorkflowError(
          kind: MvpWorkflowErrorKind.calculationFailed,
          title: 'Preview unavailable',
          message:
              'Select a target slot and a concrete replacement item before '
              'previewing a gear replacement.',
        ),
      );
      _notify();
      return;
    }
    final ConcreteItemTemplate replacement;
    try {
      replacement = ConcreteItemTemplate.fromEquipmentSlot(candidateSlot);
    } on PlannerPreviewException catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.calculationFailed,
          title: 'Preview unavailable',
          message: error.message,
        ),
      );
      _notify();
      return;
    }

    _previewSequence += 1;
    final requestIdPrefix = 'mvp-gear-preview-$_previewSequence';
    _state = state.copyWith(
      phase: MvpWorkflowPhase.previewing,
      gearPreview: null,
      error: null,
    );
    _notify();

    try {
      final engine = engineProvider();
      final service = PlannerPreviewService(engine: engine);
      final preview = await service.previewGearReplacement(
        state: plan,
        edit: ReplaceGearEdit(slotId: slot.id, replacement: replacement),
        requestIdPrefix: requestIdPrefix,
      );
      _state = _state.copyWith(
        phase: MvpWorkflowPhase.idle,
        gearPreview: preview,
        error: null,
      );
    } catch (error) {
      _state = _state.copyWith(
        phase: MvpWorkflowPhase.idle,
        gearPreview: null,
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.calculationFailed,
          title: 'Calculation failed',
          message: _describeError(error),
        ),
      );
    }
    _notify();
  }

  void discardGearPreview() {
    if (_state.isBusy || _state.gearPreview == null) {
      return;
    }
    _state = _state.copyWith(gearPreview: null);
    _notify();
  }

  void applyPreviewedGearEdit() {
    if (_state.isBusy) {
      return;
    }
    final state = _state;
    final plan = state.plan;
    final preview = state.gearPreview;
    if (plan == null || preview == null) {
      _setEditFailure(
        'Apply failed',
        'Preview a gear replacement before applying an edit.',
      );
      _notify();
      return;
    }
    try {
      final slot = plan.working.snapshot.findSlot(preview.edit.slotId);
      final oldName = slot?.itemName ?? 'Empty slot';
      final command = PlannerCommand.fromGearReplacementPreview(
        preview: preview,
        label:
            'Replace ${slot?.displayLabel ?? preview.edit.slotId.value}: '
            '$oldName -> ${preview.edit.replacement.displayName}',
      );
      final workspace = PlannerWorkspace(
        state: plan,
        history: state.history,
      ).applyCommand(command);
      final choices = _buildChoices(workspace.state);
      _state = state.copyWith(
        plan: workspace.state,
        history: workspace.history,
        targetChoices: choices.targets,
        selectedTargetSupportId: choices.selectedTargetId,
        replacementChoices: choices.replacements,
        selectedReplacementGemId: choices.selectedReplacementGemId,
        preview: null,
        selectedGearCandidateSlotId: null,
        gearPreview: null,
        error: null,
      );
    } on PlannerEditException catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Apply failed',
          message: error.message,
        ),
      );
    } on Pob2ImportException catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Apply failed',
          message: error.message,
        ),
      );
    } catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Apply failed',
          message: _describeError(error),
        ),
      );
    }
    _notify();
  }

  void undoLastEdit() {
    if (_state.isBusy) {
      return;
    }
    final state = _state;
    final plan = state.plan;
    if (plan == null) {
      _setEditFailure('Undo failed', 'Open or reopen a plan before undoing.');
      _notify();
      return;
    }
    try {
      final workspace = PlannerWorkspace(
        state: plan,
        history: state.history,
      ).undo();
      final choices = _buildChoices(workspace.state);
      _state = state.copyWith(
        plan: workspace.state,
        history: workspace.history,
        targetChoices: choices.targets,
        selectedTargetSupportId: choices.selectedTargetId,
        replacementChoices: choices.replacements,
        selectedReplacementGemId: choices.selectedReplacementGemId,
        preview: null,
        gearPreview: null,
        error: null,
      );
    } on PlannerEditException catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Undo failed',
          message: error.message,
        ),
      );
    } catch (error) {
      _state = state.copyWith(
        error: MvpWorkflowError(
          kind: MvpWorkflowErrorKind.editFailed,
          title: 'Undo failed',
          message: _describeError(error),
        ),
      );
    }
    _notify();
  }

  void _setEditFailure(String title, String message) {
    _state = _state.copyWith(
      error: MvpWorkflowError(
        kind: MvpWorkflowErrorKind.editFailed,
        title: title,
        message: message,
      ),
    );
  }

  _BuiltChoices _buildChoices(PlannerState plan) {
    final snapshot = plan.working.snapshot;
    final selectedSkillGroupId = plan.selectedSkillGroupId;
    if (selectedSkillGroupId == null) {
      return const _BuiltChoices(
        targets: <SupportChoice>[],
        selectedTargetId: null,
        replacements: <SupportChoice>[],
        selectedReplacementGemId: null,
      );
    }
    final group = snapshot.findSkillGroup(selectedSkillGroupId);
    if (group == null) {
      throw const Pob2ImportException(
        'The imported build is missing its selected skill group.',
      );
    }
    final targets = <SupportChoice>[];
    for (final support in group.supports) {
      try {
        final template = SupportGemTemplate.fromSnapshot(support);
        targets.add(
          SupportChoice(
            supportId: support.id,
            gemId: template.gemId,
            displayName: support.displayName,
            template: template,
          ),
        );
      } on PlannerPreviewException {
        continue;
      }
    }

    final excludedGemIds = <String>{
      for (final support in group.supports) support.gemId ?? support.id.value,
    };
    final seenGemIds = <String>{};
    final replacements = <SupportChoice>[];
    for (final otherGroup in snapshot.skillGroups) {
      if (otherGroup.id == group.id) {
        continue;
      }
      for (final support in otherGroup.supports) {
        final gemId = support.gemId;
        if (gemId == null ||
            excludedGemIds.contains(gemId) ||
            seenGemIds.contains(gemId)) {
          continue;
        }
        try {
          final template = SupportGemTemplate.fromSnapshot(support);
          seenGemIds.add(gemId);
          replacements.add(
            SupportChoice(
              supportId: support.id,
              gemId: template.gemId,
              displayName: support.displayName,
              template: template,
            ),
          );
        } on PlannerPreviewException {
          continue;
        }
      }
    }

    String? selectedTargetId;
    for (final target in targets) {
      if (target.gemId == _preferredTargetGemId) {
        selectedTargetId = target.supportId.value;
        break;
      }
    }
    selectedTargetId ??= targets.isEmpty ? null : targets.first.supportId.value;

    String? selectedReplacementGemId;
    for (final replacement in replacements) {
      if (replacement.gemId == _preferredReplacementGemId) {
        selectedReplacementGemId = replacement.gemId;
        break;
      }
    }
    selectedReplacementGemId ??= replacements.isEmpty
        ? null
        : replacements.first.gemId;

    return _BuiltChoices(
      targets: List<SupportChoice>.unmodifiable(targets),
      selectedTargetId: selectedTargetId,
      replacements: List<SupportChoice>.unmodifiable(replacements),
      selectedReplacementGemId: selectedReplacementGemId,
    );
  }
}

const String _preferredTargetGemId =
    'Metadata/Items/Gems/SupportGemPersistence';
const String _preferredReplacementGemId =
    'Metadata/Items/Gems/SupportGemScattershot';

final class _BuiltChoices {
  const _BuiltChoices({
    required this.targets,
    required this.selectedTargetId,
    required this.replacements,
    required this.selectedReplacementGemId,
  });

  final List<SupportChoice> targets;
  final String? selectedTargetId;
  final List<SupportChoice> replacements;
  final String? selectedReplacementGemId;
}

String _supportDisplayName(List<SkillGemSnapshot> supports, GemId id) {
  for (final support in supports) {
    if (support.id == id) {
      return support.displayName;
    }
  }
  return id.value;
}

String _describeError(Object error) {
  if (error is PlannerPreviewException) {
    return error.message;
  }
  if (error is CalculatorProcessException) {
    return '${_processFailureLabel(error.failure)}: ${error.message}';
  }
  if (error is CalculatorContractException) {
    return error.message;
  }
  if (error is PlannerModelException) {
    return error.message;
  }
  if (error is Pob2ImportException) {
    return error.message;
  }
  if (error is SaveException) {
    return error.message;
  }
  if (error is PlannerEditException) {
    return error.message;
  }
  return error.toString();
}

String _processFailureLabel(CalculatorProcessFailure failure) {
  return switch (failure) {
    CalculatorProcessFailure.executableUnavailable =>
      'Calculator executable is unavailable',
    CalculatorProcessFailure.timeout => 'Calculator timed out',
    CalculatorProcessFailure.processFailed => 'Calculator process failed',
    CalculatorProcessFailure.malformedReply =>
      'Calculator returned malformed output',
    CalculatorProcessFailure.incompatibleReply =>
      'Calculator reply was incompatible',
  };
}
