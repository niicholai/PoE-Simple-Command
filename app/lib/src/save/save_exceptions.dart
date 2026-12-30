import 'save_models.dart';

class SaveException implements Exception {
  const SaveException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

final class SaveValidationException extends SaveException {
  const SaveValidationException(super.message, {super.cause});
}

final class SaveFormatException extends SaveException {
  const SaveFormatException(super.message, {super.cause});
}

final class SaveNotFoundException extends SaveException {
  const SaveNotFoundException(super.message, {super.cause});
}

final class SaveReadException extends SaveException {
  const SaveReadException(super.message, {super.cause});
}

final class SaveNameConflictException extends SaveException {
  SaveNameConflictException(
    super.message, {
    required this.existingId,
    required this.existingName,
  });

  final SaveId existingId;
  final String existingName;
}

final class SaveWriteException extends SaveException {
  const SaveWriteException(super.message, {super.cause});
}
