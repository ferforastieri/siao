import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

Future<MultipartFile> multipartFileFromXFile(
  XFile file, {
  String? filename,
}) async {
  return MultipartFile.fromBytes(
    await file.readAsBytes(),
    filename: filename ?? file.name,
  );
}

Future<void> putSignedXFile(
  Uri uri,
  XFile file, {
  required String contentType,
  required int contentLength,
}) async {
  final response = await http
      .put(
        uri,
        headers: {
          'content-type': contentType,
          'accept': 'application/json',
        },
        body: await file.readAsBytes(),
      )
      .timeout(const Duration(minutes: 10));
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception(
      response.body.trim().isEmpty
          ? 'Não foi possível enviar o arquivo.'
          : response.body,
    );
  }
}
