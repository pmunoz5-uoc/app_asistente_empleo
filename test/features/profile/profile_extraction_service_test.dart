import 'dart:convert';

import 'package:asistente_empleo/features/profile/services/profile_extraction_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('extrae los datos de perfil mediante el endpoint del backend', () async {
    late Uri requestUri;
    late Map<String, dynamic> requestBody;
    late String authorization;
    final client = MockClient((request) async {
      requestUri = request.url;
      authorization = request.headers['authorization']!;
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'fullName': 'Ana García',
          'position': 'Desarrolladora Flutter',
          'email': 'ana@example.com',
          'phone': '+34 600 000 000',
          'cvText': 'Experiencia en Flutter.',
        }),
        200,
      );
    });
    final service = BackendProfileExtractionService(
      baseUrl: 'http://localhost:8787/',
      client: client,
    );
    service.setAccessCode('codigo-demo');

    final result = await service.extractFromText('CV enviado para analizar.');

    expect(requestUri.path, '/extract-profile');
    expect(authorization, 'Bearer codigo-demo');
    expect(requestBody['cvText'], 'CV enviado para analizar.');
    expect(result.fullName, 'Ana García');
    expect(result.position, 'Desarrolladora Flutter');
    expect(result.cvText, 'Experiencia en Flutter.');
    client.close();
  });

  test(
    'envía los datos de oferta y parsea el resultado del análisis',
    () async {
      late Uri requestUri;
      late Map<String, dynamic> requestBody;
      late String authorization;
      final client = MockClient((request) async {
        requestUri = request.url;
        authorization = request.headers['authorization']!;
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'summary': 'El perfil encaja con la oferta.',
            'coverLetter': 'Estimada empresa...',
            'adaptedCv': 'Experiencia relevante...',
          }),
          200,
        );
      });
      final service = BackendProfileExtractionService(
        baseUrl: 'http://localhost:8787',
        client: client,
      );
      service.setAccessCode('codigo-demo');

      final result = await service.analyzeOffer(
        cvText: 'CV de prueba',
        offerTitle: 'Desarrollador Flutter',
        company: 'Empresa ejemplo',
        offerDescription: 'Desarrollar una aplicación.',
      );

      expect(requestUri.path, '/analyze-offer');
      expect(authorization, 'Bearer codigo-demo');
      expect(requestBody['cvText'], 'CV de prueba');
      expect(requestBody['offerTitle'], 'Desarrollador Flutter');
      expect(requestBody['company'], 'Empresa ejemplo');
      expect(result.summary, 'El perfil encaja con la oferta.');
      expect(result.coverLetter, 'Estimada empresa...');
      expect(result.adaptedCv, 'Experiencia relevante...');
      client.close();
    },
  );

  test('borra el código de sesión si el backend responde 401', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({'error': 'Código de acceso no válido.'}),
        401,
      ),
    );
    final service = BackendProfileExtractionService(
      baseUrl: 'http://localhost:8787',
      client: client,
    )..setAccessCode('codigo-incorrecto');

    await expectLater(
      service.extractFromText('CV de prueba'),
      throwsA(
        isA<ProfileExtractionException>().having(
          (error) => error.message,
          'message',
          'El código de acceso no es válido. Introdúcelo de nuevo.',
        ),
      ),
    );
    expect(service.hasAccessCode, isFalse);
    client.close();
  });

  test('describe el backend configurado al fallar la conexión', () async {
    final client = MockClient(
      (_) async => throw http.ClientException('Failed to fetch'),
    );
    final service = BackendProfileExtractionService(
      baseUrl: 'https://api.example.com',
      client: client,
    )..setAccessCode('codigo-demo');

    await expectLater(
      service.extractFromText('CV de prueba'),
      throwsA(
        isA<ProfileExtractionException>().having(
          (error) => error.message,
          'message',
          startsWith('No se pudo conectar con el backend configurado:'),
        ),
      ),
    );
    client.close();
  });
}
