import 'package:asistente_empleo/features/applications/application_repository.dart';
import 'package:asistente_empleo/features/applications/job_application.dart';
import 'package:asistente_empleo/features/profile/profile_repository.dart';
import 'package:asistente_empleo/features/profile/services/cv_import_service.dart';
import 'package:asistente_empleo/features/profile/services/profile_extraction_service.dart';
import 'package:asistente_empleo/features/profile/user_profile.dart';
import 'package:asistente_empleo/screens/application_analysis_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
//Comprobación del consentimiento del envio de datos a la IA
void main() {
  testWidgets('analiza una oferta con consentimiento y guarda los resultados', (
    tester,
  ) async {
    final applications = _MemoryApplicationRepository();
    final extractionService = _FakeProfileExtractionService();
    await tester.pumpWidget(
      MaterialApp(
        home: ApplicationAnalysisScreen(
          repository: applications,
          profileRepository: _MemoryProfileRepository(),
          cvImportService: _FakeCvImportService(),
          profileExtractionService: extractionService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('offerTitleField')),
      'Desarrollador Flutter',
    );
    await tester.enterText(
      find.byKey(const ValueKey('offerCompanyField')),
      'Empresa ejemplo',
    );
    await tester.enterText(
      find.byKey(const ValueKey('offerDescriptionField')),
      'Desarrollar aplicaciones móviles.',
    );
    await tester.ensureVisible(find.text('Analizar oferta con IA'));
    await tester.tap(find.text('Analizar oferta con IA'));
    await tester.pumpAndSettle();

    expect(find.text('Permitir análisis con IA'), findsOneWidget);
    await tester.tap(find.text('Enviar para analizar'));
    await tester.pumpAndSettle();

    expect(find.text('Código de acceso a la IA'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('aiAccessCodeField')),
      'codigo-demo',
    );
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(find.text('Resumen del análisis.'), findsOneWidget);
    expect(extractionService.receivedCv, 'CV de prueba');
    expect(extractionService.accessCode, 'codigo-demo');

    await tester.ensureVisible(find.text('Guardar candidatura'));
    await tester.tap(find.text('Guardar candidatura'));
    await tester.pumpAndSettle();

    expect(applications.savedApplication, isNotNull);
    expect(applications.savedApplication!.coverLetter, 'Carta generada.');
    expect(applications.savedApplication!.cvAdapted, 'CV adaptado.');
  });
}

class _MemoryProfileRepository implements ProfileRepository {
  @override
  Future<UserProfile?> load() async => UserProfile(
    fullName: 'Ana García',
    email: 'ana@example.com',
    phone: '',
    cvText: 'CV de prueba',
    updatedAt: DateTime.utc(2026, 12, 1),
  );

  @override
  Future<void> save(UserProfile profile) async {}
}

class _MemoryApplicationRepository implements ApplicationRepository {
  JobApplication? savedApplication;

  @override
  Future<List<JobApplication>> loadAll() async => [];

  @override
  Future<JobApplication> save(JobApplication application) async {
    savedApplication = application;
    return application;
  }
}

class _FakeCvImportService implements CvImportService {
  @override
  Future<ImportedCv?> pickPdf() async => null;
}

class _FakeProfileExtractionService implements ProfileExtractionService {
  String? receivedCv;
  String? accessCode;

  @override
  bool get hasAccessCode => accessCode != null;

  @override
  void setAccessCode(String code) {
    accessCode = code;
  }

  @override
  void clearAccessCode() {
    accessCode = null;
  }

  @override
  Future<ExtractedProfile> extractFromPdf({
    required String fileName,
    required List<int> pdfBytes,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<ExtractedProfile> extractFromText(String cvText) {
    throw UnimplementedError();
  }

  @override
  Future<OfferAnalysis> analyzeOffer({
    required String cvText,
    required String offerTitle,
    required String company,
    required String offerDescription,
  }) async {
    receivedCv = cvText;
    return const OfferAnalysis(
      summary: 'Resumen del análisis.',
      coverLetter: 'Carta generada.',
      adaptedCv: 'CV adaptado.',
    );
  }
}
