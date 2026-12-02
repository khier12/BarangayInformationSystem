import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kaconnect/data/models/models.dart';
import 'package:kaconnect/data/repositories/app_controller.dart';
import 'package:kaconnect/main.dart';
import 'package:kaconnect/ui/core/theme/app_theme.dart';
import 'package:kaconnect/ui/features/profile/views/profile_screen.dart';

class _TestProfileController extends AppController {
  _TestProfileController(this._fakeUser);

  final UserModel _fakeUser;

  @override
  UserModel? get user => _fakeUser;

  @override
  bool get isAuthenticated => true;

  @override
  bool get isVerifiedResident => true;
}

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

  testWidgets('Profile Digital Resident ID card opens QR dialog without layout errors', (tester) async {
    final controller = _TestProfileController(
      const UserModel(
        id: 1,
        name: 'Kiervin Dixon',
        email: 'kiervin@example.com',
        role: 'resident',
        residentId: 43,
        isVerifiedResident: true,
        resident: ResidentModel(
          id: 43,
          residentCode: 'KA-2026-0043',
          firstName: 'Kiervin',
          lastName: 'Dixon',
          fullName: 'Kiervin P. Dixon',
          address: 'Purok 4, Barangay Kay-Anlog, Calamba City',
          contactNumber: '09171234567',
          isVoter: true,
          household: HouseholdModel(
            id: 7,
            householdNumber: 'HH-007',
            householdHead: 'Kiervin P. Dixon',
            address: 'Purok 4, Barangay Kay-Anlog, Calamba City',
            membersCount: 4,
          ),
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: ProfileScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BARANGAY KAY-ANLOG DIGITAL ID'), findsOneWidget);
    expect(find.text('Server Connection'), findsNothing);

    await tester.tap(find.text('BARANGAY KAY-ANLOG DIGITAL ID'));
    await tester.pumpAndSettle();

    expect(find.text('DIGITAL RESIDENT ID'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text('Household HH-007')),
      findsOneWidget,
    );

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('DIGITAL RESIDENT ID'), findsNothing);
  });
}
