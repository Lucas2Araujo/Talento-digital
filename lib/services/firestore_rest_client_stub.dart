/// Stub para Web (onde o SDK nativo `cloud_firestore` é utilizado diretamente).
class FirestoreRestClient {
  final String projectId;
  final String apiKey;

  FirestoreRestClient({
    required this.projectId,
    required this.apiKey,
  });

  Future<List<Map<String, dynamic>>> listDocuments(String collection) async {
    throw UnsupportedError('FirestoreRestClient não é usado na Web.');
  }

  Future<void> setDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    throw UnsupportedError('FirestoreRestClient não é usado na Web.');
  }

  void close() {}
}
