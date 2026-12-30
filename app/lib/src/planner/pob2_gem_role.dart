import 'package:xml/xml.dart';

enum Pob2GemRole { active, support, unknown }

const Set<String> _verifiedNonGemActiveSkillIds = {'EnemyExplode'};

String? pob2GemIdentity(XmlElement gemElement) {
  return _nonEmptyAttribute(gemElement, 'gemId') ??
      _nonEmptyAttribute(gemElement, 'skillId');
}

Pob2GemRole classifyPob2GemRole(XmlElement gemElement) {
  final gemId = _nonEmptyAttribute(gemElement, 'gemId');
  if (gemId != null) {
    final baseName = _baseName(gemId);
    if (baseName.startsWith('Support')) {
      return Pob2GemRole.support;
    }
    if (baseName.startsWith('SkillGem')) {
      return Pob2GemRole.active;
    }
  }
  final variantId = _nonEmptyAttribute(gemElement, 'variantId');
  if (variantId != null && RegExp(r'Support\d*$').hasMatch(variantId)) {
    return Pob2GemRole.support;
  }
  if (gemId != null) {
    return Pob2GemRole.unknown;
  }
  final skillId = _nonEmptyAttribute(gemElement, 'skillId');
  if (skillId != null && _verifiedNonGemActiveSkillIds.contains(skillId)) {
    return Pob2GemRole.active;
  }
  return Pob2GemRole.unknown;
}

String? _nonEmptyAttribute(XmlElement element, String name) {
  final value = element.getAttribute(name)?.trim();
  if (value == null || value.isEmpty || value == 'nil') {
    return null;
  }
  return value;
}

String _baseName(String path) {
  final normalized = path.replaceAll('\\', '/');
  final index = normalized.lastIndexOf('/');
  return index < 0 ? normalized : normalized.substring(index + 1);
}
