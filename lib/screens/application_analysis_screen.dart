import 'package:material_ui/material_ui.dart';

import '../features/applications/application_repository.dart';
import '../features/applications/application_status.dart';
import '../features/applications/job_application.dart';
import '../features/profile/profile_repository.dart';
import '../features/profile/user_profile.dart';
import '../features/profile/services/cv_import_service.dart';
import '../features/profile/services/profile_extraction_service.dart';
import '../features/profile/widgets/ai_access_code_dialog.dart';
import 'profile_screen.dart';

//Pantalla para registrar ofertas,analizarlas con IA y guardarlas como candidaturas.
class ApplicationAnalysisScreen extends StatefulWidget {
  const ApplicationAnalysisScreen({
    required this.repository,
    required this.profileRepository,
    required this.cvImportService,
    required this.profileExtractionService,
    super.key,
  });

  final ApplicationRepository repository;
  final ProfileRepository profileRepository;
  final CvImportService cvImportService;
  final ProfileExtractionService profileExtractionService;

  @override
  State<ApplicationAnalysisScreen> createState() =>
      _ApplicationAnalysisScreenState();
}
//Estados y cambios.
class _ApplicationAnalysisScreenState extends State<ApplicationAnalysisScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _companyController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _urlController = TextEditingController();
  final _contactController = TextEditingController();
  final _notesController = TextEditingController();
  UserProfile? _profile;
  OfferAnalysis? _analysis;
  bool _isLoadingProfile = true;
  bool _isAnalyzing = false;
  bool _isSaving = false;
  String? _profileLoadError;
//Intento de carga del perfil al inciar la pantalla.
  @override
  void initState() {
    super.initState();
    _loadProfile();
  }
//liberar recursos.
  @override
  void dispose() {
    _titleController.dispose();
    _companyController.dispose();
    _descriptionController.dispose();
    _urlController.dispose();
    _contactController.dispose();
    _notesController.dispose();
    super.dispose();
  }
//cargar perfil.
  Future<void> _loadProfile() async {
    try {
      final profile = await widget.profileRepository.load();
      if (mounted) {
        setState(() {
          _profile = profile;
          _isLoadingProfile = false;
          _profileLoadError = null;
        });
      }
    } on ProfileStorageException catch (error) {
      if (!mounted) return;
      setState(() {
        _profileLoadError = error.message;
        _isLoadingProfile = false;
      });
    }
  }
//abrir pantalla del perfil para cargar el Cv.
  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileScreen(
          repository: widget.profileRepository,
          cvImportService: widget.cvImportService,
          profileExtractionService: widget.profileExtractionService,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _isLoadingProfile = true);
    await _loadProfile();
  }
//validar formulario y si OK, enviar datos a analizar.
  Future<void> _analyzeOffer() async {
    if (!_formKey.currentState!.validate()) return;
    final profile = _profile;
    if (profile == null || profile.cvText.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Primero carga y extrae tu CV.')),
      );
      return;
    }

    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permitir análisis con IA'),
        content: const Text(
          'El texto de tu CV y los datos de esta oferta se enviarán al '
          'backend de la aplicación para analizarlos con Azure OpenAI.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enviar para analizar'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    final hasAccessCode = await ensureAiAccessCode(
      context,
      widget.profileExtractionService,
    );
    if (!hasAccessCode || !mounted) return;

    setState(() {
      _isAnalyzing = true;
      _analysis = null;
    });
    try {
      final analysis = await widget.profileExtractionService.analyzeOffer(
        cvText: profile.cvText,
        offerTitle: _titleController.text.trim(),
        company: _companyController.text.trim(),
        offerDescription: _descriptionController.text.trim(),
      );
      if (mounted) setState(() => _analysis = analysis);
    } on ProfileExtractionException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }
//guardar candidatura.
  Future<void> _saveApplication() async {
    final analysis = _analysis;
    if (analysis == null) return;
    setState(() => _isSaving = true);
    final now = DateTime.now();
    try {
      await widget.repository.save(
        JobApplication(
          id: 0,
          title: _titleController.text.trim(),
          company: _companyController.text.trim(),
          offerDescription: _descriptionController.text.trim(),
          offerUrl: _urlController.text.trim(),
          contact: _contactController.text.trim(),
          notes: _notesController.text.trim(),
          status: ApplicationStatus.saved,
          createdAt: now,
          updatedAt: now,
          cvAdapted: analysis.adaptedCv,
          coverLetter: analysis.coverLetter,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Candidatura guardada.')));
      setState(() => _analysis = null);
    } on ApplicationStorageException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String? _requiredValue(String? value, String label) {
    if (value == null || value.trim().isEmpty) return 'Introduce $label.';
    return null;
  }
//construir la pantalla.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva oferta')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Datos de la oferta',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                const Text('Introduce la información de la oferta de empleo.'),
                const SizedBox(height: 16),
                if (_isLoadingProfile)
                  const LinearProgressIndicator()
                else if (_profileLoadError != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.error_outline),
                      title: Text(_profileLoadError!),
                      trailing: TextButton(
                        onPressed: () {
                          setState(() => _isLoadingProfile = true);
                          _loadProfile();
                        },
                        child: const Text('Reintentar'),
                      ),
                    ),
                  )
                else if (_profile == null || _profile!.cvText.trim().isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Aún no has cargado tu CV',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Carga tu currículum para poder preparar el '
                            'análisis de esta oferta.',
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _openProfile,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('Cargar CV'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  const Card(
                    child: ListTile(
                      leading: Icon(Icons.check_circle_outline),
                      title: Text('CV listo para el análisis'),
                    ),
                  ),
                const SizedBox(height: 8),
                const SizedBox(height: 24),
                TextFormField(
                  key: const ValueKey('offerTitleField'),
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Puesto',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _requiredValue(value, 'el puesto'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('offerCompanyField'),
                  controller: _companyController,
                  decoration: const InputDecoration(
                    labelText: 'Empresa',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _requiredValue(value, 'la empresa'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('offerDescriptionField'),
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Descripción de la oferta',
                    hintText: 'Pega aquí el texto de la oferta.',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                  minLines: 8,
                  maxLines: 12,
                  validator: (value) =>
                      _requiredValue(value, 'la descripción de la oferta'),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _urlController,
                  decoration: const InputDecoration(
                    labelText: 'Enlace de la oferta (opcional)',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _contactController,
                  decoration: const InputDecoration(
                    labelText: 'Contacto o reclutador (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notas personales',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isAnalyzing ? null : _analyzeOffer,
                  icon: _isAnalyzing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_outlined),
                  label: Text(
                    _isAnalyzing ? 'Analizando…' : 'Analizar oferta con IA',
                  ),
                ),
                if (_analysis != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Resultado del análisis',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_analysis!.summary),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Carta de presentación',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(_analysis!.coverLetter),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'CV adaptado',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(_analysis!.adaptedCv),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _saveApplication,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _isSaving ? 'Guardando…' : 'Guardar candidatura',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
