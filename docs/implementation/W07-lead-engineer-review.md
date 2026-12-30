# Lead engineer review of W05–W07

## Decision

W06 and W07 passed lead engineer review. W08 is ready for the owner's approval.

Formatting, Flutter analysis, and all 36 tests passed with real PoB2 fixtures enabled. The real Essence Drain comparison reported 56.84375 to 29.425 hit DPS and 12 to 10 mana. The repeated baseline matched and both the imported reference and working input stayed intact. The regressions below appeared in separate probes.

## W06 correction. Identify gems by role

I moved Prolonged Duration I before Essence Drain in the selected group of a copy of the pinned XML. PoB2 still reported 56.84375 DPS and 12 mana for that group. PSC imported Prolonged Duration I as the active skill, listed Essence Drain among the supports, and marked the import complete.

Identify active and support gems using verified PoB2 identities or role metadata for supported groups. Keep the original group indices for calculator requests. Report a partial result for a group whose active skill cannot be identified reliably. Source is [the skill-group mapper](../../app/lib/src/planner/pob2_xml_importer.dart).

**Verify** Reorder the support and active gem in a fixture and confirm that the imported active skill, support membership, and selected group still match PoB2. Cover an unverified role and rerun the normal and partial import checks. Complete the [Git handoff](WORKER.md#git-handoff) for the W06 correction, report the commit and verification results, then wait for the owner's approval before the W07 correction.

**Follow-up review** W06 passed. The reordered real fixture imports Essence Drain as the active skill, preserves the two supports and selected group, and reproduces 56.84375 hit DPS and 12 mana. Unverified roles report partial skill coverage. Formatting, analysis, and all 39 tests passed in the working tree with real PoB2 fixtures enabled.

## W07 correction. Bind the edit and results to the selected group

With the same real XML, a support replacement in group 3 gave a hit DPS delta of −27.41875 when group 3 was selected. With group 2 selected, the service still edited group 3 but measured group 2 and returned a zero delta. Separately, two distinct candidates from the same target revision, one with the replacement enabled and the other disabled, received the same default candidate ID even though their XML differed.

For the W07 slice, reject a replacement aimed at a different group than the selected comparison skill. Locate the support XML node using the same identity and role rules as the corrected importer. Give differing candidates distinct revision identities, including on repeated previews of one working revision. Source is [the preview service](../../app/lib/src/planner/support_replacement_preview.dart).

**Verify** Reject a cross-group edit before calling the engine. Use the reordered fixture to verify that the intended support can be replaced while the active gem and other supports stay intact. Verify distinct IDs for different candidate inputs made from the same revision. Rerun the pinned comparison, baseline isolation, warning tests, and the full suite. Record and push the correction, then alert the owner for lead engineer review before W08.

In W08, label this fixture's reported damage metric **Hit DPS**, matching the PoB2 desktop display. The test establishes parity for that metric.

## W07 follow-up review

Reviewed implementation commit `6188424` on `main`. The preview rejects cross-group edits before an engine call, finds the targeted support even when it appears before the active gem, and derives distinct default revision IDs for distinct candidate XML. For W08, use those generated IDs for successive previews.

Formatting and Flutter analysis passed. All 43 tests passed with the pinned and legacy PoB2 fixtures enabled. The real preview matched 56.84375 to 29.425 hit DPS and 12 to 10 mana on both original and reordered inputs. Repeating the baseline reproduced the original result, and both the working and imported inputs stayed intact.
