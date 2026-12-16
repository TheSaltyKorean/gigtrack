/// Name of a receipt image in Drive. Receipt files already have unique
/// (UUID) names, so the file name is enough to avoid duplicates.
String receiptRemoteName(String receiptPath) =>
    'receipt-${receiptPath.split(RegExp(r'[\\/]')).last}';

class ReceiptPlan {
  const ReceiptPlan({required this.upload, required this.download});

  /// Receipt paths that exist on this phone but not in Drive yet.
  final List<String> upload;

  /// Receipt paths that expenses refer to, in Drive but missing on this phone.
  final List<String> download;
}

/// Works out which receipt images to upload and download. [referenced] are
/// the receipt paths of live expenses, [local] those present on disk, and
/// [remoteNames] the file names already in Drive.
ReceiptPlan planReceiptSync({
  required Iterable<String> referenced,
  required Set<String> local,
  required Set<String> remoteNames,
}) {
  final upload = <String>[], download = <String>[];
  for (final path in referenced.toSet()) {
    final inDrive = remoteNames.contains(receiptRemoteName(path));
    final onPhone = local.contains(path);
    if (onPhone && !inDrive) upload.add(path);
    if (!onPhone && inDrive) download.add(path);
  }
  return ReceiptPlan(upload: upload, download: download);
}
