import 'package:material_ui/material_ui.dart';

import '../calculator/calculator_contract.dart';
import '../../planner.dart';
import '../../platform.dart';
import '../../save.dart';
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
  Object? _lastPlanToken;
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
    _workflow.addListener(_onWorkflowChanged);
  }

  void _onWorkflowChanged() {
    final state = _workflow.state;
    final planToken = state.plan?.instanceToken;
    if (!identical(planToken, _lastPlanToken)) {
      _lastPlanToken = planToken;
      _saveNameController.text = state.currentSave?.name ?? '';
    } else if (state.hasPendingPlanChange &&
        _saveNameController.text.trim().isEmpty &&
        state.currentSave != null) {
      _saveNameController.text = state.currentSave!.name;
    }
    if (mounted) {
      setState(() {});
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Header(state: state, workflow: _workflow),
                if (state.isBusy) ...<Widget>[
                  const SizedBox(height: 16),
                  _BusyBanner(phase: state.phase),
                ],
                if (state.error != null) ...<Widget>[
                  const SizedBox(height: 16),
                  _ErrorBanner(error: state.error!),
                ],
                if (state.hasPendingPlanChange) ...<Widget>[
                  const SizedBox(height: 16),
                  _PendingSwitchPrompt(
                    state: state,
                    workflow: _workflow,
                    saveNameController: _saveNameController,
                  ),
                ],
                const SizedBox(height: 16),
                _SourceSwitcher(state: state, workflow: _workflow),
                const SizedBox(height: 16),
                _ShareCodePanel(
                  workflow: _workflow,
                  controller: _shareCodeController,
                ),
                const SizedBox(height: 16),
                if (_workflow.supportsSaving) ...<Widget>[
                  _SavePanel(
                    state: state,
                    workflow: _workflow,
                    saveNameController: _saveNameController,
                  ),
                  const SizedBox(height: 16),
                ],
                if (state.plan == null)
                  const _EmptyState()
                else ...<Widget>[
                  _SourcePanel(state: state),
                  const SizedBox(height: 16),
                  _CharacterInspectionPanel(state: state, workflow: _workflow),
                  const SizedBox(height: 16),
                  _EditHistoryPanel(state: state, workflow: _workflow),
                  const SizedBox(height: 16),
                  _ReplacementPanel(state: state, workflow: _workflow),
                  if (state.preview != null) ...<Widget>[
                    const SizedBox(height: 16),
                    _PreviewPanel(state: state, workflow: _workflow),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                'MVP build comparison',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: pscPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Open a PoB2 XML file or paste a share code, inspect its source '
                'and selected skill, and preview one support replacement.',
                style: theme.textTheme.bodyMedium?.copyWith(color: pscInk),
              ),
            ],
          ),
        ),
        FilledButton.icon(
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
      MvpWorkflowPhase.importing => 'Importing PoB2 file...',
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
        ? 'No active plan.'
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
                            color: pscPrimary,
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
              color: pscPrimary,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Use "Open PoB2 file" or paste a PoB2 share code. The imported '
            'source, selected skill, and a verified support replacement will '
            'appear here.',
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
    final group = plan.working.snapshot.findSkillGroup(
      plan.selectedSkillGroupId,
    )!;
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
          value:
              '${group.activeSkill.displayName} '
              '(skill group ${group.index})',
        ),
        _InfoRow(
          label: 'Support gems',
          value: group.supports.isEmpty
              ? 'No supports'
              : group.supports.map((gem) => gem.displayName).join(', '),
        ),
      ],
    );
  }
}

class _CharacterInspectionPanel extends StatefulWidget {
  const _CharacterInspectionPanel({
    required this.state,
    required this.workflow,
  });

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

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
    return _Panel(
      key: const Key('character-inspection-panel'),
      title: 'Character gear and skill groups',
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
        const SizedBox(height: 8),
        Text(
          _showWorking ? 'View: Working plan' : 'View: Imported reference',
          key: const Key('snapshot-view-label'),
          style: const TextStyle(fontWeight: FontWeight.w600, color: pscInk),
        ),
        const SizedBox(height: 12),
        _GearInspectionSection(
          snapshot: snapshot,
          coverage: coverage.statusOf(SourceSection.gear),
        ),
        const Divider(color: pscMuted),
        _SkillGroupInspectionSection(
          snapshot: snapshot,
          coverage: coverage.statusOf(SourceSection.skills),
          selectedGroupId: plan.selectedSkillGroupId,
          onSelectGroup: widget.workflow.selectSkillGroup,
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
          'Equipped slots',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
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
    if (slot.itemName == null || slot.itemText == null) {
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
                'Item details unavailable (item id ${slot.itemId})',
                style: const TextStyle(color: pscSecondary),
              ),
            ),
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
  });

  final CharacterSnapshot snapshot;
  final CoverageStatus coverage;
  final SkillGroupId selectedGroupId;
  final ValueChanged<String> onSelectGroup;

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
      body = Column(
        children: <Widget>[
          for (final group in snapshot.skillGroups)
            _SkillGroupCard(
              group: group,
              selected: group.id == selectedGroupId,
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
          'Active skill groups',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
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
  });

  final SkillGroupSnapshot group;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final active = group.activeSkill;
    final supports = group.supports.isEmpty
        ? 'Supports: none'
        : 'Supports: ${group.supports.map(_gemSummary).join(', ')}';
    return Container(
      key: ValueKey<String>('skill-group-row-${group.index}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: pscBackground.withValues(alpha: selected ? 0.55 : 0.35),
        border: Border.all(
          color: selected ? pscPrimary : pscMuted,
          width: selected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Skill group ${group.index}: ${active.displayName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: pscPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Label: ${group.displayLabel}  •  ${_gemSummary(active)}'
                      '${group.enabled ? '' : '  •  Disabled'}',
                      style: const TextStyle(fontSize: 12, color: pscSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                key: ValueKey<String>('select-skill-group-${group.index}'),
                onPressed: selected ? null : onSelect,
                child: Text(
                  selected ? 'Selected for comparisons' : 'Use for comparisons',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            supports,
            key: ValueKey<String>('skill-group-supports-${group.index}'),
          ),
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
        const Text(
          'Each applied edit creates one working revision and one chronological '
          'undo step. The imported reference is preserved.',
        ),
        const SizedBox(height: 12),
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

class _ReplacementPanel extends StatelessWidget {
  const _ReplacementPanel({required this.state, required this.workflow});

  final MvpWorkflowState state;
  final MvpWorkflow workflow;

  @override
  Widget build(BuildContext context) {
    final target = state.selectedTarget;
    final replacement = state.selectedReplacement;
    final canPreview = !state.isBusy && target != null && replacement != null;
    return _Panel(
      key: const Key('replacement-panel'),
      title: 'Support replacement preview',
      children: <Widget>[
        const Text(
          'Replace one support in the selected skill group with another '
          'imported support gem, then preview baseline and candidate results.',
        ),
        if (state.targetChoices.isEmpty || state.replacementChoices.isEmpty)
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
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: <Widget>[
            SizedBox(
              width: 300,
              child: _LabeledDropdown(
                dropdownKey: const Key('target-support-dropdown'),
                label: 'Replace support',
                value: state.selectedTargetSupportId,
                options: state.targetChoices
                    .map(
                      (choice) => DropdownMenuItem<String>(
                        value: choice.supportId.value,
                        child: Text(choice.displayName),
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
            SizedBox(
              width: 300,
              child: _LabeledDropdown(
                dropdownKey: const Key('replacement-support-dropdown'),
                label: 'With support',
                value: state.selectedReplacementGemId,
                options: state.replacementChoices
                    .map(
                      (choice) => DropdownMenuItem<String>(
                        value: choice.gemId,
                        child: Text(choice.displayName),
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
            FilledButton.icon(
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
          ],
        ),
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
      plan.selectedSkillGroupId,
    )!;
    final replacedName =
        _supportName(group.supports, preview.edit.replacedSupportId) ??
        preview.edit.replacedSupportId.value;
    final replacementName = preview.edit.replacement.displayName;
    return _Panel(
      key: const Key('preview-panel'),
      title: 'Preview result',
      children: <Widget>[
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: <Widget>[
            _ContextChip(
              label: 'Replacement',
              value: '$replacedName -> $replacementName',
            ),
            _ContextChip(label: 'Skill', value: group.activeSkill.displayName),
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
        const _MetricHeaderRow(),
        for (final metric in calculatorRequiredMetrics)
          if (preview.metrics[metric] != null)
            _MetricRow(
              key: ValueKey<String>('metric-row-${metric.wireName}'),
              delta: preview.metrics[metric]!,
            ),
        const SizedBox(height: 8),
        const Text(
          'Values are shown to up to three decimal places. Hit DPS matches '
          'the PoB2 desktop damage display for this fixture.',
          style: TextStyle(fontSize: 12, color: pscSecondary),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            FilledButton.icon(
              key: const Key('apply-edit-button'),
              onPressed: state.isBusy
                  ? null
                  : () {
                      workflow.applyPreviewedEdit();
                    },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Apply replacement'),
            ),
            const Text(
              'Applying creates one working revision and one undo step.',
              style: TextStyle(fontSize: 12, color: pscSecondary),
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
    const style = TextStyle(fontWeight: FontWeight.w700, color: pscPrimary);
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
          Expanded(flex: 12, child: Text('Delta', style: style)),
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
    final deltaColor = deltaValue == null
        ? pscSecondary
        : deltaValue < 0
        ? pscAccent
        : pscPrimary;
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
          Expanded(flex: 11, child: Text(_formatMetricResult(delta.baseline))),
          Expanded(flex: 11, child: Text(_formatMetricResult(delta.candidate))),
          Expanded(
            flex: 12,
            child: Text(
              deltaText,
              style: TextStyle(fontWeight: FontWeight.w600, color: deltaColor),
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
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: pscPanel,
        border: Border.all(color: pscMuted),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: pscPrimary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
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
