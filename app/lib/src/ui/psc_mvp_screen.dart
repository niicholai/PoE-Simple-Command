import 'package:material_ui/material_ui.dart';

import '../calculator/calculator_contract.dart';
import '../../guide.dart';
import '../../planner.dart';
import '../../platform.dart';
import '../../save.dart';
import 'psc_glass.dart';
import 'psc_theme.dart';

class PscMvpScreen extends StatefulWidget {
  const PscMvpScreen({super.key, this.workflow});

  final MvpWorkflow? workflow;

  @override
  State<PscMvpScreen> createState() => _PscMvpScreenState();
}

class _PscMvpScreenState extends State<PscMvpScreen> {
  final TextEditingController _saveNameController = TextEditingController();
  final TextEditingController _shareCodeController = TextEditingController();
  final GlobalKey _headerAnchor = GlobalKey();
  final GlobalKey _workspaceAnchor = GlobalKey();
  final GlobalKey _sourceAnchor = GlobalKey();
  final GlobalKey _savedPlansAnchor = GlobalKey();
  final GlobalKey _messageAnchor = GlobalKey();
  Object? _lastPlanToken;
  late MvpWorkflowState _lastWorkflowState;
  bool _compareFocused = true;
  late MvpWorkflow _workflow;
  late bool _ownsWorkflow;

  @override
  void initState() {
    super.initState();
    _attachWorkflow(widget.workflow);
  }

  void _attachWorkflow(MvpWorkflow? provided) {
    if (provided != null) {
      _workflow = provided;
      _ownsWorkflow = false;
    } else {
      _workflow = MvpWorkflow(
        pickFile: FileSelectorPob2FilePicker.pickPob2File,
        pickGuideFile: FileSelectorPob2FilePicker.pickGuideFile,
        engineProvider: () {
          return Pob2RuntimeConfig.fromEnvironment().createEngine();
        },
        saveRepository: PlannerSaveRepository(
          directory: defaultPlannerSaveDirectory(),
        ),
      );
      _ownsWorkflow = true;
    }
    _lastPlanToken = _workflow.state.plan?.instanceToken;
    _lastWorkflowState = _workflow.state;
    _workflow.addListener(_onWorkflowChanged);
  }

  void _onWorkflowChanged() {
    final state = _workflow.state;
    final needsAttention =
        (state.error != null &&
            !identical(_lastWorkflowState.error, state.error)) ||
        (state.hasPendingPlanChange &&
            !_lastWorkflowState.hasPendingPlanChange);
    _lastWorkflowState = state;
    final planToken = state.plan?.instanceToken;
    final changedPlan = !identical(planToken, _lastPlanToken);
    if (changedPlan) {
      _lastPlanToken = planToken;
      _saveNameController.text = state.currentSave?.name ?? '';
    } else if (state.hasPendingPlanChange &&
        _saveNameController.text.trim().isEmpty &&
        state.currentSave != null) {
      _saveNameController.text = state.currentSave!.name;
    }
    if (mounted) {
      setState(() {});
      if (needsAttention || changedPlan) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && MediaQuery.sizeOf(context).width >= 1060) {
            _scrollTo(needsAttention ? _messageAnchor : _headerAnchor);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _workflow.removeListener(_onWorkflowChanged);
    if (_ownsWorkflow) {
      _workflow.dispose();
    }
    _saveNameController.dispose();
    _shareCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _workflow.state;
    return Scaffold(
      appBar: AppBar(title: const Text(pscAppTitle)),
      body: PscAtmosphere(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1060;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (wide)
                  _WorkspaceRail(
                    selectedIndex: state.plan != null && _compareFocused
                        ? 1
                        : 0,
                    onSelected: state.plan == null
                        ? null
                        : (index) {
                            setState(() => _compareFocused = index == 1);
                            _scrollTo(_workspaceAnchor);
                          },
                  ),
                Expanded(child: _buildWorkspace(state, wide: wide)),
              ],
            );
          },
        ),
      ),
    );
  }

  void _scrollTo(GlobalKey anchor) {
    final target = anchor.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 180),
      );
    }
  }

  Widget _buildWorkspace(MvpWorkflowState state, {required bool wide}) {
    final source = <Widget>[
      KeyedSubtree(
        key: _sourceAnchor,
        child: _SourceSwitcher(state: state, workflow: _workflow),
      ),
      _ShareCodePanel(workflow: _workflow, controller: _shareCodeController),
      if (_workflow.supportsSaving)
        KeyedSubtree(
          key: _savedPlansAnchor,
          child: _SavePanel(
            state: state,
            workflow: _workflow,
            saveNameController: _saveNameController,
          ),
        ),
    ];
    final hasPlan = state.plan != null;
    final guide = state.guideRecommendation;
    final character = hasPlan
        ? _CharacterInspectionPanel(
            state: state,
            workflow: _workflow,
            compact: wide && _compareFocused,
          )
        : null;
    final comparison = <Widget>[
      _GearReplacementPanel(state: state, workflow: _workflow),
      _ReplacementPanel(state: state, workflow: _workflow),
      _EditHistoryPanel(state: state, workflow: _workflow),
    ];
    return SingleChildScrollView(
      padding: EdgeInsets.all(wide ? 20 : 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1480),
          child: Column(
            spacing: 16,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PscFacetedHeader(
                key: _headerAnchor,
                child: _Header(
                  state: state,
                  workflow: _workflow,
                  onSources: wide && hasPlan
                      ? () => _scrollTo(_sourceAnchor)
                      : null,
                  onSavedPlans: wide && hasPlan && _workflow.supportsSaving
                      ? () => _scrollTo(_savedPlansAnchor)
                      : null,
                ),
              ),
              if (state.isBusy) _BusyBanner(phase: state.phase),
              if (state.error != null || state.hasPendingPlanChange)
                Column(
                  key: _messageAnchor,
                  spacing: 12,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (state.error != null) _ErrorBanner(error: state.error!),
                    if (state.hasPendingPlanChange)
                      _PendingSwitchPrompt(
                        state: state,
                        workflow: _workflow,
                        saveNameController: _saveNameController,
                      ),
                  ],
                ),
              if (!wide || !hasPlan) ...source,
              if (character == null && guide == null)
                const _EmptyState()
              else if (character == null && guide != null) ...<Widget>[
                _GuideSourcePanel(state: state),
                _GuideRecommendationsPanel(guide: guide),
              ] else if (wide) ...<Widget>[
                Row(
                  key: _workspaceAnchor,
                  spacing: 16,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: _compareFocused ? 2 : 3, child: character!),
                    Expanded(
                      flex: _compareFocused ? 3 : 2,
                      child: Column(
                        spacing: 16,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: comparison,
                      ),
                    ),
                  ],
                ),
                _SourcePanel(state: state),
                ...source,
              ] else ...<Widget>[
                _SourcePanel(state: state),
                character!,
                ...comparison,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceRail extends StatelessWidget {
  const _WorkspaceRail({required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationRail(
      extended: true,
      minExtendedWidth: 152,
      backgroundColor: const Color(0xE6081717),
      indicatorColor: pscPrimary,
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      destinations: const <NavigationRailDestination>[
        NavigationRailDestination(
          icon: Icon(Icons.person_outline),
          label: Text('Character'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.compare_arrows),
          label: Text('Compare'),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.state,
    required this.workflow,
    required this.onSources,
    required this.onSavedPlans,
  });

  final MvpWorkflowState state;
  final MvpWorkflow workflow;
  final VoidCallback? onSources;
  final VoidCallback? onSavedPlans;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = state.plan;
    final snapshot = plan?.working.snapshot;
    final selectedGroupId = plan?.selectedSkillGroupId;
    final group = selectedGroupId == null || snapshot == null
        ? null
        : snapshot.findSkillGroup(selectedGroupId);
    final ascendancy = snapshot?.character?.ascendancyName;
    final guide = state.guideRecommendation;
    final buildName = <String>[
      if (group != null) group.activeSkill.displayName,
      ?ascendancy,
    ].join(' ');
    final title =
        state.currentSave?.name ??
        (buildName.isEmpty ? guide?.name ?? 'Build planner' : buildName);
    final guideSummary = guide == null
        ? null
        : '${_guideProviderLabel(guide.provenance.provider)} guide'
              '${guide.author == null ? '' : ' · ${guide.author}'}';
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 24,
      runSpacing: 12,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: pscAction,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                snapshot != null
                    ? _characterSummary(snapshot.character)
                    : guideSummary ??
                          'Open a PoB2 file, paste a share code, or choose a '
                              'guide file to start.',
                style: theme.textTheme.bodyMedium?.copyWith(color: pscInk),
              ),
              if (plan != null)
                Text(
                  '${plan.scenario.enemyPreset} · Area ${plan.scenario.areaLevel}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: pscSecondary,
                  ),
                ),
            ],
          ),
        ),
        OutlinedButton.icon(
          key: const Key('open-pob2-file-button'),
          onPressed: state.isBusy
              ? null
              : () {
                  workflow.openFile();
                },
          icon: state.phase == MvpWorkflowPhase.importing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.folder_open),
          label: Text(
            state.phase == MvpWorkflowPhase.importing
                ? 'Opening...'
                : 'Open PoB2 file',
          ),
        ),
        if (onSources != null)
          OutlinedButton(
            onPressed: onSources,
            child: const Text('Change source'),
          ),
        if (onSavedPlans != null)
          OutlinedButton(
            onPressed: onSavedPlans,
            child: const Text('Saved plans'),
          ),
      ],
    );
  }
}

class _BusyBanner extends StatelessWidget {
  const _BusyBanner({required this.phase});

  final MvpWorkflowPhase phase;

  @override
  Widget build(BuildContext context) {
    final message = switch (phase) {
      MvpWorkflowPhase.importing => 'Importing source...',
      MvpWorkflowPhase.previewing => 'Calculating baseline and candidate...',
      MvpWorkflowPhase.idle => '',
    };
    return Container(
      key: const Key('busy-indicator'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: pscPanel,
        border: Border.all(color: pscMuted),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error});

  final MvpWorkflowError error;

  @override
  Widget build(BuildContext context) {
    final key = switch (error.kind) {
      MvpWorkflowErrorKind.importFailed => 'import-error',
      MvpWorkflowErrorKind.calculationFailed => 'calculation-error',
      MvpWorkflowErrorKind.saveFailed => 'save-error',
      MvpWorkflowErrorKind.loadFailed => 'load-error',
      MvpWorkflowErrorKind.editFailed => 'edit-error',
      MvpWorkflowErrorKind.sourceUnavailable => 'source-error',
    };
    return Container(
      key: Key(key),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: pscPanel,
        border: Border.all(color: pscAccent, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.error_outline, color: pscAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  error.title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: pscAccent, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(error.message),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceSwitcher extends StatelessWidget {
  const _SourceSwitcher({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final unavailable = PlannerSourceOption.values
        .where((option) => !option.isAvailable)
        .map((option) => '${option.label}: ${option.unavailableReason}')
        .join('  •  ');
    final dirtyText = state.plan == null
        ? state.guideRecommendation != null
              ? 'Guide recommendations loaded (no working plan).'
              : 'No active plan.'
        : state.hasUnsavedEdits
        ? 'Current plan has unsaved edits.'
        : 'Current plan has no unsaved edits.';
    return _Panel(
      key: const Key('source-switcher-panel'),
      title: 'Plan source',
      children: <Widget>[
        const Text(
          'Choose a source for the working plan. Only implemented import '
          'routes are enabled; switching away from unsaved edits asks for '
          'Save, Discard, or Cancel.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 460,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Choose source',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<PlannerSourceOption>(
                    key: const Key('source-selector-dropdown'),
                    value: null,
                    hint: const Text('Select a source...'),
                    isDense: true,
                    isExpanded: true,
                    items: PlannerSourceOption.values
                        .map(
                          (option) => DropdownMenuItem<PlannerSourceOption>(
                            value: option,
                            enabled: option.isAvailable,
                            child: Text(
                              option.isAvailable
                                  ? option.label
                                  : '${option.label} — unavailable',
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: state.isBusy
                        ? null
                        : (option) {
                            if (option != null) {
                              workflow.requestSourceSwitch(option);
                            }
                          },
                  ),
                ),
              ),
            ),
            Text(
              dirtyText,
              key: const Key('dirty-state'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Unavailable now: $unavailable',
          style: const TextStyle(fontSize: 12, color: pscSecondary),
        ),
      ],
    );
  }
}

class _ShareCodePanel extends StatelessWidget {
  const _ShareCodePanel({required this.workflow, required this.controller});

  final MvpWorkflow workflow;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final state = workflow.state;
    return _Panel(
      key: const Key('share-code-panel'),
      title: 'PoB2 share code',
      children: <Widget>[
        const Text(
          'Paste a PoB2 share code to import it through the same XML importer '
          'as a build file. Share links and gallery URLs are not supported.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 620,
              child: TextField(
                key: const Key('share-code-field'),
                controller: controller,
                enabled: !state.isBusy,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Share code',
                  hintText: 'Paste PoB2 share code',
                ),
              ),
            ),
            FilledButton.icon(
              key: const Key('import-share-code-button'),
              onPressed: state.isBusy
                  ? null
                  : () {
                      workflow.importShareCode(controller.text);
                    },
              icon: const Icon(Icons.content_paste_go),
              label: const Text('Import share code'),
            ),
          ],
        ),
      ],
    );
  }
}

class _PendingSwitchPrompt extends StatelessWidget {
  const _PendingSwitchPrompt({
    required this.state,
    required this.workflow,
    required this.saveNameController,
  });

  final MvpWorkflowState state;
  final MvpWorkflow workflow;
  final TextEditingController saveNameController;

  @override
  Widget build(BuildContext context) {
    final target = state.pendingSourceSwitch;
    final reopenId = state.pendingReopenSaveId;
    String targetDescription;
    if (target != null) {
      targetDescription = state.pendingShareCode != null
          ? 'Importing the PoB2 share code'
          : 'Switching source to ${target.label}';
    } else {
      final reopenName = state.savedPlans
          .where((summary) => summary.id == reopenId)
          .map((summary) => summary.name)
          .firstOrNull;
      targetDescription =
          'Reopening saved plan "${reopenName ?? reopenId?.value ?? ''}"';
    }
    return Container(
      key: const Key('pending-source-switch'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: pscPanel,
        border: Border.all(color: pscAccent, width: 2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Unsaved changes',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: pscAccent, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            '$targetDescription will replace the active plan. Choose Save, '
            'Discard, or Cancel before continuing.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 320,
                child: TextField(
                  key: const Key('switch-save-name-field'),
                  controller: saveNameController,
                  enabled: !state.isBusy,
                  decoration: const InputDecoration(
                    labelText: 'Plan name',
                    hintText: 'Name before switching',
                  ),
                ),
              ),
              FilledButton(
                key: const Key('switch-save-button'),
                onPressed: state.isBusy
                    ? null
                    : () {
                        workflow.saveAndSwitchSource(saveNameController.text);
                      },
                child: const Text('Save'),
              ),
              OutlinedButton(
                key: const Key('switch-discard-button'),
                onPressed: state.isBusy
                    ? null
                    : () {
                        workflow.discardAndSwitchSource();
                      },
                child: const Text('Discard'),
              ),
              TextButton(
                key: const Key('switch-cancel-button'),
                onPressed: state.isBusy
                    ? null
                    : () {
                        workflow.cancelPendingSourceSwitch();
                      },
                child: const Text('Cancel'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SavePanel extends StatelessWidget {
  const _SavePanel({
    required this.state,
    required this.workflow,
    required this.saveNameController,
  });

  final MvpWorkflowState state;
  final MvpWorkflow workflow;
  final TextEditingController saveNameController;

  @override
  Widget build(BuildContext context) {
    final currentSave = state.currentSave;
    return _Panel(
      key: const Key('save-panel'),
      title: 'Saved plans',
      children: <Widget>[
        const Text(
          'Save the current source, working revision, selected skill, scenario, '
          'and engine/game-data versions locally. Saving creates a new named '
          'plan; duplicate names are rejected and the last readable save is '
          'kept if a write fails.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 320,
              child: TextField(
                key: const Key('save-name-field'),
                controller: saveNameController,
                enabled: !state.isBusy,
                decoration: const InputDecoration(
                  labelText: 'Plan name',
                  hintText: 'My build',
                ),
              ),
            ),
            FilledButton.icon(
              key: const Key('save-plan-button'),
              onPressed: state.isBusy || state.plan == null
                  ? null
                  : () {
                      workflow.saveCurrentPlan(saveNameController.text);
                    },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save plan'),
            ),
          ],
        ),
        if (currentSave != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const Key('current-save'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: pscBackground.withValues(alpha: 0.55),
              border: Border.all(color: pscMuted),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Current save: ${currentSave.name} '
              '(ID ${currentSave.id.value}, saved '
              '${currentSave.savedAt.toIso8601String()})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (state.savedPlans.isEmpty)
          const Text(
            'No saved plans yet.',
            key: Key('no-saved-plans'),
            style: TextStyle(color: pscSecondary),
          )
        else
          for (final summary in state.savedPlans)
            Container(
              key: ValueKey<String>('saved-plan-${summary.id.value}'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: pscBackground.withValues(alpha: 0.4),
                border: Border.all(color: pscMuted),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          summary.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: pscCopper,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ID ${summary.id.value}  •  Saved '
                          '${summary.savedAt.toIso8601String()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: pscSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    key: ValueKey<String>('reopen-save-${summary.id.value}'),
                    onPressed: state.isBusy
                        ? null
                        : () {
                            workflow.openSavedPlan(summary.id);
                          },
                    child: const Text('Reopen'),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('empty-state'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: pscPanel,
        border: Border.all(color: pscMuted),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'No build imported yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: pscAction,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Use "Open PoB2 file", paste a PoB2 share code, or choose the '
            'guide file source. The imported source and recommendations '
            'will appear here.',
          ),
        ],
      ),
    );
  }
}

class _SourcePanel extends StatelessWidget {
  const _SourcePanel({required this.state});

  final MvpWorkflowState state;

  @override
  Widget build(BuildContext context) {
    final plan = state.plan!;
    final provenance = plan.reference.provenance;
    final selectedGroupId = plan.selectedSkillGroupId;
    final group = selectedGroupId == null
        ? null
        : plan.working.snapshot.findSkillGroup(selectedGroupId);
    final coverage = SourceSection.values
        .map(
          (section) =>
              '${_sectionLabel(section)}: '
              '${_coverageLabel(provenance.coverage.statusOf(section))}',
        )
        .join('  •  ');
    return _Panel(
      key: const Key('source-panel'),
      title: 'Imported source',
      children: <Widget>[
        _InfoRow(label: 'Source', value: provenance.sourceName),
        _InfoRow(label: 'Source type', value: 'PoB2 XML'),
        _InfoRow(label: 'Format version', value: provenance.formatVersion),
        _InfoRow(
          label: 'Import status',
          value: provenance.importStatus == SourceImportStatus.complete
              ? 'Complete'
              : 'Partial',
        ),
        _InfoRow(
          label: 'Imported (UTC)',
          value: provenance.importedAt?.toIso8601String() ?? 'Unknown',
        ),
        _InfoRow(
          label: 'Character',
          value: _characterSummary(plan.working.snapshot.character),
        ),
        _InfoRow(label: 'Section coverage', value: coverage),
        const Divider(color: pscMuted),
        _InfoRow(
          label: 'Working plan',
          value:
              'Working revision ${plan.working.id.value} '
              '(reference ${plan.reference.revision.id.value})',
        ),
        _InfoRow(
          label: 'Selected skill',
          value: group == null
              ? 'No comparison skill selected'
              : '${group.activeSkill.displayName} '
                    '(skill group ${group.index})',
        ),
        _InfoRow(
          label: 'Support gems',
          value: group == null
              ? 'Comparison unavailable'
              : group.supports.isEmpty
              ? 'No supports'
              : group.supports.map((gem) => gem.displayName).join(', '),
        ),
      ],
    );
  }
}

class _GuideSourcePanel extends StatelessWidget {
  const _GuideSourcePanel({required this.state});

  final MvpWorkflowState state;

  @override
  Widget build(BuildContext context) {
    final guide = state.guideRecommendation!;
    final provenance = guide.provenance;
    final coverage = guide.coverage;
    final coverageText = <String>[
      _guideCoverageText('Passives', coverage.passives, guide.passives.length),
      _guideCoverageText('Skills', coverage.skills, guide.skills.length),
      _guideCoverageText(
        'Inventory',
        coverage.inventorySlots,
        guide.inventorySlots.length,
      ),
    ].join('  •  ');
    return _Panel(
      key: const Key('guide-source-panel'),
      title: 'Guide source',
      children: <Widget>[
        _InfoRow(label: 'Guide', value: guide.name),
        _InfoRow(
          label: 'Provider',
          value: _guideProviderLabel(provenance.provider),
        ),
        _InfoRow(label: 'Source file', value: provenance.sourceName),
        if (state.guidePath != null)
          _InfoRow(label: 'Path', value: state.guidePath!),
        if (guide.variant != null || !_guideNameCarriesVariant(guide.name))
          _InfoRow(label: 'Variant', value: guide.variant ?? 'Not supplied'),
        _InfoRow(label: 'Author', value: guide.author ?? 'Not supplied'),
        _InfoRow(label: 'Link', value: guide.link ?? 'Not supplied'),
        _InfoRow(
          label: 'Description',
          value: guide.description == null
              ? 'Not supplied'
              : renderGuideMarkup(guide.description!),
        ),
        _InfoRow(
          label: 'Ascendancy',
          value: guide.ascendancy ?? 'Not supplied',
        ),
        _InfoRow(label: 'Level context', value: _guideLevelContext(guide)),
        _InfoRow(label: 'Section coverage', value: coverageText),
        _InfoRow(label: 'Format version', value: provenance.formatVersion),
        _InfoRow(
          label: 'Imported (UTC)',
          value: provenance.importedAt?.toIso8601String() ?? 'Unknown',
        ),
      ],
    );
  }
}

class _GuideRecommendationsPanel extends StatelessWidget {
  const _GuideRecommendationsPanel({required this.guide});

  final GuideRecommendation guide;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('guide-recommendations-panel'),
      spacing: 16,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _GuideSkillsPanel(guide: guide),
        _GuideGearPanel(guide: guide),
        _GuidePassivesPanel(guide: guide),
      ],
    );
  }
}

class _GuideSkillsPanel extends StatelessWidget {
  const _GuideSkillsPanel({required this.guide});

  final GuideRecommendation guide;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (guide.coverage.skills == GuideSectionStatus.unavailable) {
      body = const Text(
        'Skills guidance unavailable in this guide.',
        key: Key('guide-skills-unavailable'),
        style: TextStyle(color: pscSecondary),
      );
    } else if (guide.coverage.skills == GuideSectionStatus.empty) {
      body = const Text(
        'No skills guidance supplied in this guide.',
        key: Key('guide-skills-empty'),
        style: TextStyle(color: pscSecondary),
      );
    } else {
      body = Column(
        children: <Widget>[
          for (var index = 0; index < guide.skills.length; index += 1)
            _GuideSkillCard(skill: guide.skills[index], index: index),
        ],
      );
    }
    return _Panel(
      key: const Key('guide-skills-panel'),
      title: 'Recommended skills and supports',
      children: <Widget>[body],
    );
  }
}

class _GuideSkillCard extends StatelessWidget {
  const _GuideSkillCard({required this.skill, required this.index});

  final GuideSkill skill;
  final int index;

  @override
  Widget build(BuildContext context) {
    final Widget supports;
    switch (skill.supportSkillsStatus) {
      case GuideSectionStatus.unavailable:
        supports = const Text(
          'Support guidance unavailable in this guide.',
          style: TextStyle(color: pscSecondary),
        );
        break;
      case GuideSectionStatus.empty:
        supports = const Text(
          'No support gems listed (explicit empty support list).',
          style: TextStyle(color: pscSecondary),
        );
        break;
      case GuideSectionStatus.populated:
        supports = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final support in skill.supportSkills)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '• ${guideGemDisplayName(support.id)} · '
                  '${_levelRangeLabel(support.levelRange)} · '
                  'Guidance: ${_guideGuidanceText(support.additionalText)}',
                ),
              ),
          ],
        );
        break;
    }
    return Container(
      key: ValueKey<String>('guide-skill-$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: pscBackground.withValues(alpha: 0.45),
        border: Border.all(color: pscMuted),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            guideGemDisplayName(skill.id),
            style: const TextStyle(fontWeight: FontWeight.w700, color: pscInk),
          ),
          const SizedBox(height: 2),
          Text(
            '${_levelRangeLabel(skill.levelRange)} · '
            'Guidance: ${_guideGuidanceText(skill.additionalText)}',
            style: const TextStyle(fontSize: 12, color: pscSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            'Support guidance: '
            '${_guideSectionStatusLabel(skill.supportSkillsStatus)}',
            key: ValueKey<String>('guide-skill-support-status-$index'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          supports,
        ],
      ),
    );
  }
}

class _GuideGearPanel extends StatelessWidget {
  const _GuideGearPanel({required this.guide});

  final GuideRecommendation guide;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (guide.coverage.inventorySlots == GuideSectionStatus.unavailable) {
      body = const Text(
        'Inventory slot guidance unavailable in this guide.',
        key: Key('guide-gear-unavailable'),
        style: TextStyle(color: pscSecondary),
      );
    } else if (guide.coverage.inventorySlots == GuideSectionStatus.empty) {
      body = const Text(
        'No inventory slot guidance supplied in this guide.',
        key: Key('guide-gear-empty'),
        style: TextStyle(color: pscSecondary),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Advisory gear hints only; these are not concrete equipped items.',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < guide.inventorySlots.length; index += 1)
            _GuideGearHintCard(hint: guide.inventorySlots[index], index: index),
        ],
      );
    }
    return _Panel(
      key: const Key('guide-gear-panel'),
      title: 'Recommended gear hints',
      children: <Widget>[body],
    );
  }
}

class _GuideGearHintCard extends StatelessWidget {
  const _GuideGearHintCard({required this.hint, required this.index});

  final GuideGearHint hint;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey<String>('guide-gear-hint-$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: pscBackground.withValues(alpha: 0.45),
        border: Border.all(color: pscMuted),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            hint.inventoryId,
            style: const TextStyle(fontWeight: FontWeight.w700, color: pscInk),
          ),
          const SizedBox(height: 2),
          Text(
            'Suggested unique: ${hint.uniqueName ?? 'Not supplied'} · '
            '${_levelRangeLabel(hint.levelRange)} · '
            'Slot (${hint.slotX}, ${hint.slotY})',
            style: const TextStyle(fontSize: 12, color: pscSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            _guideGuidanceText(
              hint.additionalText,
              missing: 'No advisory text supplied.',
            ),
          ),
        ],
      ),
    );
  }
}

class _GuidePassivesPanel extends StatelessWidget {
  const _GuidePassivesPanel({required this.guide});

  final GuideRecommendation guide;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (guide.coverage.passives == GuideSectionStatus.unavailable) {
      body = const Text(
        'Passive guidance unavailable in this guide.',
        key: Key('guide-passives-unavailable'),
        style: TextStyle(color: pscSecondary),
      );
    } else if (guide.coverage.passives == GuideSectionStatus.empty) {
      body = const Text(
        'No passive guidance supplied in this guide.',
        key: Key('guide-passives-empty'),
        style: TextStyle(color: pscSecondary),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (var index = 0; index < guide.passives.length; index += 1)
            _GuidePassiveRow(passive: guide.passives[index], index: index),
        ],
      );
    }
    return _Panel(
      key: const Key('guide-passives-panel'),
      title: 'Passive guidance',
      children: <Widget>[body],
    );
  }
}

class _GuidePassiveRow extends StatelessWidget {
  const _GuidePassiveRow({required this.passive, required this.index});

  final GuidePassive passive;
  final int index;

  @override
  Widget build(BuildContext context) {
    final weaponSet = passive.weaponSet == null
        ? ''
        : ' · Weapon set ${passive.weaponSet}';
    return Container(
      key: ValueKey<String>('guide-passive-$index'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: pscMuted.withValues(alpha: 0.4)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(passive.id, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(
            '${_levelRangeLabel(passive.levelRange)}$weaponSet · '
            'Guidance: ${_guideGuidanceText(passive.additionalText)}',
            style: const TextStyle(fontSize: 12, color: pscSecondary),
          ),
        ],
      ),
    );
  }
}

class _CharacterInspectionPanel extends StatefulWidget {
  const _CharacterInspectionPanel({
    required this.state,
    required this.workflow,
    required this.compact,
  });

  final MvpWorkflowState state;
  final MvpWorkflow workflow;
  final bool compact;

  @override
  State<_CharacterInspectionPanel> createState() =>
      _CharacterInspectionPanelState();
}

class _CharacterInspectionPanelState extends State<_CharacterInspectionPanel> {
  bool _showWorking = true;

  @override
  Widget build(BuildContext context) {
    final plan = widget.state.plan!;
    final snapshot = _showWorking
        ? plan.working.snapshot
        : plan.reference.revision.snapshot;
    final coverage = plan.reference.sourceCoverage;
    return Column(
      key: const Key('character-inspection-panel'),
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            ChoiceChip(
              key: const Key('snapshot-view-working'),
              label: const Text('Working plan'),
              selected: _showWorking,
              onSelected: (_) {
                setState(() {
                  _showWorking = true;
                });
              },
            ),
            ChoiceChip(
              key: const Key('snapshot-view-imported'),
              label: const Text('Imported reference'),
              selected: !_showWorking,
              onSelected: (_) {
                setState(() {
                  _showWorking = false;
                });
              },
            ),
          ],
        ),
        if (!widget.compact)
          Text(
            _showWorking ? 'View: Working plan' : 'View: Imported reference',
            key: const Key('snapshot-view-label'),
            style: const TextStyle(fontWeight: FontWeight.w600, color: pscInk),
          ),
        _Panel(
          title: 'Skills',
          children: <Widget>[
            _SkillGroupInspectionSection(
              snapshot: snapshot,
              coverage: coverage.statusOf(SourceSection.skills),
              selectedGroupId: plan.selectedSkillGroupId,
              onSelectGroup: widget.workflow.selectSkillGroup,
              compact: widget.compact,
            ),
          ],
        ),
        _Panel(
          title: 'Equipped gear',
          children: <Widget>[
            _GearInspectionSection(
              snapshot: snapshot,
              coverage: coverage.statusOf(SourceSection.gear),
            ),
          ],
        ),
      ],
    );
  }
}

class _GearInspectionSection extends StatelessWidget {
  const _GearInspectionSection({
    required this.snapshot,
    required this.coverage,
  });

  final CharacterSnapshot snapshot;
  final CoverageStatus coverage;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (coverage == CoverageStatus.unavailable) {
      body = const Text(
        'Gear section unavailable in this source.',
        key: Key('gear-unavailable'),
        style: TextStyle(color: pscSecondary),
      );
    } else if (snapshot.slots.isEmpty) {
      body = const Text(
        'No equipped slots were imported.',
        key: Key('gear-empty'),
        style: TextStyle(color: pscSecondary),
      );
    } else {
      body = Column(
        children: <Widget>[
          for (final slot in snapshot.slots) _GearSlotTile(slot: slot),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Gear data: ${_coverageLabel(coverage)}',
          style: const TextStyle(fontSize: 12, color: pscSecondary),
        ),
        const SizedBox(height: 8),
        body,
      ],
    );
  }
}

class _GearSlotTile extends StatelessWidget {
  const _GearSlotTile({required this.slot});

  final EquipmentSlot slot;

  @override
  Widget build(BuildContext context) {
    final key = ValueKey<String>('gear-slot-${slot.id.value}');
    if (slot.itemUnavailable ||
        (slot.itemId != null &&
            (slot.itemName == null || slot.itemText == null))) {
      return Container(
        key: key,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Text(
                slot.displayLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                slot.itemId == null
                    ? 'Slot content unavailable (item id missing)'
                    : 'Item details unavailable (item id ${slot.itemId})',
                style: const TextStyle(color: pscSecondary),
              ),
            ),
          ],
        ),
      );
    }
    if (slot.itemId == null) {
      return Container(
        key: key,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                slot.displayLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const Text('Empty slot', style: TextStyle(color: pscSecondary)),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: pscBackground.withValues(alpha: 0.45),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: pscMuted),
        ),
        child: ExpansionTile(
          key: key,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          title: Text(
            '${slot.displayLabel}: ${slot.itemName}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            'Item ID ${slot.itemId}',
            style: const TextStyle(fontSize: 12, color: pscSecondary),
          ),
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                slot.itemText!,
                key: ValueKey<String>('gear-item-text-${slot.id.value}'),
                style: const TextStyle(height: 1.35),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkillGroupInspectionSection extends StatelessWidget {
  const _SkillGroupInspectionSection({
    required this.snapshot,
    required this.coverage,
    required this.selectedGroupId,
    required this.onSelectGroup,
    required this.compact,
  });

  final CharacterSnapshot snapshot;
  final CoverageStatus coverage;
  final SkillGroupId? selectedGroupId;
  final ValueChanged<String> onSelectGroup;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (coverage == CoverageStatus.unavailable) {
      body = const Text(
        'Skills section unavailable in this source.',
        key: Key('skills-unavailable'),
        style: TextStyle(color: pscSecondary),
      );
    } else if (snapshot.skillGroups.isEmpty) {
      body = const Text(
        'No active skill groups were imported.',
        key: Key('skills-empty'),
        style: TextStyle(color: pscSecondary),
      );
    } else {
      final selectedId = selectedGroupId;
      final activeGroup = selectedId == null
          ? null
          : snapshot.findSkillGroup(selectedId);
      body = Column(
        children: <Widget>[
          for (final group in <SkillGroupSnapshot>[
            ?activeGroup,
            ...snapshot.skillGroups.where((group) => group.id != selectedId),
          ])
            _SkillGroupCard(
              group: group,
              selected: group.id == selectedGroupId,
              compact: compact,
              onSelect: () {
                onSelectGroup(group.id.value);
              },
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Skills data: ${_coverageLabel(coverage)}',
          style: const TextStyle(fontSize: 12, color: pscSecondary),
        ),
        const SizedBox(height: 8),
        body,
      ],
    );
  }
}

class _SkillGroupCard extends StatelessWidget {
  const _SkillGroupCard({
    required this.group,
    required this.selected,
    required this.onSelect,
    required this.compact,
  });

  final SkillGroupSnapshot group;
  final bool selected;
  final VoidCallback onSelect;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final active = group.activeSkill;
    final supportNames = compact
        ? group.supports.map((gem) => gem.displayName)
        : group.supports.map(_gemSummary);
    final supports = group.supports.isEmpty
        ? 'Supports: none'
        : 'Supports: ${supportNames.join(', ')}';
    return Container(
      key: ValueKey<String>('skill-group-row-${group.index}'),
      margin: EdgeInsets.only(bottom: compact ? 6 : 8),
      padding: EdgeInsets.all(compact ? 8 : 12),
      decoration: BoxDecoration(
        color: selected ? pscPrimary : pscInset.withValues(alpha: 0.48),
        border: Border.all(
          color: selected ? pscSecondary : pscMuted,
          width: selected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: compact
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      compact
                          ? active.displayName
                          : 'Skill group ${group.index}: ${active.displayName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: pscInk,
                      ),
                    ),
                    if (!compact || !group.enabled)
                      Text(
                        compact
                            ? 'Disabled'
                            : 'Label: ${group.displayLabel}  •  ${_gemSummary(active)}'
                                  '${group.enabled ? '' : '  •  Disabled'}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: pscSecondary,
                        ),
                      ),
                    if (selected && !compact)
                      const Text(
                        'Selected for comparisons',
                        style: TextStyle(fontSize: 12, color: pscInk),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (selected)
                const Icon(
                  Icons.check,
                  size: 18,
                  color: pscInk,
                  semanticLabel: 'Selected for comparisons',
                )
              else
                IconButton(
                  key: ValueKey<String>('select-skill-group-${group.index}'),
                  tooltip: 'Use for comparisons',
                  onPressed: onSelect,
                  icon: const Icon(Icons.chevron_right),
                  visualDensity: compact
                      ? VisualDensity.compact
                      : VisualDensity.standard,
                ),
            ],
          ),
          if (!compact || selected) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              supports,
              key: ValueKey<String>('skill-group-supports-${group.index}'),
            ),
          ],
        ],
      ),
    );
  }
}

String _gemSummary(SkillGemSnapshot gem) {
  final parts = <String>[];
  if (gem.level != null) {
    parts.add('level ${gem.level}');
  }
  if (gem.quality != null) {
    parts.add('quality ${gem.quality}');
  }
  if (!gem.enabled) {
    parts.add('disabled');
  }
  return parts.isEmpty
      ? gem.displayName
      : '${gem.displayName} (${parts.join(', ')})';
}

class _EditHistoryPanel extends StatelessWidget {
  const _EditHistoryPanel({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final history = state.history;
    final nextUndo = history.nextUndo;
    return _Panel(
      key: const Key('edit-history-panel'),
      title: 'Working changes',
      children: <Widget>[
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            OutlinedButton.icon(
              key: const Key('undo-edit-button'),
              onPressed: state.isBusy || !history.canUndo
                  ? null
                  : () {
                      workflow.undoLastEdit();
                    },
              icon: const Icon(Icons.undo),
              label: Text(
                nextUndo == null ? 'Undo last edit' : 'Undo: ${nextUndo.label}',
              ),
            ),
            Text(
              history.isEmpty
                  ? 'No applied edits'
                  : '${history.length} applied '
                        '${history.length == 1 ? 'edit' : 'edits'}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        if (history.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          for (var index = 0; index < history.entries.length; index += 1)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${index + 1}. ${history.entries[index].label} '
                '(${history.entries[index].appliedRevisionId.value})',
                style: const TextStyle(fontSize: 12, color: pscSecondary),
              ),
            ),
        ],
      ],
    );
  }
}

class _GearReplacementPanel extends StatelessWidget {
  const _GearReplacementPanel({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final plan = state.plan;
    final slots = plan?.working.snapshot.slots ?? const <EquipmentSlot>[];
    final concreteCandidates = slots
        .where(
          (slot) =>
              !slot.itemUnavailable &&
              slot.itemId != null &&
              slot.itemName != null &&
              slot.itemText != null,
        )
        .toList(growable: false);
    final selectedSlotId = state.selectedGearSlotId;
    final selectedCandidateId = state.selectedGearCandidateSlotId;
    final canPreview =
        !state.isBusy &&
        selectedSlotId != null &&
        selectedCandidateId != null &&
        slots.any((slot) => slot.id.value == selectedSlotId);
    return _Panel(
      key: const Key('gear-replacement-panel'),
      title: 'Gear replacement',
      children: <Widget>[
        const Text(
          'Select a target slot and a concrete item from the imported build. '
          'Guide gear hints are not concrete items. Illegal slot assignments '
          'are rejected before calculation.',
        ),
        if (concreteCandidates.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'No concrete replacement items are available in this import.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final fieldWidth = width >= 410 ? (width - 48) / 2 : width;
            return Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: fieldWidth,
                  child: _LabeledDropdown(
                    dropdownKey: const Key('gear-slot-dropdown'),
                    label: 'Target slot',
                    value: selectedSlotId,
                    options: slots
                        .map(
                          (slot) => DropdownMenuItem<String>(
                            value: slot.id.value,
                            child: Text(
                              '${slot.displayLabel}: '
                              '${slot.itemName ?? 'Empty slot'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: state.isBusy
                        ? null
                        : (value) {
                            if (value != null) {
                              workflow.selectGearSlot(value);
                            }
                          },
                  ),
                ),
                if (width >= 410)
                  const Icon(Icons.arrow_forward, size: 16, color: pscCopper),
                SizedBox(
                  width: fieldWidth,
                  child: _LabeledDropdown(
                    dropdownKey: const Key('gear-candidate-dropdown'),
                    label: 'With concrete item',
                    value: selectedCandidateId,
                    options: concreteCandidates
                        .map(
                          (slot) => DropdownMenuItem<String>(
                            value: slot.id.value,
                            child: Text(
                              '${slot.itemName} (${slot.displayLabel})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: state.isBusy
                        ? null
                        : (value) {
                            if (value != null) {
                              workflow.selectGearCandidateSlot(value);
                            }
                          },
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('gear-preview-button'),
          onPressed: canPreview
              ? () {
                  workflow.previewSelectedGearReplacement();
                }
              : null,
          icon: state.phase == MvpWorkflowPhase.previewing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.compare_arrows),
          label: Text(
            state.phase == MvpWorkflowPhase.previewing
                ? 'Calculating gear...'
                : 'Preview gear replacement',
          ),
        ),
        if (state.gearPreview != null) ...<Widget>[
          const SizedBox(height: 16),
          _GearPreviewPanel(state: state, workflow: workflow),
        ],
      ],
    );
  }
}

class _GearPreviewPanel extends StatelessWidget {
  const _GearPreviewPanel({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final plan = state.plan!;
    final preview = state.gearPreview!;
    final slot = plan.working.snapshot.findSlot(preview.edit.slotId);
    final oldName = slot?.itemName ?? 'Empty slot';
    return Column(
      key: const Key('gear-preview-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: <Widget>[
            _ContextChip(
              label: 'Gear replacement',
              value:
                  '${slot?.displayLabel ?? preview.edit.slotId.value}: '
                  '$oldName -> ${preview.edit.replacement.displayName}',
            ),
            _ContextChip(
              label: 'Scenario',
              value:
                  '${preview.baselineReply.scenario.enemyPreset}, '
                  'area level ${preview.baselineReply.scenario.areaLevel}',
            ),
            _ContextChip(
              label: 'Revisions',
              value:
                  '${preview.targetRevisionId.value} -> '
                  '${preview.candidateRevision.id.value}',
            ),
          ],
        ),
        const SizedBox(height: 8),
        _ContextChip(
          label: 'Calculator context',
          value:
              'Engine ${preview.baselineReply.engine.version}, '
              'game data ${preview.baselineReply.gameData.version}',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: pscInset,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: pscCopper),
          ),
          child: Column(
            children: <Widget>[
              const _MetricHeaderRow(),
              for (final metric in calculatorRequiredMetrics)
                if (preview.metrics[metric] != null)
                  _MetricRow(
                    key: ValueKey<String>('gear-metric-row-${metric.wireName}'),
                    delta: preview.metrics[metric]!,
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            OutlinedButton(
              key: const Key('discard-gear-preview-button'),
              onPressed: state.isBusy ? null : workflow.discardGearPreview,
              child: const Text('Discard gear preview'),
            ),
            FilledButton.icon(
              key: const Key('apply-gear-edit-button'),
              onPressed: state.isBusy
                  ? null
                  : () {
                      workflow.applyPreviewedGearEdit();
                    },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Apply gear change'),
            ),
          ],
        ),
        if (preview.warnings.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const Key('gear-preview-warnings'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: pscPanel,
              border: Border.all(color: pscAccent),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Uncalculated values',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: pscAccent,
                  ),
                ),
                const SizedBox(height: 4),
                for (final warning in preview.warnings)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(_warningText(warning)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ReplacementPanel extends StatelessWidget {
  const _ReplacementPanel({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final target = state.selectedTarget;
    final replacement = state.selectedReplacement;
    final hasSelectedSkill = state.plan?.selectedSkillGroupId != null;
    final canPreview = !state.isBusy && target != null && replacement != null;
    return _Panel(
      key: const Key('replacement-panel'),
      title: 'Support replacement',
      children: <Widget>[
        if (!hasSelectedSkill)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'No comparison skill is selected. Select a skill group with a '
              'supported active skill to enable comparisons.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          )
        else if (state.targetChoices.isEmpty ||
            state.replacementChoices.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              state.targetChoices.isEmpty
                  ? 'No engine-identified support gems are available in the '
                        'selected skill group.'
                  : 'No other imported support gems are available as '
                        'replacements.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final fieldWidth = width >= 410 ? (width - 48) / 2 : width;
            return Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: fieldWidth,
                  child: _LabeledDropdown(
                    dropdownKey: const Key('target-support-dropdown'),
                    label: 'Replace support',
                    value: state.selectedTargetSupportId,
                    options: state.targetChoices
                        .map(
                          (choice) => DropdownMenuItem<String>(
                            value: choice.supportId.value,
                            child: Text(
                              choice.displayName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: state.isBusy
                        ? null
                        : (value) {
                            if (value != null) {
                              workflow.selectTargetSupport(value);
                            }
                          },
                  ),
                ),
                if (width >= 410)
                  const Icon(Icons.arrow_forward, size: 16, color: pscCopper),
                SizedBox(
                  width: fieldWidth,
                  child: _LabeledDropdown(
                    dropdownKey: const Key('replacement-support-dropdown'),
                    label: 'With support',
                    value: state.selectedReplacementGemId,
                    options: state.replacementChoices
                        .map(
                          (choice) => DropdownMenuItem<String>(
                            value: choice.gemId,
                            child: Text(
                              choice.displayName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: state.isBusy
                        ? null
                        : (value) {
                            if (value != null) {
                              workflow.selectReplacementSupport(value);
                            }
                          },
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('preview-replacement-button'),
          onPressed: canPreview
              ? () {
                  workflow.previewSelectedReplacement();
                }
              : null,
          icon: state.phase == MvpWorkflowPhase.previewing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.compare_arrows),
          label: Text(
            state.phase == MvpWorkflowPhase.previewing
                ? 'Calculating...'
                : 'Preview replacement',
          ),
        ),
        if (state.preview != null) ...<Widget>[
          const SizedBox(height: 16),
          _PreviewPanel(state: state, workflow: workflow),
        ],
      ],
    );
  }
}

class _LabeledDropdown extends StatelessWidget {
  const _LabeledDropdown({
    required this.dropdownKey,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final Key dropdownKey;
  final String label;
  final String? value;
  final List<DropdownMenuItem<String>> options;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: dropdownKey,
          value: value,
          isDense: true,
          isExpanded: true,
          items: options,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final plan = state.plan!;
    final preview = state.preview!;
    final group = plan.working.snapshot.findSkillGroup(
      preview.edit.skillGroupId,
    );
    final replacedName =
        _supportName(
          group?.supports ?? const <SkillGemSnapshot>[],
          preview.edit.replacedSupportId,
        ) ??
        preview.edit.replacedSupportId.value;
    final replacementName = preview.edit.replacement.displayName;
    return Column(
      key: const Key('preview-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: <Widget>[
            _ContextChip(
              label: 'Replacement',
              value: '$replacedName -> $replacementName',
            ),
            _ContextChip(
              label: 'Skill',
              value: group?.activeSkill.displayName ?? 'Unknown',
            ),
            _ContextChip(
              label: 'Scenario',
              value:
                  '${preview.baselineReply.scenario.enemyPreset}, '
                  'area level ${preview.baselineReply.scenario.areaLevel}',
            ),
            _ContextChip(
              label: 'Revisions',
              value:
                  '${preview.targetRevisionId.value} -> '
                  '${preview.candidateRevision.id.value}',
            ),
          ],
        ),
        const SizedBox(height: 8),
        _ContextChip(
          label: 'Calculator context',
          value:
              'Engine ${preview.baselineReply.engine.version}, '
              'game data ${preview.baselineReply.gameData.version}',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: pscInset,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: pscCopper),
          ),
          child: Column(
            children: <Widget>[
              const _MetricHeaderRow(),
              for (final metric in calculatorRequiredMetrics)
                if (preview.metrics[metric] != null)
                  _MetricRow(
                    key: ValueKey<String>('metric-row-${metric.wireName}'),
                    delta: preview.metrics[metric]!,
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            OutlinedButton(
              key: const Key('discard-preview-button'),
              onPressed: state.isBusy ? null : workflow.discardPreview,
              child: const Text('Discard preview'),
            ),
            FilledButton.icon(
              key: const Key('apply-edit-button'),
              onPressed: state.isBusy
                  ? null
                  : () {
                      workflow.applyPreviewedEdit();
                    },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Apply change'),
            ),
          ],
        ),
        if (preview.warnings.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const Key('preview-warnings'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: pscPanel,
              border: Border.all(color: pscAccent),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Uncalculated values',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: pscAccent,
                  ),
                ),
                const SizedBox(height: 4),
                for (final warning in preview.warnings)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(_warningText(warning)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MetricHeaderRow extends StatelessWidget {
  const _MetricHeaderRow();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontWeight: FontWeight.w700, color: pscInk);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: pscMuted)),
      ),
      child: const Row(
        children: <Widget>[
          Expanded(flex: 14, child: Text('Metric', style: style)),
          Expanded(flex: 11, child: Text('Baseline', style: style)),
          Expanded(flex: 11, child: Text('Candidate', style: style)),
          Expanded(flex: 12, child: Text('Change', style: style)),
          Expanded(flex: 8, child: Text('Unit', style: style)),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({super.key, required this.delta});

  final MetricDelta delta;

  @override
  Widget build(BuildContext context) {
    final deltaValue = delta.delta;
    final deltaText = deltaValue == null
        ? _unmeasuredStatus(delta.baseline.status, delta.candidate.status)
        : _formatSignedDelta(deltaValue);
    final deltaColor = switch (deltaValue) {
      null => pscSecondary,
      < 0 => pscAccent,
      > 0 => pscPositive,
      _ => pscInk,
    };
    const numericStyle = TextStyle(
      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: pscMuted.withValues(alpha: 0.5)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 14,
            child: Text(
              _metricLabel(delta.metric),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            flex: 11,
            child: Text(
              _formatMetricResult(delta.baseline),
              style: numericStyle,
            ),
          ),
          Expanded(
            flex: 11,
            child: Text(
              _formatMetricResult(delta.candidate),
              style: numericStyle,
            ),
          ),
          Expanded(
            flex: 12,
            child: Text(
              deltaText,
              style: numericStyle.copyWith(
                fontWeight: FontWeight.w600,
                color: deltaColor,
              ),
            ),
          ),
          Expanded(flex: 8, child: Text(_metricUnit(delta))),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PscGlassPanel(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: pscAction, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: pscSecondary,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _ContextChip extends StatelessWidget {
  const _ContextChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: pscSecondary,
            ),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(color: pscInk),
          ),
        ],
      ),
    );
  }
}

String? _supportName(List<SkillGemSnapshot> supports, GemId id) {
  for (final support in supports) {
    if (support.id == id) {
      return support.displayName;
    }
  }
  return null;
}

String _guideGuidanceText(String? raw, {String missing = 'Not supplied'}) {
  if (raw == null) {
    return missing;
  }
  final rendered = renderGuideMarkup(raw);
  return rendered.trim().isEmpty ? missing : rendered;
}

bool _guideNameCarriesVariant(String name) {
  final normalized = name.toLowerCase();
  return RegExp(r'\bvariant\s*\d+\b').hasMatch(normalized) ||
      RegExp(
        r'\b(?:act\s*\d+|basic setup|endgame setup|endgame|leveling|campaign|starter)\b',
      ).hasMatch(normalized);
}

String _guideProviderLabel(GuideProvider provider) {
  return switch (provider) {
    GuideProvider.mobalytics => 'Mobalytics',
    GuideProvider.maxroll => 'Maxroll',
    GuideProvider.unknown => 'Unidentified',
  };
}

String _guideSectionStatusLabel(GuideSectionStatus status) {
  return switch (status) {
    GuideSectionStatus.unavailable => 'Unavailable',
    GuideSectionStatus.empty => 'Explicitly empty',
    GuideSectionStatus.populated => 'Supplied',
  };
}

String _guideCoverageText(String label, GuideSectionStatus status, int count) {
  final suffix = status == GuideSectionStatus.populated ? ' ($count)' : '';
  return '$label: ${_guideSectionStatusLabel(status)}$suffix';
}

String _levelRangeLabel(GuideLevelRange? range) {
  if (range == null) {
    return 'Level not specified';
  }
  return 'Levels ${range.minLevel}-${range.maxLevel}';
}

String _guideLevelContext(GuideRecommendation guide) {
  final ranges = <GuideLevelRange>[];
  for (final passive in guide.passives) {
    if (passive.levelRange != null) {
      ranges.add(passive.levelRange!);
    }
  }
  for (final skill in guide.skills) {
    if (skill.levelRange != null) {
      ranges.add(skill.levelRange!);
    }
    for (final support in skill.supportSkills) {
      if (support.levelRange != null) {
        ranges.add(support.levelRange!);
      }
    }
  }
  for (final hint in guide.inventorySlots) {
    if (hint.levelRange != null) {
      ranges.add(hint.levelRange!);
    }
  }
  if (ranges.isEmpty) {
    return 'Levels not specified';
  }
  var minLevel = ranges.first.minLevel;
  var maxLevel = ranges.first.maxLevel;
  for (final range in ranges.skip(1)) {
    if (range.minLevel < minLevel) {
      minLevel = range.minLevel;
    }
    if (range.maxLevel > maxLevel) {
      maxLevel = range.maxLevel;
    }
  }
  return 'Levels $minLevel-$maxLevel';
}

String _characterSummary(CharacterDetails? details) {
  if (details == null) {
    return 'Unknown';
  }
  final parts = <String>[];
  if (details.level != null) {
    parts.add('Level ${details.level}');
  }
  final classes = <String>[
    if (details.className != null) details.className!,
    if (details.ascendancyName != null) details.ascendancyName!,
  ];
  if (classes.isNotEmpty) {
    parts.add(classes.join(' / '));
  }
  return parts.isEmpty ? 'Unknown' : parts.join(' ');
}

String _sectionLabel(SourceSection section) {
  return switch (section) {
    SourceSection.character => 'Character',
    SourceSection.gear => 'Gear',
    SourceSection.skills => 'Skills',
    SourceSection.passives => 'Passives',
    SourceSection.configuration => 'Configuration',
  };
}

String _coverageLabel(CoverageStatus status) {
  return switch (status) {
    CoverageStatus.available => 'Available',
    CoverageStatus.partial => 'Partial',
    CoverageStatus.unavailable => 'Unavailable',
  };
}

String _metricLabel(MetricKey metric) {
  return switch (metric) {
    MetricKey.totalDps => 'Hit DPS',
    MetricKey.manaCost => 'Mana Cost',
  };
}

String _metricUnit(MetricDelta delta) {
  final unit = delta.candidate.unit ?? delta.baseline.unit;
  if (unit != null) {
    return switch (unit) {
      MetricUnit.dps => 'DPS',
      MetricUnit.mana => 'Mana',
    };
  }
  return switch (delta.metric) {
    MetricKey.totalDps => 'DPS',
    MetricKey.manaCost => 'Mana',
  };
}

String _formatMetricResult(MetricResult result) {
  return switch (result.status) {
    MetricStatus.measured => _formatNumber(result.value!),
    MetricStatus.missingInput => 'Missing input',
    MetricStatus.unsupported => 'Unsupported',
  };
}

String _unmeasuredStatus(MetricStatus baseline, MetricStatus candidate) {
  if (baseline == MetricStatus.unsupported ||
      candidate == MetricStatus.unsupported) {
    return 'Unsupported';
  }
  if (baseline == MetricStatus.missingInput ||
      candidate == MetricStatus.missingInput) {
    return 'Missing input';
  }
  return 'Not calculated';
}

String _formatNumber(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  var text = value.toStringAsFixed(3);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

String _formatSignedDelta(double value) {
  if (value == 0) {
    return '0 (unchanged)';
  }
  final amount = _formatNumber(value.abs());
  return value > 0 ? '+$amount' : '-$amount';
}

String _warningText(PreviewWarning warning) {
  final metric = _metricLabel(warning.metric);
  return switch (warning.code) {
    PreviewWarningCode.baselineMetricMissingInput =>
      '$metric: baseline needs missing input, so no delta is shown.',
    PreviewWarningCode.candidateMetricMissingInput =>
      '$metric: candidate needs missing input, so no delta is shown.',
    PreviewWarningCode.baselineMetricUnsupported =>
      '$metric: baseline is unsupported, so no delta is shown.',
    PreviewWarningCode.candidateMetricUnsupported =>
      '$metric: candidate is unsupported, so no delta is shown.',
  };
}
