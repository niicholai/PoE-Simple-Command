import 'package:flutter_test/flutter_test.dart';
import 'package:psc/guide.dart';

void main() {
  group('Guide presentation helpers', () {
    test('resolves verified gem names and retains unknown IDs', () {
      expect(
        guideGemDisplayName('Metadata/Items/Gem/SkillGemPlayerDefault1HSword'),
        'Sword Slash',
      );
      expect(
        guideGemDisplayName('Metadata/Items/Gem/SupportGemInhibitor'),
        'Charge Inhibitor',
      );
      expect(guideGemDisplayName('Metadata/Items/Gems/SkillGemSpark'), 'Spark');
      expect(
        guideGemDisplayName('Metadata/Items/Gems/SkillGemTest'),
        'Metadata/Items/Gems/SkillGemTest',
      );
    });

    test('renders nested Build Planner markup as plain readable text', () {
      expect(
        renderGuideMarkup(
          '<b>{<m>{Allocation Step #1}}\r\n'
          '<s>{- }<i>{<s>{Next node: Armour and Evasion}}',
        ),
        'Allocation Step #1\n- Next node: Armour and Evasion',
      );
      expect(
        renderGuideMarkup(
          'Flask upgrade lvl <red>{10}, <red>{16}, '
          '<rgb(255, 255, 255)>{ready}',
        ),
        'Flask upgrade lvl 10, 16, ready',
      );
      expect(
        renderGuideMarkup('Keep life < 50% before <red>{using a flask}.'),
        'Keep life < 50% before using a flask.',
      );
      expect(
        renderGuideMarkup(
          'Compare <known> and <180> stays before <blue>{highlight}.',
        ),
        'Compare <known> and <180> stays before highlight.',
      );
      expect(
        renderGuideMarkup(
          'Keep life < 50% and prefer <unique>{Kalandra\'s Touch}.',
        ),
        'Keep life < 50% and prefer Kalandra\'s Touch.',
      );
    });
  });
}
