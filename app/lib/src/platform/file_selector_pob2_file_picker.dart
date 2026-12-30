import 'package:file_selector/file_selector.dart';

final class FileSelectorPob2FilePicker {
  const FileSelectorPob2FilePicker._();

  static Future<String?> pickPob2File() async {
    const typeGroup = XTypeGroup(
      label: 'PoB2 build XML',
      extensions: <String>['xml'],
    );
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[typeGroup],
      confirmButtonText: 'Open',
    );
    return file?.path;
  }

  static Future<String?> pickGuideFile() async {
    const typeGroup = XTypeGroup(
      label: 'Build Planner guide',
      extensions: <String>['build'],
    );
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[typeGroup],
      confirmButtonText: 'Open guide',
    );
    return file?.path;
  }
}
