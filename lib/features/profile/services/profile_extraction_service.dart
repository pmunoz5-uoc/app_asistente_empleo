import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
//servicio de cominicación de la app con el backend.
class ExtractedProfile {
  const ExtractedProfile({
    required this.fullName,
    required this.position,
    required this.email,
    required this.phone,
    required this.cvText,
  });

  final String fullName;
  final String position;
  final String email;
  final String phone;
  final String cvText;

  factory ExtractedProfile.fromJson(Map<String, dynamic> json) {
    String readString(String key) {
      final value = json[key];
      if (value is! String) {
        throw const FormatException('Respuesta de extracción no válida.');
      }
      return value.trim();
    }

    return ExtractedProfile(
      fullName: readString('fullName'),
      position: readString('position'),
      email: readString('email'),
      phone: readString('phone'),
      cvText: readString('cvText'),
    );
  }
}

class OfferAnalysis {
  const OfferAnalysis({
    required this.summary,
    required this.coverLetter,
    required this.adaptedCv,
  });

  final String summary;
  final String coverLetter;
  final String adaptedCv;

  factory OfferAnalysis.fromJson(Map<String, dynamic> json) {
    String readString(String key) {
      final value = json[key];
      if (value is! String) {
        throw const FormatException('Respuesta del análisis no válida.');
      }
      return value.trim();
    }

    return OfferAnalysis(
      summary: readString('summary'),
      coverLetter: readString('coverLetter'),
      adaptedCv: readString('adaptedCv'),
    );
  }
}

abstract interface class ProfileExtractionService {
  bool get hasAccessCode;

  void setAccessCode(String code);

  void clearAccessCode();

  Future<ExtractedProfile> extractFromText(String cvText);

  Future<ExtractedProfile> extractFromPdf({
    required String fileName,
    required List<int> pdfBytes,
  });

  Future<OfferAnalysis> analyzeOffer({
    required String cvText,
    required String offerTitle,
    required String company,
    required String offerDescription,
  });
}

class BackendProfileExtractionService implements ProfileExtractionService {
  BackendProfileExtractionService({
    required String baseUrl,
    http.Client? client,
  }) : _endpoint = Uri.parse(
         '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/extract-profile',
       ),
       _client = client ?? http.Client();

  final Uri _endpoint;
  final http.Client _client;
  String? _accessCode;

  Uri get _baseUrl =>
      Uri.parse(_endpoint.toString().replaceFirst('/extract-profile', ''));

  @override
  bool get hasAccessCode => _accessCode != null;

  @override
  void setAccessCode(String code) {
    _accessCode = code.trim();
  }

  @override
  void clearAccessCode() {
    _accessCode = null;
  }

  Map<String, String> get _headers => {
    'content-type': 'application/json',
    if (_accessCode != null) 'authorization': 'Bearer $_accessCode',
  };

  @override
  Future<ExtractedProfile> extractFromText(String cvText) async {
    return _send({'cvText': cvText});
  }

  @override
  Future<ExtractedProfile> extractFromPdf({
    required String fileName,
    required List<int> pdfBytes,
  }) async {
    return _send({
      'cvPdfName': fileName,
      'cvPdfBase64': base64Encode(pdfBytes),
    });
  }

  Future<ExtractedProfile> _send(Map<String, dynamic> body) async {
    try {
      final response = await _client
          .post(_endpoint, headers: _headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 90));

      final responseJson = jsonDecode(response.body);
      if (response.statusCode == 401) {
        clearAccessCode();
        throw const ProfileExtractionException(
          'El código de acceso no es válido. Introdúcelo de nuevo.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = responseJson is Map<String, dynamic>
            ? responseJson['error']
            : null;
        throw ProfileExtractionException(
          message is String ? message : 'No se pudieron extraer los datos.',
        );
      }
      if (responseJson is! Map<String, dynamic>) {
        throw const ProfileExtractionException(
          'El servidor devolvió una respuesta no válida.',
        );
      }
      return ExtractedProfile.fromJson(responseJson);
    } on ProfileExtractionException {
      rethrow;
    } on http.ClientException catch (error) {
      throw ProfileExtractionException(
        'No se pudo conectar con el backend configurado: $error',
      );
    } on TimeoutException {
      throw const ProfileExtractionException(
        'La extracción tardó demasiado. Inténtalo de nuevo.',
      );
    } on FormatException {
      throw const ProfileExtractionException(
        'El servidor devolvió una respuesta no válida.',
      );
    }
  }

  @override
  Future<OfferAnalysis> analyzeOffer({
    required String cvText,
    required String offerTitle,
    required String company,
    required String offerDescription,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('${_baseUrl.toString()}/analyze-offer'),
            headers: _headers,
            body: jsonEncode({
              'cvText': cvText,
              'offerTitle': offerTitle,
              'company': company,
              'offerDescription': offerDescription,
            }),
          )
          .timeout(const Duration(seconds: 90));

      final responseJson = jsonDecode(response.body);
      if (response.statusCode == 401) {
        clearAccessCode();
        throw const ProfileExtractionException(
          'El código de acceso no es válido. Introdúcelo de nuevo.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = responseJson is Map<String, dynamic>
            ? responseJson['error']
            : null;
        throw ProfileExtractionException(
          message is String ? message : 'No se pudo analizar la oferta.',
        );
      }
      if (responseJson is! Map<String, dynamic>) {
        throw const ProfileExtractionException(
          'El servidor devolvió una respuesta no válida.',
        );
      }
      return OfferAnalysis.fromJson(responseJson);
    } on ProfileExtractionException {
      rethrow;
    } on http.ClientException catch (error) {
      throw ProfileExtractionException(
        'No se pudo conectar con el backend configurado: $error',
      );
    } on TimeoutException {
      throw const ProfileExtractionException(
        'El análisis tardó demasiado. Inténtalo de nuevo.',
      );
    } on FormatException {
      throw const ProfileExtractionException(
        'El servidor devolvió una respuesta no válida.',
      );
    }
  }
}

class ProfileExtractionException implements Exception {
  const ProfileExtractionException(this.message);

  final String message;

  @override
  String toString() => message;
}
