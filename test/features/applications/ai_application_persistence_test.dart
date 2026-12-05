import 'package:asistente_empleo/features/applications/application_status.dart';
import 'package:asistente_empleo/features/applications/job_application.dart';
import 'package:asistente_empleo/features/applications/sqlite_application_repository.dart';
import 'package:asistente_empleo/features/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
//comprobación de la persistencia de la carta y el CV.
void main() {
  test('Persiste la carta de presentación y el CV.', () async {
    sqfliteFfiInit();
    final repository = SqliteApplicationRepository(
      database: AppDatabase(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      ),
    );
    final now = DateTime.utc(2026, 12, 1);
    final application = JobApplication(
      id: 0,
      title: 'Desarrolladora Flutter',
      company: 'Empresa ejemplo',
      offerDescription: 'Desarrollar aplicaciones.',
      status: ApplicationStatus.saved,
      createdAt: now,
      updatedAt: now,
      coverLetter: 'Carta generada.',
      cvAdapted: 'CV adaptado.',
    );

    await repository.save(application);
    final loaded = await repository.loadAll();

    expect(loaded.single.coverLetter, 'Carta generada.');
    expect(loaded.single.cvAdapted, 'CV adaptado.');
  });
}
