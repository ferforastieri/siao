import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

Future<MultipartFile> multipartFileFromXFile(
  XFile file, {
  String? filename,
}) {
  return MultipartFile.fromFile(
    file.path,
    filename: filename ?? file.name,
  );
}

/// Envia o arquivo em streaming direto para a URL assinada, sem carregar o
/// conteúdo inteiro na memória do aparelho.
Future<void> putSignedXFile(
  Uri uri,
  XFile file, {
  required String contentType,
  required int contentLength,
}) async {
  final client = http.Client();
  try {
    final request = http.StreamedRequest('PUT', uri);
    request.contentLength = contentLength;
    request.headers['content-type'] = contentType;
    request.headers['accept'] = 'application/json';
    final responseFuture = client.send(request);
    await request.sink.addStream(file.openRead());
    await request.sink.close();
    final streamed = await responseFuture.timeout(
      const Duration(minutes: 10),
    );
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        response.body.trim().isEmpty
            ? 'Não foi possível enviar o arquivo.'
            : response.body,
      );
    }
  } finally {
    client.close();
  }
}
