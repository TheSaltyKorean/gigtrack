import 'package:flutter_test/flutter_test.dart';
import 'package:gigtrack/core/receipt_sync.dart';

void main() {
  test('remote name uses the file name only', () {
    expect(receiptRemoteName('receipts/abc.jpg'), 'receipt-abc.jpg');
    expect(receiptRemoteName(r'receipts\abc.jpg'), 'receipt-abc.jpg');
  });

  test('uploads what only the phone has, downloads what only Drive has', () {
    final plan = planReceiptSync(
      referenced: ['receipts/a.jpg', 'receipts/b.jpg', 'receipts/c.jpg'],
      local: {'receipts/a.jpg', 'receipts/c.jpg'},
      remoteNames: {'receipt-b.jpg', 'receipt-c.jpg'},
    );
    expect(plan.upload, ['receipts/a.jpg']);
    expect(plan.download, ['receipts/b.jpg']);
  });

  test('a receipt in neither place, or listed twice, is handled', () {
    final plan = planReceiptSync(
      referenced: ['receipts/x.jpg', 'receipts/a.jpg', 'receipts/a.jpg'],
      local: {'receipts/a.jpg'},
      remoteNames: {},
    );
    expect(plan.upload, ['receipts/a.jpg']);
    expect(plan.download, isEmpty);
  });
}
