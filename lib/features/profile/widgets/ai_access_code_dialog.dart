import 'package:material_ui/material_ui.dart';

import '../services/profile_extraction_service.dart';
//Servicio para solcicitar el código de acceso para controlar el uso de los tokens.
Future<bool> ensureAiAccessCode(
  BuildContext context,
  ProfileExtractionService service,
) async {
  if (service.hasAccessCode) return true;

  final formKey = GlobalKey<FormState>();
  var code = '';

  final enteredCode = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Código de acceso a la IA'),
      content: Form(
        key: formKey,
        child: TextFormField(
          key: const ValueKey('aiAccessCodeField'),
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Código de acceso'),
          onChanged: (value) => code = value,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Introduce el código de acceso.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.of(dialogContext).pop(code.trim());
          },
          child: const Text('Continuar'),
        ),
      ],
    ),
  );

  if (enteredCode == null) return false;
  service.setAccessCode(enteredCode);
  return true;
}
