import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kaconnect/data/models/models.dart';
import 'package:kaconnect/data/repositories/app_controller.dart';
import 'package:kaconnect/data/services/app_version.dart';
import 'package:kaconnect/data/services/in_app_updater.dart';
import 'package:kaconnect/data/services/push_notification_service.dart';
import 'package:kaconnect/main.dart';
import 'package:kaconnect/ui/core/theme/app_theme.dart';
import 'package:kaconnect/ui/core/widgets/common_widgets.dart';
import 'package:kaconnect/ui/features/auth/views/login_screen.dart';
import 'package:kaconnect/ui/features/home/views/home_screen.dart';
import 'package:kaconnect/ui/features/incidents/views/report_incident_screen.dart';
import 'package:kaconnect/ui/features/profile/views/profile_screen.dart';
import 'package:kaconnect/ui/features/requests/views/requests_screen.dart';
import 'package:kaconnect/ui/features/services/views/request_blotter_screen.dart';
import 'package:kaconnect/ui/features/services/views/request_certificate_screen.dart';
import 'package:kaconnect/ui/features/services/views/services_screen.dart';
import 'package:kaconnect/ui/features/shell/views/main_shell.dart';

class _TestProfileController extends AppController {
  _TestProfileController(
    this._fakeUser, {
    this.fakeDashboard,
    this.fakeRequests = const [],
    this.fakeIncidents = const [],
    this.fakeVersionInfo,
  });

  final UserModel _fakeUser;
  final DashboardData? fakeDashboard;
  final List<ServiceRequestModel> fakeRequests;
  final List<IncidentReportModel> fakeIncidents;
  final AppVersionInfo? fakeVersionInfo;

  @override
  UserModel? get user => _fakeUser;

  @override
  DashboardData? get dashboard => fakeDashboard;

  @override
  List<ServiceRequestModel> get requests => fakeRequests;

  @override
  List<IncidentReportModel> get incidents => fakeIncidents;

  @override
  AppVersionInfo? get latestVersionInfo => fakeVersionInfo;

  @override
  bool get isAuthenticated => true;

  @override
  bool get isVerifiedResident => true;

  int refreshCount = 0;

  @override
  Future<void> refreshAll({bool silent = false}) async {
    refreshCount += 1;
  }

  @override
  Future<AppVersionInfo> checkAppUpdate() async {
    return fakeVersionInfo ??
        const AppVersionInfo(
          latestVersion: AppVersionConfig.currentVersion,
          latestBuild: AppVersionConfig.currentBuild,
          minSupportedVersion: AppVersionConfig.currentVersion,
          downloadUrl: 'https://github.com/khier12/BarangayInformationSystem/releases/latest/download/kaconnect.apk',
          releaseNotes: 'Up to date.',
        );
  }
}

void main() {
  testWidgets('Kay-Anlog Connect shows branded splash screen then transitions to Resident Sign In', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const KayAnlogConnectApp());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Kay-Anlog Connect'), findsOneWidget);
    expect(find.text('OFFICIAL RESIDENT E-SERVICES'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1200));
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
      'certificate': {
        'id': 21,
        'control_number': 'CERT-0021',
        'is_released': true,
        'released_at': '2026-12-04T02:15:00Z',
        'claimed_by': 'Kiervin Dixon',
      },
    });

    expect(model.referenceNumber, 'REQ-2026-0012');
    expect(model.isAwaitingPayment, isTrue);
    expect(model.progressStep, 2);
    expect(model.certificateControlNumber, 'CERT-0021');
    expect(model.certificateReleased, isTrue);
    expect(model.certificateClaimedBy, 'Kiervin Dixon');

    final blotterReq = ServiceRequestModel.fromJson({
      'id': 15,
      'reference_number': 'BLT-2026-0015',
      'type': 'blotter',
      'title': 'Blotter / Mediation Request',
      'respondent': 'Juan Dela Cruz',
      'incident': 'Noise dispute near gate.',
      'fee_amount': 0.0,
      'fee_label': 'Free',
      'status': 'Completed',
      'progress_step': 2,
      'qr_payload': 'KAY-ANLOG-CONNECT|BLT-2026-0015|REQ_ID:15|STATUS:Completed',
      'blotter': {
        'id': 9,
        'status': 'Scheduled',
        'status_label': 'Scheduled',
        'hearing_at': '2026-12-05T02:00:00Z',
        'updates': [
          {
            'id': 1,
            'status': 'Accepted',
            'message': 'Logged for Lupon mediation.',
            'created_at': '2026-12-04T02:00:00Z',
          },
          {
            'id': 2,
            'status': 'Scheduled',
            'message': 'Please appear at Barangay Hall.',
            'created_at': '2026-12-04T02:30:00Z',
          },
        ],
      },
    });
    expect(blotterReq.isBlotter, isTrue);
    expect(blotterReq.hasActiveBlotter, isTrue);
    expect(blotterReq.displayStatus, 'Scheduled');
    expect(blotterReq.blotter?.updates.length, 2);

    final payment = PaymentModel.fromJson({
      'public_id': 'PAY-001',
      'provider': 'paypal',
      'amount': 50.0,
      'status': 'pending',
    });
    expect(payment.providerLabel, 'PayPal');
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

    expect(find.text('My Profile'), findsOneWidget);
    expect(find.text('Server Connection'), findsNothing);

    await tester.tap(find.byIcon(Icons.qr_code_2_rounded));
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

  testWidgets('ServicesScreen renders upgraded catalog and category filter chips on 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const user = UserModel(
      id: 1,
      name: 'Kiervin Dixon',
      email: 'kiervin@example.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
    );

    final controller = _TestProfileController(
      user,
      fakeDashboard: const DashboardData(
        user: user,
        requestCounts: {},
        incidentCounts: {},
        recentRequests: [],
        recentIncidents: [],
        services: [
          ServiceCatalogItem(
            type: 'Barangay Clearance',
            feeAmount: 50,
            feeLabel: '₱50.00',
            category: 'Clearance',
            badge: 'Most Requested',
            subtitle: 'General clearance',
            summary: 'Required for local employment, bank accounts, and ID applications.',
            turnaround: 'Same-day',
            validity: '6 Months',
            requirements: ['Valid ID'],
            steps: ['Submit', 'Claim'],
          ),
          ServiceCatalogItem(
            type: 'Certificate of Indigency',
            feeAmount: 0,
            feeLabel: 'Free',
            category: 'Indigency',
            badge: 'No Fee',
            subtitle: 'Financial assistance',
            summary: 'For medical, educational, and government social assistance.',
            turnaround: 'Same-day',
            validity: '6 Months',
            requirements: ['Valid ID'],
            steps: ['Submit', 'Claim'],
          ),
        ],
        incidentCategories: [],
        tanodName: 'Tanod Desk',
        tanodPhone: '(049) 545-8120',
        totalResidents: 1200,
        totalHouseholds: 350,
        totalCertificates: 410,
        officials: [],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: ServicesScreen(
          controller: controller,
          onBackToHome: () {},
          onGoToRequests: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Barangay Services'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Barangay Clearance'), findsOneWidget);
    expect(find.text('Certificate of Indigency'), findsOneWidget);

    await tester.ensureVisible(find.text('Indigency'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Indigency'));
    await tester.pumpAndSettle();

    expect(find.text('Certificate of Indigency'), findsOneWidget);
    expect(find.text('Barangay Clearance'), findsNothing);
  });

  testWidgets('RequestsScreen renders KPI strip, visual stepper, and detail sheet on 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const user = UserModel(
      id: 1,
      name: 'Kiervin Dixon',
      email: 'kiervin@example.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
    );

    final req1 = ServiceRequestModel.fromJson({
      'id': 10,
      'reference_number': 'REQ-2026-0419',
      'type': 'certificate',
      'title': 'Barangay Clearance',
      'certificate_type': 'Barangay Clearance',
      'purpose': 'Employment',
      'fee_amount': 50.0,
      'fee_label': '₱50.00',
      'status': 'Awaiting Payment',
      'progress_step': 2,
      'qr_payload': 'KAY-ANLOG|REQ-2026-0419',
    });

    final req2 = ServiceRequestModel.fromJson({
      'id': 11,
      'reference_number': 'REQ-2026-0381',
      'type': 'certificate',
      'title': 'Certificate of Residency',
      'certificate_type': 'Certificate of Residency',
      'purpose': 'School',
      'fee_amount': 30.0,
      'fee_label': '₱30.00',
      'status': 'Completed',
      'progress_step': 3,
      'qr_payload': 'KAY-ANLOG|REQ-2026-0381',
      'certificate': {
        'id': 31,
        'control_number': 'CERT-0031',
        'is_released': false,
      },
    });

    final req3 = ServiceRequestModel.fromJson({
      'id': 12,
      'reference_number': 'REQ-2026-0380',
      'type': 'certificate',
      'title': 'Certificate of Indigency',
      'certificate_type': 'Certificate of Indigency',
      'purpose': 'Medical',
      'fee_amount': 0.0,
      'fee_label': 'Free',
      'status': 'Completed',
      'progress_step': 3,
      'qr_payload': 'KAY-ANLOG|REQ-2026-0380',
      'certificate': {
        'id': 30,
        'control_number': 'CERT-0030',
        'is_released': true,
        'released_at': '2026-12-04T02:27:00Z',
        'claimed_by': 'Kiervin Dixon',
      },
    });

    final incident = IncidentReportModel.fromJson({
      'id': 5,
      'reference_number': 'INC-2026-0112',
      'category': 'noise_complaint',
      'category_label': 'Noise',
      'description': 'Late-night loud karaoke near Purok 4 corner.',
      'location': 'Purok 4, Kay-Anlog',
      'keep_identity_confidential': false,
      'has_evidence': false,
      'status': 'In Progress',
      'suggested_team_label': 'Barangay Tanod',
      'updates': const <dynamic>[],
    });

    final controller = _TestProfileController(
      user,
      fakeRequests: [req1, req2, req3],
      fakeIncidents: [incident],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: RequestsScreen(
          controller: controller,
          onBackToHome: () {},
          onGoToRequests: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Requests'), findsOneWidget);
    expect(find.text('Barangay Clearance'), findsOneWidget);
    expect(find.text('Certificate of Residency'), findsOneWidget);
    expect(find.text('For Pickup (1)'), findsOneWidget);
    expect(find.text('Released (1)'), findsOneWidget);
    expect(find.text('For Pickup'), findsOneWidget);
    expect(find.text('Released'), findsOneWidget);

    await tester.tap(find.text('Barangay Clearance'));
    await tester.pumpAndSettle();

    expect(find.text('DIGITAL QR PICKUP PASS'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });

  testWidgets('Home bell opens Recent Updates sheet and Profile Sign Out asks confirmation on 390x844',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const user = UserModel(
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
        address: 'Purok 4, Barangay Kay-Anlog',
        contactNumber: '09171234567',
        isVoter: true,
      ),
    );

    final req = ServiceRequestModel.fromJson({
      'id': 10,
      'reference_number': 'REQ-2026-0419',
      'type': 'certificate',
      'title': 'Barangay Clearance',
      'fee_amount': 50.0,
      'fee_label': '₱50.00',
      'status': 'Awaiting Payment',
      'progress_step': 2,
      'qr_payload': 'KAY-ANLOG|REQ-2026-0419',
    });

    final controller = _TestProfileController(
      user,
      fakeDashboard: DashboardData(
        user: user,
        requestCounts: const {'pending': 0, 'awaiting_payment': 1},
        incidentCounts: const {},
        activeRequest: req,
        recentRequests: [req],
        recentIncidents: const [],
        services: const [
          ServiceCatalogItem(
            type: 'Barangay Clearance',
            feeAmount: 50,
            feeLabel: '₱50.00',
            category: 'Clearance',
            badge: 'Most Requested',
            subtitle: 'General clearance',
            summary: 'Required for local employment and IDs.',
            turnaround: 'Same-day',
            validity: '6 Months',
            requirements: ['Valid ID'],
            steps: ['Submit', 'Claim'],
          ),
        ],
        incidentCategories: const [],
        tanodName: 'Tanod Desk',
        tanodPhone: '(049) 545-8120',
        totalResidents: 1200,
        totalHouseholds: 350,
        totalCertificates: 410,
        officials: const [],
      ),
      fakeRequests: [req],
    );

    // 1. Home bell opens Recent Updates sheet
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(
          body: HomeScreen(
            controller: controller,
            onNavigateTab: (_) {},
            onOpenRequestDetail: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Recent Updates'), findsOneWidget);

    // 2. Profile has inline alerts Switch & Sign Out confirmation dialog
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.build(),
        home: ProfileScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Switch), findsOneWidget);
    await tester.ensureVisible(find.text('Sign Out of Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Out of Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign Out of Account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // 3. Forms render cleanly at 390x844 without overflow
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.build(),
        home: RequestCertificateScreen(controller: controller, onGoToRequests: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 2 · Choose a Document'), findsOneWidget);
    expect(find.text('Select a document to request'), findsOneWidget);
    expect(find.text('Select a Document First'), findsOneWidget);
    expect(find.text('Employment'), findsOneWidget);
    expect(find.text('How Will You Claim It? *'), findsNothing);

    await tester.tap(find.text('Select a document to request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barangay Clearance'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 2 · Confirm Details'), findsOneWidget);
    expect(find.text('SELECTED DOCUMENT'), findsOneWidget);
    expect(find.text('Submit Request'), findsOneWidget);

    await tester.ensureVisible(find.text('Other'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    expect(find.text('Specify your purpose (e.g. Passport renewal)'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.build(),
        home: RequestBlotterScreen(controller: controller, onGoToRequests: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Free Filing'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.build(),
        home: ReportIncidentScreen(controller: controller, onGoToRequests: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Incident Category *'), findsNothing);
    expect(
      find.text('Category and responding team (Tanod, Maintenance, or Leadership) are assigned automatically from your report.'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Attach Photo Evidence (Optional)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Attach Photo Evidence (Optional)'));
    await tester.pumpAndSettle();
    expect(find.text('Take Photo with Camera'), findsOneWidget);
    expect(find.text('Choose from Photo Gallery'), findsOneWidget);
  });

  test('AppVersionConfig compares semantic versions and build numbers accurately', () {
    expect(AppVersionConfig.compareSemVer('1.0.1', '1.0.0'), greaterThan(0));
    expect(AppVersionConfig.compareSemVer('1.0.10', '1.0.2'), greaterThan(0));
    expect(AppVersionConfig.compareSemVer('v1.2.0', '1.1.9'), greaterThan(0));
    expect(AppVersionConfig.compareSemVer('1.0.0', '1.0.0'), 0);

    expect(
      AppVersionConfig.isUpdateAvailable(
        latestVersion: '1.0.1',
        latestBuild: 2,
        currentVersion: '1.0.0',
        currentBuild: 1,
      ),
      isTrue,
    );
    expect(
      AppVersionConfig.isUpdateAvailable(
        latestVersion: '1.0.0',
        latestBuild: 2,
        currentVersion: '1.0.0',
        currentBuild: 1,
      ),
      isTrue,
    );
    expect(
      AppVersionConfig.isUpdateAvailable(
        latestVersion: '1.0.0',
        latestBuild: 1,
        currentVersion: '1.0.0',
        currentBuild: 1,
      ),
      isFalse,
    );
    expect(
      AppVersionConfig.isUpdateRequired(
        minSupportedVersion: '1.1.0',
        currentVersion: '1.0.0',
      ),
      isTrue,
    );
    expect(
      AppVersionConfig.isUpdateRequired(
        minSupportedVersion: '1.0.0',
        currentVersion: '1.0.0',
      ),
      isFalse,
    );

    final parsed = AppVersionInfo.fromJson({
      'latest_version': '1.1.0',
      'latest_build': 3,
      'min_supported_version': '1.0.0',
      'download_url': 'https://github.com/khier12/BarangayInformationSystem/releases/latest/download/kaconnect.apk',
      'release_notes': 'Improved certificate pickup notifications.',
    });
    expect(parsed.hasUpdate, isTrue);
    expect(parsed.isRequired, isFalse);
    expect(parsed.hasDownloadUrl, isTrue);
  });

  testWidgets('ProfileScreen App Updates row opens update dialog when newer release exists', (tester) async {
    const user = UserModel(
      id: 1,
      name: 'Kiervin Dixon',
      email: 'kiervin@example.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
    );

    final controller = _TestProfileController(
      user,
      fakeVersionInfo: const AppVersionInfo(
        latestVersion: '1.1.0',
        latestBuild: 2,
        minSupportedVersion: '1.0.0',
        downloadUrl: 'https://github.com/khier12/BarangayInformationSystem/releases/latest/download/kaconnect.apk',
        releaseNotes: 'Added online updates and faster sync.',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: ProfileScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('App Updates'));
    await tester.pumpAndSettle();
    expect(find.text('App Updates'), findsOneWidget);
    expect(find.text('Update available (v1.1.0)'), findsOneWidget);

    await tester.tap(find.text('App Updates'));
    await tester.pumpAndSettle();

    expect(find.text('New Version Available'), findsOneWidget);
    expect(find.text('v1.1.0'), findsOneWidget);
    expect(find.text('Added online updates and faster sync.'), findsOneWidget);
    expect(find.text('Update Now'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
    expect(InAppUpdater.formatMegabytes(35 * 1024 * 1024), '35.0 MB');

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('New Version Available'), findsNothing);
  });

  testWidgets('LoginScreen automatically prompts for app update before login', (tester) async {
    const user = UserModel(
      id: 1,
      name: 'Guest',
      email: 'guest@example.com',
      role: 'resident',
      isVerifiedResident: false,
    );

    final controller = _TestProfileController(
      user,
      fakeVersionInfo: const AppVersionInfo(
        latestVersion: '1.2.0',
        latestBuild: 9,
        minSupportedVersion: '1.0.0',
        downloadUrl: 'https://ka-connect.onrender.com/download/android',
        releaseNotes: 'Pre-login update check test.',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: LoginScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New Version Available'), findsOneWidget);
    expect(find.text('v1.2.0'), findsOneWidget);
    expect(find.text('Update Now'), findsOneWidget);
    expect(controller.hasPromptedUpdate, isTrue);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('New Version Available'), findsNothing);
  });

  test('UserModel serializes and restores cached resident session cleanly', () {
    const original = UserModel(
      id: 3,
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
        address: 'Purok 4, Kay-Anlog',
        contactNumber: '09912197679',
        isVoter: true,
        household: HouseholdModel(
          id: 7,
          householdNumber: 'HH-007',
          householdHead: 'Kiervin P. Dixon',
          address: 'Purok 4, Kay-Anlog',
          membersCount: 4,
        ),
      ),
    );

    final restored = UserModel.fromJson(original.toJson());
    expect(restored.id, original.id);
    expect(restored.email, original.email);
    expect(restored.isVerifiedResident, isTrue);
    expect(restored.resident?.residentCode, 'KA-2026-0043');
    expect(restored.resident?.household?.householdNumber, 'HH-007');
  });

  testWidgets('OTA Update Ready dialog shows Restart Now with no Later button', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showOtaRestartDialog(ctx),
                child: const Text('Open OTA Dialog'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open OTA Dialog'));
    await tester.pumpAndSettle();

    expect(find.text('NEW UPDATE READY'), findsOneWidget);
    expect(find.text('Update Ready to Apply'), findsOneWidget);
    expect(find.text('Restart Now'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(find.text('Close'), findsNothing);
  });

  testWidgets("What's New dialog renders patch highlights and dismisses cleanly", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showWhatsNewDialog(ctx, patchNumber: 1),
                child: const Text("Open What's New"),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text("Open What's New"));
    await tester.pumpAndSettle();

    expect(find.text("WHAT'S NEW"), findsOneWidget);
    expect(find.text('Kay-Anlog Connect Updated'), findsOneWidget);
    expect(find.text('${AppVersionConfig.displayLabel} · Patch #1'), findsOneWidget);
    expect(find.text('Got It'), findsOneWidget);

    await tester.tap(find.text('Got It'));
    await tester.pumpAndSettle();
    expect(find.text("WHAT'S NEW"), findsNothing);
  });

  testWidgets('Profile Personal Details, Change Password, and Data Privacy modals render cleanly on 360x800',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const user = UserModel(
      id: 3,
      name: 'Kiervin Dixon',
      email: 'syntaxx.error404@gmail.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
      resident: ResidentModel(
        id: 43,
        residentCode: 'KA-2026-0043',
        firstName: 'Kiervin',
        lastName: 'Dixon',
        fullName: 'Kiervin P. Dixon',
        address: 'Purok 4, Barangay Kay-Anlog, Calamba City, Laguna',
        contactNumber: '09912197679',
        gender: 'Male',
        civilStatus: 'Single',
        birthdate: '1999-05-14',
        isVoter: true,
        household: HouseholdModel(
          id: 7,
          householdNumber: 'HH-007',
          householdHead: 'Kiervin P. Dixon',
          address: 'Purok 4, Barangay Kay-Anlog',
          membersCount: 4,
        ),
      ),
    );

    final controller = _TestProfileController(user);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: ProfileScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Personal Details & Contact dedicated full-screen page
    await tester.tap(find.text('Personal Details & Contact'));
    await tester.pumpAndSettle();
    expect(find.text('Personal Details'), findsOneWidget);
    expect(find.text('OFFICIAL RESIDENT PROFILE'), findsOneWidget);
    expect(find.text('Contact Information'), findsOneWidget);
    expect(find.text('Personal & Census Record'), findsOneWidget);
    expect(find.text('May 14, 1999'), findsOneWidget);
    expect(find.text('HH-007'), findsOneWidget);
    expect(find.text('Registered Voter'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    // 2. Change Account Password dedicated full-screen page + client-side validation
    await tester.tap(find.text('Change Account Password'));
    await tester.pumpAndSettle();
    expect(find.text('Change Password'), findsOneWidget);
    expect(find.text('ACCOUNT SECURITY'), findsOneWidget);
    expect(find.text('8+ characters'), findsOneWidget);
    expect(find.text('Passwords match'), findsOneWidget);
    await tester.tap(find.text('Save New Password'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your current password.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    // 3. Data Privacy (RA 10173) branded dialog
    await tester.tap(find.text('Data Privacy (RA 10173)'));
    await tester.pumpAndSettle();
    expect(find.text('REPUBLIC ACT NO. 10173'), findsOneWidget);
    expect(find.text('Data Privacy Notice'), findsOneWidget);
    expect(find.text('Official Civic Use Only'), findsOneWidget);
    expect(find.text('Protected & Confidential'), findsOneWidget);
    expect(find.text('Your Privacy Rights'), findsOneWidget);
    await tester.tap(find.text('Understood'));
    await tester.pumpAndSettle();
    expect(find.text('Data Privacy Notice'), findsNothing);
  });

  test('greetingForHour returns time-aware Filipino greetings', () {
    expect(greetingForHour(6), 'Magandang umaga,');
    expect(greetingForHour(11), 'Magandang umaga,');
    expect(greetingForHour(12), 'Magandang tanghali,');
    expect(greetingForHour(15), 'Magandang hapon,');
    expect(greetingForHour(18), 'Magandang gabi,');
    expect(greetingForHour(23), 'Magandang gabi,');
    expect(greetingForHour(2), 'Magandang gabi,');
  });

  testWidgets('Pull-to-refresh refreshes resident data and prompts when an update is available', (tester) async {
    const user = UserModel(
      id: 3,
      name: 'Kiervin Dixon',
      email: 'kiervin@example.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
    );

    final controller = _TestProfileController(
      user,
      fakeVersionInfo: const AppVersionInfo(
        latestVersion: '1.2.0',
        latestBuild: 10,
        minSupportedVersion: '1.0.0',
        downloadUrl: 'https://ka-connect.onrender.com/download/android',
        releaseNotes: 'Pull-to-refresh update check test.',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(
          body: HomeScreen(
            controller: controller,
            onNavigateTab: (_) {},
            onOpenRequestDetail: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.refreshCount, 0);
    expect(find.text('New Version Available'), findsNothing);

    await tester.fling(find.byType(ListView).first, const Offset(0, 320), 1000);
    await tester.pumpAndSettle();

    expect(controller.refreshCount, 1);
    expect(controller.hasPromptedUpdate, isTrue);
    expect(find.text('New Version Available'), findsOneWidget);
    expect(find.text('v1.2.0'), findsOneWidget);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('New Version Available'), findsNothing);
  });

  test('PaymentModel recognizes Maya / QRPh as an online payment provider', () {
    final maya = PaymentModel.fromJson({
      'public_id': 'pay-maya-1',
      'provider': 'maya',
      'amount': 50,
      'status': 'pending',
      'checkout_url': 'https://payments-web-sandbox.maya.ph/v2/checkout?id=test-1',
    });

    expect(maya.isOnline, isTrue);
    expect(maya.providerLabel, 'Maya / QRPh');

    final cash = PaymentModel.fromJson({
      'public_id': 'pay-cash-1',
      'provider': 'cash',
      'amount': 50,
      'status': 'pending',
    });

    expect(cash.isOnline, isFalse);
    expect(cash.providerLabel, 'Cash at Barangay Hall');
  });

  test('CivicSafetyModel and BarangayAdvisoryModel parse live safety API payloads', () {
    final safety = CivicSafetyModel.fromJson({
      'live': true,
      'location': 'Barangay Kay-Anlog, Calamba City',
      'overall_level': 'danger',
      'overall_label': 'High Alert — Action Recommended',
      'weather': {
        'available': true,
        'level': 'danger',
        'temperature_c': 36.2,
        'heat_index_c': 43.1,
        'peak_heat_index_c': 44.2,
        'heat_category': 'Danger',
        'condition_label': 'Partly Cloudy',
        'rain_probability_pct': 15,
      },
      'air_quality': {
        'available': true,
        'level': 'warning',
        'us_aqi': 120,
        'pm2_5': 42.0,
        'pm10': 64.0,
        'so2': 180.0,
        'category': 'Sensitive Groups',
      },
      'earthquakes': {
        'available': true,
        'level': 'ok',
        'items': [
          {
            'magnitude': 4.2,
            'place': '2 km W of Wawa, Philippines',
            'distance_km': 32,
            'occurred_human': '2 hours ago',
          },
        ],
      },
      'suspension_news': {
        'detected': true,
        'items': [
          {
            'title': 'WALANG PASOK: Calamba shifts to modular due to heat',
            'source': 'GMA News',
            'published_human': '1 hour ago',
          },
        ],
      },
    });

    final advisory = BarangayAdvisoryModel.fromJson({
      'id': 1,
      'title': 'WALANG PASOK: Extreme Heat Index',
      'category': 'class_suspension',
      'category_label': 'Walang Pasok / Class Suspension',
      'severity': 'danger',
      'severity_label': 'Urgent Alert',
      'message': 'Shift to modular learning across all levels.',
      'affected_scope': 'All Levels · Brgy. Kay-Anlog',
      'is_auto_suggested': true,
    });

    final staffAdvisory = BarangayAdvisoryModel.fromJson({
      'id': 2,
      'title': 'Water Interruption Notice',
      'category': 'general',
      'category_label': 'Barangay Announcement',
      'severity': 'info',
      'severity_label': 'Information',
      'message': 'Scheduled maintenance.',
    });

    expect(safety.live, isTrue);
    expect(safety.heatCategory, 'Danger');
    expect(safety.usAqi, 120);
    expect(safety.latestQuake?.magnitude, 4.2);
    expect(safety.suspensionDetected, isTrue);
    expect(advisory.isUrgent, isTrue);
    expect(advisory.isAutoSuggested, isTrue);
    expect(advisory.title, contains('WALANG PASOK'));
    expect(staffAdvisory.isAutoSuggested, isFalse);
  });

  testWidgets('Tapping a #WalangPasok push notification opens the Civic Safety & Advisories sheet',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(PushNotificationService.instance.clearPendingTapForTest);

    const user = UserModel(
      id: 3,
      name: 'Kiervin Dixon',
      email: 'syntaxx.error404@gmail.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
      resident: ResidentModel(
        id: 43,
        residentCode: 'KA-2026-0043',
        firstName: 'Kiervin',
        lastName: 'Dixon',
        fullName: 'Kiervin P. Dixon',
        address: 'Purok 4, Barangay Kay-Anlog',
        contactNumber: '09912197679',
        isVoter: true,
      ),
    );

    final controller = _TestProfileController(
      user,
      fakeDashboard: DashboardData(
        user: user,
        totalResidents: 1200,
        totalHouseholds: 350,
        totalCertificates: 45,
        requestCounts: const {'total': 0, 'pending': 0, 'awaiting_payment': 0, 'completed': 0, 'declined': 0},
        incidentCounts: const {'total': 0, 'open': 0},
        services: const [],
        incidentCategories: const [],
        recentRequests: const [],
        recentIncidents: const [],
        officials: const [],
        tanodName: 'Barangay Tanod Outpost',
        tanodPhone: '(049) 545-8120',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: MainShell(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    PushNotificationService.instance.emitTapEventForTest(
      const PushTapEvent(
        type: 'civic_advisory',
        title: 'URGENT: #WalangPasok Alert — Brgy. Kay-Anlog',
        body: 'Classes suspended across all levels in Calamba City due to inclement weather.',
        urgent: true,
        category: 'class_suspension',
        severity: 'danger',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Civic Safety & Advisories'), findsOneWidget);
    expect(find.text('URGENT: #WalangPasok Alert — Brgy. Kay-Anlog'), findsOneWidget);
    expect(
      find.text('Classes suspended across all levels in Calamba City due to inclement weather.'),
      findsOneWidget,
    );
    expect(find.text('Call 24/7 Barangay Tanod ((049) 545-8120)'), findsOneWidget);
  });

  testWidgets('Redesigned Civic Safety & Advisories Home cards and full sheet render cleanly on 360x800',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const user = UserModel(
      id: 3,
      name: 'Kiervin Dixon',
      email: 'syntaxx.error404@gmail.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
      resident: ResidentModel(
        id: 43,
        residentCode: 'KA-2026-0043',
        firstName: 'Kiervin',
        lastName: 'Dixon',
        fullName: 'Kiervin P. Dixon',
        address: 'Purok 4, Barangay Kay-Anlog',
        contactNumber: '09912197679',
        isVoter: true,
      ),
    );

    final safety = CivicSafetyModel.fromJson({
      'live': true,
      'location': 'Barangay Kay-Anlog, Calamba City',
      'overall_level': 'danger',
      'overall_label': 'High Alert — Action Recommended',
      'weather': {
        'available': true,
        'level': 'danger',
        'temperature_c': 36.2,
        'heat_index_c': 43.1,
        'peak_heat_index_c': 44.2,
        'heat_category': 'Danger',
        'heat_guidance': 'Avoid prolonged outdoor exposure between 11 AM and 3 PM.',
        'condition_label': 'Partly Cloudy',
        'rain_probability_pct': 20,
        'rain_mm': 0.4,
        'wind_gusts_kmh': 18.5,
      },
      'air_quality': {
        'available': true,
        'level': 'warning',
        'us_aqi': 120,
        'pm2_5': 42.0,
        'pm10': 64.0,
        'so2': 180.0,
        'category': 'Sensitive Groups',
        'guidance': 'Wear a well-fitting mask outdoors if volcanic haze is visible.',
      },
      'earthquakes': {
        'available': true,
        'level': 'ok',
        'items': [
          {
            'magnitude': 4.2,
            'place': '2 km W of Wawa, Philippines',
            'distance_km': 32,
            'occurred_human': '2 hours ago',
            'url': 'https://earthquake.usgs.gov/earthquakes/eventpage/sample',
          },
        ],
      },
      'suspension_news': {
        'detected': true,
        'items': [
          {
            'title': 'WALANG PASOK: Calamba shifts to modular due to extreme heat',
            'source': 'GMA News',
            'published_human': '1 hour ago',
            'url': 'https://www.gmanetwork.com/news/sample',
          },
        ],
      },
    });

    final advisory = BarangayAdvisoryModel.fromJson({
      'id': 9,
      'title': 'WALANG PASOK: Extreme Heat Index in Calamba',
      'category': 'class_suspension',
      'category_label': 'Walang Pasok / Class Suspension',
      'severity': 'danger',
      'severity_label': 'Urgent Alert',
      'message': 'All public and private schools in Calamba City shift to modular learning.',
      'affected_scope': 'All Levels · Brgy. Kay-Anlog',
      'source_label': 'Calamba City DRRMO',
      'source_url': 'https://www.calambacity.gov.ph',
      'is_auto_suggested': true,
    });

    final controller = _TestProfileController(
      user,
      fakeDashboard: DashboardData(
        user: user,
        totalResidents: 1200,
        totalHouseholds: 350,
        totalCertificates: 45,
        requestCounts: const {'total': 0, 'pending': 0, 'awaiting_payment': 0, 'completed': 0, 'declined': 0},
        incidentCounts: const {'total': 0, 'open': 0},
        services: const [],
        incidentCategories: const [],
        recentRequests: const [],
        recentIncidents: const [],
        officials: const [],
        tanodName: 'Barangay Tanod Outpost',
        tanodPhone: '(049) 545-8120',
        civicSafety: safety,
        advisories: [advisory],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(
          body: HomeScreen(
            controller: controller,
            onNavigateTab: (_) {},
            onOpenRequestDetail: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('WALANG PASOK: Extreme Heat Index in Calamba'), findsOneWidget);
    expect(find.text('Inspect full advisory & live safety monitor'), findsOneWidget);

    await tester.tap(find.text('Inspect full advisory & live safety monitor'));
    await tester.pumpAndSettle();

    expect(find.text('Civic Safety & Advisories'), findsOneWidget);
    expect(find.text('Barangay Kay-Anlog, Calamba City'), findsOneWidget);
    expect(find.text('Official Advisories'), findsOneWidget);
    expect(find.text('Open official source'), findsOneWidget);
    expect(find.text('Call 24/7 Barangay Tanod ((049) 545-8120)'), findsOneWidget);

    // Scroll smoothly through the entire sheet to verify every sensor card renders cleanly without overflow.
    final sheetScrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Weather & PAGASA Heat Index'),
      180,
      scrollable: sheetScrollable,
    );
    expect(find.text('Weather & PAGASA Heat Index'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Taal Vog & Air Quality'),
      180,
      scrollable: sheetScrollable,
    );
    expect(find.text('Taal Vog & Air Quality'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Nearby Seismic Monitor (USGS)'),
      180,
      scrollable: sheetScrollable,
    );
    expect(find.text('Nearby Seismic Monitor (USGS)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Detected Walang Pasok News'),
      180,
      scrollable: sheetScrollable,
    );
    expect(find.text('Detected Walang Pasok News'), findsOneWidget);
  });

  testWidgets('Upgraded Home screen hero QR button, 3-step Active Request, and bell incident deep-link work on 360x800',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const user = UserModel(
      id: 3,
      name: 'Kiervin Dixon',
      email: 'syntaxx.error404@gmail.com',
      role: 'resident',
      residentId: 43,
      isVerifiedResident: true,
      resident: ResidentModel(
        id: 43,
        residentCode: 'KA-2026-0043',
        firstName: 'Kiervin',
        lastName: 'Dixon',
        fullName: 'Kiervin P. Dixon',
        address: 'Purok 4, Barangay Kay-Anlog',
        contactNumber: '09912197679',
        isVoter: true,
      ),
    );

    final activeRequest = ServiceRequestModel.fromJson({
      'id': 42,
      'type': 'certificate',
      'certificate_type': 'Barangay Clearance',
      'status': 'Awaiting Payment',
      'fee_amount': 50.0,
      'fee_label': '₱50.00',
      'reference_number': 'REQ-000042',
      'progress_step': 2,
      'display_status': 'Awaiting Payment',
    });

    final incident = IncidentReportModel.fromJson({
      'id': 11,
      'category': 'Streetlight Outage',
      'category_label': 'Streetlight Outage',
      'location': 'Purok 4 Main Road',
      'description': 'Busted lamp post near corner store.',
      'status': 'Investigating',
      'reference_number': 'INC-000011',
      'keep_identity_confidential': false,
      'updates': [
        {
          'id': 1,
          'status': 'Investigating',
          'message': 'Barangay Tanod team dispatched for inspection.',
          'author': 'Desk Officer',
          'created_at': '2026-12-08T10:00:00+08:00',
        },
      ],
    });

    final controller = _TestProfileController(
      user,
      fakeRequests: [activeRequest],
      fakeIncidents: [incident],
      fakeDashboard: DashboardData(
        user: user,
        totalResidents: 1200,
        totalHouseholds: 350,
        totalCertificates: 45,
        requestCounts: const {'total': 1, 'pending': 0, 'awaiting_payment': 1, 'completed': 0, 'declined': 0},
        incidentCounts: const {'total': 1, 'open': 1},
        services: const [],
        incidentCategories: const [],
        recentRequests: [activeRequest],
        recentIncidents: [incident],
        officials: const [],
        tanodName: 'Barangay Tanod Outpost',
        tanodPhone: '(049) 545-8120',
        activeRequest: activeRequest,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(
          body: HomeScreen(
            controller: controller,
            onNavigateTab: (_) {},
            onOpenRequestDetail: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 3-step labeled Active Request stepper renders cleanly
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Payment'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);

    // 2. 1-tap Digital ID QR button opens QR dialog
    await tester.tap(find.byIcon(Icons.qr_code_2_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // 3. Bell sheet opens Online Sumbong timeline directly when tapping an incident
    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Recent Updates'), findsOneWidget);
    await tester.tap(find.text('Online Sumbong (Streetlight Outage)'));
    await tester.pumpAndSettle();
    expect(find.text('Response Timeline'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Barangay Tanod team dispatched for inspection.'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Barangay Tanod team dispatched for inspection.'), findsOneWidget);
  });
}
