import 'dart:convert';
import 'dart:io';

/// Cliente REST leve para o Cloud Firestore usado em plataformas Desktop
/// (Linux/Windows) onde o SDK nativo `cloud_firestore` não é suportado.
class FirestoreRestClient {
  final String projectId;
  final String apiKey;
  final HttpClient _httpClient;

  FirestoreRestClient({
    required this.projectId,
    required this.apiKey,
    HttpClient? httpClient,
  }) : _httpClient = httpClient ?? HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);

  String get _baseUrl =>
      'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents';

  /// Lista todos os documentos de uma coleção (com paginação automática).
  Future<List<Map<String, dynamic>>> listDocuments(String collection) async {
    final results = <Map<String, dynamic>>[];
    String? pageToken;

    do {
      final uri = Uri.parse('$_baseUrl/$collection').replace(
        queryParameters: {
          'key': apiKey,
          'pageSize': '200',
          'pageToken': ?pageToken,
        },
      );

      final request = await _httpClient.getUrl(uri);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode != 200) {
        throw HttpException(
          'Firestore REST GET $collection falhou (${response.statusCode}): $body',
          uri: uri,
        );
      }

      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final documents = decoded['documents'] as List<dynamic>? ?? const [];

      for (final doc in documents) {
        if (doc is Map<String, dynamic>) {
          final fields = doc['fields'] as Map<String, dynamic>? ?? const {};
          results.add(_decodeFields(fields));
        }
      }

      pageToken = decoded['nextPageToken'] as String?;
    } while (pageToken != null && pageToken.isNotEmpty);

    return results;
  }

  /// Cria ou sobrescreve um documento pelo seu ID (`PATCH`).
  Future<void> setDocument(
    String collection,
    String documentId,
    Map<String, dynamic> data,
  ) async {
    final uri = Uri.parse('$_baseUrl/$collection/$documentId').replace(
      queryParameters: {'key': apiKey},
    );

    final request = await _httpClient.patchUrl(uri);
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({'fields': _encodeFields(data)}));

    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Firestore REST PATCH $collection/$documentId falhou (${response.statusCode}): $body',
        uri: uri,
      );
    }
  }

  void close() {
    _httpClient.close(force: true);
  }

  static Map<String, dynamic> _encodeFields(Map<String, dynamic> data) {
    final encoded = <String, dynamic>{};
    data.forEach((key, value) {
      encoded[key] = _encodeValue(value);
    });
    return encoded;
  }

  static Map<String, dynamic> _encodeValue(dynamic value) {
    if (value == null) return {'nullValue': null};
    if (value is bool) return {'booleanValue': value};
    if (value is int) return {'integerValue': value.toString()};
    if (value is double) return {'doubleValue': value};
    if (value is String) return {'stringValue': value};
    if (value is List) {
      return {
        'arrayValue': {
          'values': value.map(_encodeValue).toList(),
        },
      };
    }
    if (value is Map<String, dynamic>) {
      return {
        'mapValue': {'fields': _encodeFields(value)},
      };
    }
    return {'stringValue': value.toString()};
  }

  static Map<String, dynamic> _decodeFields(Map<String, dynamic> fields) {
    final decoded = <String, dynamic>{};
    fields.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        decoded[key] = _decodeValue(value);
      }
    });
    return decoded;
  }

  static dynamic _decodeValue(Map<String, dynamic> value) {
    if (value.containsKey('nullValue')) return null;
    if (value.containsKey('booleanValue')) return value['booleanValue'] as bool;
    if (value.containsKey('integerValue')) {
      return int.tryParse(value['integerValue'].toString()) ?? 0;
    }
    if (value.containsKey('doubleValue')) {
      return (value['doubleValue'] as num).toDouble();
    }
    if (value.containsKey('stringValue')) return value['stringValue'] as String;
    if (value.containsKey('arrayValue')) {
      final arr = value['arrayValue'] as Map<String, dynamic>? ?? const {};
      final values = arr['values'] as List<dynamic>? ?? const [];
      return values
          .whereType<Map<String, dynamic>>()
          .map(_decodeValue)
          .toList();
    }
    if (value.containsKey('mapValue')) {
      final map = value['mapValue'] as Map<String, dynamic>? ?? const {};
      final fields = map['fields'] as Map<String, dynamic>? ?? const {};
      return _decodeFields(fields);
    }
    return null;
  }
}
