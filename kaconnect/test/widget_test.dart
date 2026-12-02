import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kaconnect/data/models/models.dart';
import 'package:kaconnect/main.dart';

void main() {
  testWidgets('Kay-Anlog Connect boots to Resident Sign In screen', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const KayAnlogConnectApp());
    await tester.pumpAndSettle();

    expect(find.text('KAY-ANLOG CONNECT'), findsOneWidget);
    expect(find.text('Resident Sign In'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Sign In to Kay-Anlog Connect'), findsOneWidget);
    expect(find.text('Create Verified Resident Account'), findsOneWidget);

    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(find.text('Forgot Password'), findsOneWidget);
    expect(find.text('Send Reset Link'), findsOneWidget);
  });

  test('ServiceRequestModel parses API JSON cleanly', () {
    final model = ServiceRequestModel.fromJson({
      'id': 12,
      'reference_number': 'REQ-2026-0012',
      'type': 'certificate',
      'title': 'Barangay Clearance',
      'certificate_type': 'Barangay Clearance',
      'purpose': 'Employment',
      'fee_amount': 50.0,
      'fee_label': '₱50.00',
      'status': 'Awaiting Payment',
      'progress_step': 2,
      'qr_payload': 'KAY-ANLOG-CONNECT|REQ-2026-0012|REQ_ID:12|STATUS:Awaiting Payment',
    });

    expect(model.referenceNumber, 'REQ-2026-0012');
    expect(model.isAwaitingPayment, isTrue);
    expect(model.progressStep, 2);
  });
}
