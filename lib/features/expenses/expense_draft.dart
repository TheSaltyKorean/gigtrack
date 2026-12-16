import '../../core/receipt_parser.dart';

/// A scanned receipt on its way to the expense form.
class ExpenseDraft {
  const ExpenseDraft({this.imagePath, this.parsed, this.readFailed = false});

  /// The picked image, not yet copied into app storage.
  final String? imagePath;
  final ParsedReceipt? parsed;

  /// The image could not be read; the user fills the form by hand.
  final bool readFailed;
}
