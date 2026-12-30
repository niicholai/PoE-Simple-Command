import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/guide.dart';

const String _fixtureDir = 'test/fixtures/guides';
final DateTime _importedAt = DateTime.utc(2026, 12, 30, 12);

void main() {
  const parser = GuideBuildParser();

  group('Guide build parser provider artifacts', () {
    test('parses the Mobalytics Basic Setup variant artifact', () {
      final guide = parser.importFile(
        '$_fixtureDir/mobalytics_basic_setup.build',
        importedAt: _importedAt,
      );

      expect(guide.provenance.provider, GuideProvider.mobalytics);
      expect(
        guide.provenance.sourceIdentifier,
        'https://mobalytics.gg/poe-2/builds/animeprincess-coc-comet-stormweaver',
      );
      expect(guide.provenance.sourceName, 'mobalytics_basic_setup.build');
      expect(guide.provenance.formatVersion, '1');
      expect(guide.provenance.importedAt, _importedAt);
      expect(guide.name, 'Basic Setup - [0.5] COC COMET - Stormwea');
      expect(guide.author, 'animeprincess');
      expect(guide.ascendancy, 'Sorceress1');
      expect(guide.variant, isNull);
      expect(guide.coverage.passives, GuideSectionStatus.populated);
      expect(guide.coverage.skills, GuideSectionStatus.populated);
      expect(guide.coverage.inventorySlots, GuideSectionStatus.populated);

      expect(guide.passives, hasLength(182));
      expect(guide.passives.first.id, 'energy_shield15');
      expect(guide.passives.first.levelRange, isNull);
      expect(
        guide.passives.where((passive) => passive.weaponSet != null),
        hasLength(53),
      );

      expect(guide.skills, hasLength(10));
      final spark = guide.skills.first;
      expect(spark.id, 'Metadata/Items/Gems/SkillGemSpark');
      expect(spark.levelRange, GuideLevelRange(minLevel: 1, maxLevel: 100));
      expect(spark.supportSkills, hasLength(5));
      expect(
        spark.supportSkills.first.id,
        'Metadata/Items/Gem/SupportGemConsideredCasting',
      );
      expect(
        spark.supportSkills.first.levelRange,
        GuideLevelRange(minLevel: 1, maxLevel: 100),
      );
      expect(
        guide.skills.fold<int>(
          0,
          (total, skill) => total + skill.supportSkills.length,
        ),
        33,
      );

      expect(guide.inventorySlots, hasLength(15));
      final weapon = guide.inventorySlots.first;
      expect(weapon.inventoryId, 'Weapon1');
      expect(weapon.slotX, 0);
      expect(weapon.slotY, 0);
      expect(weapon.levelRange, GuideLevelRange(minLevel: 2, maxLevel: 100));
      expect(weapon.uniqueName, isNull);
      expect(weapon.additionalText, contains('Voltaic Staff'));
      expect(
        guide.inventorySlots.where((hint) => hint.uniqueName != null),
        hasLength(2),
      );
    });

    test('parses the Mobalytics campaign league-starter artifact', () {
      final guide = parser.importFile('$_fixtureDir/mobalytics_campaign.build');

      expect(guide.provenance.provider, GuideProvider.mobalytics);
      expect(
        guide.provenance.sourceIdentifier,
        'https://mobalytics.gg/poe-2/builds/animeprincess-stormweaver-sorc-league-starter',
      );
      expect(guide.name, startsWith('Act 1 - [1.0] SPARK COMET Stormweaver'));
      expect(guide.ascendancy, 'Sorceress1');
      expect(guide.coverage.passives, GuideSectionStatus.populated);
      expect(guide.coverage.skills, GuideSectionStatus.populated);
      expect(guide.coverage.inventorySlots, GuideSectionStatus.populated);

      expect(guide.passives, hasLength(30));
      expect(
        guide.passives.where((passive) => passive.weaponSet != null),
        hasLength(10),
      );
      expect(
        guide.passives.every((passive) => passive.levelRange == null),
        isTrue,
      );
      expect(guide.skills, hasLength(9));
      expect(
        guide.skills
            .where(
              (skill) =>
                  skill.supportSkillsStatus == GuideSectionStatus.unavailable,
            )
            .length,
        2,
      );
      expect(
        guide.skills
            .where(
              (skill) =>
                  skill.supportSkillsStatus == GuideSectionStatus.populated,
            )
            .length,
        7,
      );
      expect(
        guide.skills.fold<int>(
          0,
          (total, skill) => total + skill.supportSkills.length,
        ),
        13,
      );
      expect(
        guide.skills.where((skill) => skill.levelRange != null),
        hasLength(3),
      );
      expect(guide.inventorySlots, hasLength(13));
      expect(
        guide.inventorySlots.where((hint) => hint.levelRange != null),
        hasLength(10),
      );
      expect(
        guide.inventorySlots.where((hint) => hint.additionalText != null),
        hasLength(10),
      );
      expect(
        guide.inventorySlots.where((hint) => hint.uniqueName != null),
        hasLength(3),
      );
    });

    test('parses the Mobalytics endgame artifact', () {
      final guide = parser.importFile('$_fixtureDir/mobalytics_endgame.build');

      expect(guide.provenance.provider, GuideProvider.mobalytics);
      expect(guide.name, 'Endgame Setup - [0.5] COC COMET - Stormw');
      expect(guide.passives, hasLength(189));
      expect(guide.skills, hasLength(10));
      expect(guide.skills.first.id, 'Metadata/Items/Gems/SkillGemSigilOfPower');
      expect(
        guide.skills.fold<int>(
          0,
          (total, skill) => total + skill.supportSkills.length,
        ),
        35,
      );
      expect(guide.inventorySlots, hasLength(13));
      expect(
        guide.inventorySlots.first.levelRange,
        GuideLevelRange(minLevel: 16, maxLevel: 100),
      );
      expect(
        guide.inventorySlots.where((hint) => hint.uniqueName != null),
        hasLength(5),
      );
    });

    test('parses the Maxroll leveling artifact with missing gear section', () {
      final guide = parser.importFile('$_fixtureDir/maxroll_leveling.build');

      expect(guide.provenance.provider, GuideProvider.maxroll);
      expect(
        guide.provenance.sourceIdentifier,
        'https://maxroll.gg/poe2/planner/fjeurk08',
      );
      expect(guide.name, 'Zizaran Sword Knight Start plan (Cyclone - Act 2');
      expect(guide.author, 'Zizaran');
      expect(guide.ascendancy, 'Duelist2');
      expect(guide.passives, hasLength(82));
      expect(
        guide.passives.every(
          (passive) =>
              passive.levelRange == GuideLevelRange(minLevel: 0, maxLevel: 100),
        ),
        isTrue,
      );
      expect(
        guide.passives.first.additionalText,
        contains('Allocation Step #1'),
      );
      expect(guide.skills, hasLength(10));
      expect(
        guide.skills.first.id,
        'Metadata/Items/Gems/SkillGemBloodiedBlade',
      );
      expect(
        guide.skills
            .where(
              (skill) =>
                  skill.supportSkillsStatus == GuideSectionStatus.unavailable,
            )
            .length,
        5,
      );
      expect(
        guide.skills
            .where(
              (skill) =>
                  skill.supportSkillsStatus == GuideSectionStatus.populated,
            )
            .length,
        5,
      );
      expect(
        guide.skills.fold<int>(
          0,
          (total, skill) => total + skill.supportSkills.length,
        ),
        12,
      );
      expect(guide.coverage.inventorySlots, GuideSectionStatus.unavailable);
      expect(guide.inventorySlots, isEmpty);
    });

    test('parses the Maxroll endgame artifact with slot coordinates', () {
      final guide = parser.importFile('$_fixtureDir/maxroll_endgame.build');

      expect(guide.provenance.provider, GuideProvider.maxroll);
      expect(guide.name, "Zizaran's Luminary (Char snapshot) - Variant 1");
      expect(guide.passives, hasLength(124));
      expect(guide.skills, hasLength(13));
      expect(
        guide.skills.fold<int>(
          0,
          (total, skill) => total + skill.supportSkills.length,
        ),
        34,
      );
      expect(guide.inventorySlots, hasLength(15));
      final charm = guide.inventorySlots.first;
      expect(charm.inventoryId, 'Trinket1');
      expect(charm.slotX, 3);
      expect(charm.slotY, 0);
      expect(charm.additionalText, contains('Stat Priority'));
      expect(
        guide.inventorySlots.where((hint) => hint.uniqueName != null),
        hasLength(3),
      );
    });

    test('parses the official GGG sample with string entries', () {
      final guide = parser.importFile('$_fixtureDir/ggg_official_titan.build');

      expect(guide.provenance.provider, GuideProvider.unknown);
      expect(guide.name, 'Titan Warrior');
      expect(guide.author, 'Grinding Gear Games');
      expect(guide.passives, hasLength(34));
      expect(
        guide.passives.where((passive) => passive.additionalText != null),
        hasLength(9),
      );
      expect(guide.skills, hasLength(4));
      expect(
        guide.skills.fold<int>(
          0,
          (total, skill) => total + skill.supportSkills.length,
        ),
        8,
      );
      expect(guide.inventorySlots, hasLength(9));
      expect(guide.inventorySlots.first.levelRange, isNull);
      expect(
        guide.inventorySlots.first.additionalText,
        contains('Any Two Handed Mace'),
      );
    });
  });

  group('Guide build parser fields and failures', () {
    test(
      'normalizes scalar intervals, explicit text, variant, and provider',
      () {
        final guide = parser.parseJsonString(
          jsonEncode(<String, Object?>{
            'name': 'Scalar Build',
            'author': 'Author',
            'link': 'https://mobalytics.gg/poe-2/builds/scalar',
            'description': 'Leveling and endgame',
            'ascendancy': 'Ranger1',
            'variant': 'Endgame',
            'passives': <Object?>[
              <String, Object?>{'id': 'p1', 'level_interval': 12},
            ],
            'skills': <Object?>[
              <String, Object?>{
                'id': 'Metadata/Items/Gems/SkillGemTest',
                'level_interval': 23,
                'additional_text': '<green>{Main skill}',
                'support_skills': <Object?>[
                  <String, Object?>{
                    'id': 'Metadata/Items/Gems/SupportGemTest',
                    'level_interval': 10,
                    'additional_text': 'Use later',
                  },
                ],
              },
            ],
            'inventory_slots': <Object?>[
              <String, Object?>{
                'inventory_id': 'Weapon1',
                'level_interval': 5,
                'unique_name': 'Test Unique',
              },
            ],
          }),
          sourceName: 'scalar.build',
        );

        expect(guide.provenance.provider, GuideProvider.mobalytics);
        expect(guide.variant, 'Endgame');
        expect(guide.description, 'Leveling and endgame');
        expect(
          guide.passives.single.levelRange,
          GuideLevelRange(minLevel: 12, maxLevel: 100),
        );
        expect(
          guide.skills.single.levelRange,
          GuideLevelRange(minLevel: 23, maxLevel: 100),
        );
        expect(guide.skills.single.additionalText, '<green>{Main skill}');
        expect(
          guide.skills.single.supportSkills.single.levelRange,
          GuideLevelRange(minLevel: 10, maxLevel: 100),
        );
        expect(
          guide.inventorySlots.single.levelRange,
          GuideLevelRange(minLevel: 5, maxLevel: 100),
        );
        expect(guide.inventorySlots.single.uniqueName, 'Test Unique');
        expect(guide.inventorySlots.single.additionalText, isNull);
      },
    );

    test('preserves omitted, empty, and populated support guidance', () {
      final guide = parser.parseJsonString(
        jsonEncode(<String, Object?>{
          'name': 'Support States',
          'skills': <Object?>[
            <String, Object?>{'id': 'Skill Missing'},
            <String, Object?>{
              'id': 'Skill Empty',
              'support_skills': <Object?>[],
            },
            <String, Object?>{
              'id': 'Skill With Supports',
              'support_skills': <Object?>['Metadata/Items/Gems/SupportGemTest'],
            },
          ],
        }),
        sourceName: 'supports.build',
      );

      expect(guide.skills, hasLength(3));
      expect(
        guide.skills[0].supportSkillsStatus,
        GuideSectionStatus.unavailable,
      );
      expect(guide.skills[0].supportSkills, isEmpty);
      expect(guide.skills[1].supportSkillsStatus, GuideSectionStatus.empty);
      expect(guide.skills[1].supportSkills, isEmpty);
      expect(guide.skills[2].supportSkillsStatus, GuideSectionStatus.populated);
      expect(guide.skills[2].supportSkills, hasLength(1));
    });

    test('matches provider domains exactly or by subdomain', () {
      GuideProvider providerFor(String link) {
        return parser
            .parseJsonString(
              jsonEncode(<String, Object?>{'name': 'Domain', 'link': link}),
              sourceName: 'domain.build',
            )
            .provenance
            .provider;
      }

      expect(
        providerFor('https://mobalytics.gg/poe-2/builds/example'),
        GuideProvider.mobalytics,
      );
      expect(
        providerFor('https://www.mobalytics.gg/poe-2/builds/example'),
        GuideProvider.mobalytics,
      );
      expect(
        providerFor('https://maxroll.gg/poe2/planner/example'),
        GuideProvider.maxroll,
      );
      expect(
        providerFor('https://planner.maxroll.gg/poe2/planner/example'),
        GuideProvider.maxroll,
      );
      expect(
        providerFor('https://notmobalytics.gg/guide'),
        GuideProvider.unknown,
      );
      expect(
        providerFor('https://mobalytics.gg.example.org/guide'),
        GuideProvider.unknown,
      );
      expect(
        providerFor('https://maxroll.gg.example.org/guide'),
        GuideProvider.unknown,
      );
      expect(
        providerFor('https://evilmaxroll.gg/guide'),
        GuideProvider.unknown,
      );
    });

    test('keeps missing sections distinct from explicit empty sections', () {
      final partial = parser.parseJsonString(
        jsonEncode(<String, Object?>{
          'name': 'Partial Guide',
          'skills': <Object?>[
            <String, Object?>{'id': 'Metadata/Items/Gems/SkillGemOnly'},
          ],
        }),
        sourceName: 'partial.build',
      );

      expect(partial.author, isNull);
      expect(partial.link, isNull);
      expect(partial.description, isNull);
      expect(partial.ascendancy, isNull);
      expect(partial.variant, isNull);
      expect(partial.coverage.passives, GuideSectionStatus.unavailable);
      expect(partial.coverage.skills, GuideSectionStatus.populated);
      expect(partial.coverage.inventorySlots, GuideSectionStatus.unavailable);
      expect(partial.passives, isEmpty);
      expect(partial.skills.single.supportSkills, isEmpty);
      expect(partial.inventorySlots, isEmpty);

      final empty = parser.parseJsonString(
        jsonEncode(<String, Object?>{
          'name': 'Empty Guide',
          'passives': <Object?>[],
          'skills': <Object?>[],
          'inventory_slots': <Object?>[],
        }),
        sourceName: 'empty.build',
      );
      expect(empty.coverage.passives, GuideSectionStatus.empty);
      expect(empty.coverage.skills, GuideSectionStatus.empty);
      expect(empty.coverage.inventorySlots, GuideSectionStatus.empty);
    });

    test('rejects malformed documents and invalid field types', () {
      for (final invalid in <String>[
        '',
        '{',
        '[]',
        jsonEncode(<String, Object?>{'passives': <Object?>[]}),
        jsonEncode(<String, Object?>{'name': ''}),
        jsonEncode(<String, Object?>{'name': 5}),
        jsonEncode(<String, Object?>{'name': 'Bad', 'passives': 'nope'}),
        jsonEncode(<String, Object?>{
          'name': 'Bad',
          'passives': <Object?>[
            <String, Object?>{
              'id': 'node',
              'level_interval': <Object?>[5],
            },
          ],
        }),
        jsonEncode(<String, Object?>{
          'name': 'Bad',
          'passives': <Object?>[
            <String, Object?>{
              'id': 'node',
              'level_interval': <Object?>[5, 2],
            },
          ],
        }),
        jsonEncode(<String, Object?>{
          'name': 'Bad',
          'passives': <Object?>[
            <String, Object?>{'id': 'node', 'weapon_set': 3},
          ],
        }),
        jsonEncode(<String, Object?>{
          'name': 'Bad',
          'skills': <Object?>[
            <String, Object?>{
              'id': 'skill',
              'support_skills': <Object?>[5],
            },
          ],
        }),
        jsonEncode(<String, Object?>{
          'name': 'Bad',
          'inventory_slots': <Object?>['Weapon1'],
        }),
      ]) {
        expect(
          () => parser.parseJsonString(invalid, sourceName: 'bad.build'),
          throwsA(isA<GuideFormatException>()),
        );
      }
    });

    test('rejects unsupported versions and accepts explicit version 1', () {
      for (final version in <Object>[2, '2']) {
        expect(
          () => parser.parseJsonString(
            jsonEncode(<String, Object?>{'name': 'Future', 'version': version}),
            sourceName: 'future.build',
          ),
          throwsA(isA<GuideUnsupportedVersionException>()),
        );
      }
      for (final version in <Object>[1, '1']) {
        final guide = parser.parseJsonString(
          jsonEncode(<String, Object?>{'name': 'Current', 'version': version}),
          sourceName: 'current.build',
        );
        expect(guide.provenance.formatVersion, '1');
      }
    });

    test('reports unreadable, non-UTF-8, and oversized files', () {
      final tempDir = Directory.systemTemp.createTempSync('psc_guide_parser');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      expect(
        () => parser.importFile('${tempDir.path}/missing.build'),
        throwsA(isA<GuideReadException>()),
      );
      final invalidUtf8 = File('${tempDir.path}/invalid.build')
        ..writeAsBytesSync(<int>[0xff, 0xfe, 0xfd]);
      expect(
        () => parser.importFile(invalidUtf8.path),
        throwsA(isA<GuideFormatException>()),
      );
      final oversized = File('${tempDir.path}/large.build')
        ..writeAsStringSync('{"name":"Large"}');
      expect(
        () =>
            const GuideBuildParser(maxFileBytes: 4).importFile(oversized.path),
        throwsA(isA<GuideFormatException>()),
      );
    });
  });
}
