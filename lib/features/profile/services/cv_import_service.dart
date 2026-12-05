import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
//servicio para importar el CV.
class ImportedCv {
  const ImportedCv({required this.fileName, required this.bytes});

  final String fileName;
  final Uint8List bytes;
}

abstract interface class CvImportService {
  Future<ImportedCv?> pickPdf();
}

class LocalCvImportService implements CvImportService {
  static const maxFileSizeBytes = 10 * 1024 * 1024;

  @override
  Future<ImportedCv?> pickPdf() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (files.isEmpty) return null;

      final file = files.single;
      if (file.extension?.toLowerCase() != 'pdf') {
        throw const CvImportException('Selecciona un archivo PDF.');
      }

      final bytes = await file.readAsBytes();
      if (bytes.length > maxFileSizeBytes) {
        throw const CvImportException(
          'El PDF supera el tamaño máximo de 10 MB.',
        );
      }
      if (bytes.isEmpty) {
        throw const CvImportException('El archivo PDF está vacío.');
      }

      return ImportedCv(fileName: file.name, bytes: bytes);
    } on CvImportException {
      rethrow;
    } on PlatformException {
      throw const CvImportException(
        'No se pudo abrir el selector de archivos. Inténtalo de nuevo.',
      );
    } on FormatException {
      throw const CvImportException(
        'El archivo seleccionado no contiene un PDF válido.',
      );
    }
  }
}

class CvImportException implements Exception {
  const CvImportException(this.message);

  final String message;

  @override
  String toString() => message;
}
