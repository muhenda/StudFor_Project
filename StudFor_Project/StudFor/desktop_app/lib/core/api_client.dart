import 'package:dio/dio.dart';
import '../config.dart';
import 'token_store.dart';

/// A friendly error the UI can show directly. Never contains stack traces or secrets.
class ApiException implements Exception {
  final String message;
  final int? status;
  final Map<String, dynamic> fieldErrors;
  ApiException(this.message, {this.status, this.fieldErrors = const {}});

  /// Combines field errors ("email: is already registered") into one readable line.
  String get detail => fieldErrors.isEmpty
      ? message
      : fieldErrors.entries.map((e) => '${e.key} ${e.value}').join('\n');

  @override
  String toString() => message;
}

/// The ONE API client (guide 7.2). It attaches the bearer token, unwraps the
/// {success,data,message} envelope and converts every failure into ApiException.
class ApiClient {
  final TokenStore tokens;
  void Function()? onUnauthorized; // called when a *logged-in* request returns 401 (expired session)
  late final Dio dio;

  ApiClient(this.tokens) {
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'Accept': 'application/json'},
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final t = await tokens.read();
        if (t != null) options.headers['Authorization'] = 'Bearer $t';
        handler.next(options);
      },
      onError: (e, handler) {
        final hadToken = e.requestOptions.headers.containsKey('Authorization');
        if (e.response?.statusCode == 401 && hadToken) onUnauthorized?.call();
        handler.next(e);
      },
    ));
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.get(path, queryParameters: query));

  Future<dynamic> post(String path, {Object? body}) => _send(() => dio.post(path, data: body));

  Future<dynamic> delete(String path) => _send(() => dio.delete(path));

  Future<dynamic> postForm(String path, FormData form, {void Function(int, int)? onProgress}) =>
      _send(() => dio.post(path, data: form, onSendProgress: onProgress));

  /// Downloads a protected file (PHP checks permission, then streams from SeaweedFS).
  Future<void> download(String path, String savePath, {void Function(int, int)? onProgress}) async {
    try {
      await dio.download(path, savePath, onReceiveProgress: onProgress);
    } on DioException catch (e) {
      throw _convert(e);
    }
  }

  Future<dynamic> _send(Future<Response> Function() call) async {
    try {
      final res = await call();
      final body = res.data;
      return body is Map<String, dynamic> ? body['data'] : body;
    } on DioException catch (e) {
      throw _convert(e);
    }
  }

  ApiException _convert(DioException e) {
    final data = e.response?.data;
    final status = e.response?.statusCode;
    if (data is Map<String, dynamic>) {
      return ApiException(
        (data['message'] as String?) ?? 'Request failed',
        status: status,
        fieldErrors: (data['errors'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
    }
    if (status == 403) return ApiException('You do not have access to this resource.', status: 403);
    if (status == 404) return ApiException('That item could not be found (it may have been removed).', status: 404);
    if (status == 401) return ApiException('Please sign in again.', status: 401);
    switch (e.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
        return ApiException('Cannot reach the StudFor server. Check that the API is running at ${AppConfig.apiBaseUrl}.');
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return ApiException('The server took too long to respond. Please try again.');
      default:
        return ApiException('Something went wrong (${status ?? 'no response'}). Please try again.', status: status);
    }
  }
}
