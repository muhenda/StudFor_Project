import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/models.dart';
import 'api_client.dart';

/// Repositories turn raw JSON into typed objects (guide 7.3, step 19).

class AuthRepository {
  final ApiClient api;
  AuthRepository(this.api);

  Future<({String token, AppUser user})> login(String email, String password) async {
    final d = await api.post('/api/v1/auth/login', body: {'email': email, 'password': password});
    return (token: d['token'] as String, user: AppUser.fromJson(d['user']));
  }

  Future<({String token, AppUser user})> register(String name, String email, String password) async {
    final d = await api.post('/api/v1/auth/register', body: {'full_name': name, 'email': email, 'password': password});
    return (token: d['token'] as String, user: AppUser.fromJson(d['user']));
  }

  Future<AppUser> me() async => AppUser.fromJson(await api.get('/api/v1/me'));
  Future<void> logout() => api.post('/api/v1/auth/logout');

  /// Public health probe used on the login screen and dashboard.
  Future<Map<String, dynamic>> health() async => Map<String, dynamic>.from(await api.get('/api/v1/health'));
}

class ResourceRepository {
  final ApiClient api;
  ResourceRepository(this.api);

  Future<List<Subject>> subjects() async =>
      (await api.get('/api/v1/subjects') as List).map((e) => Subject.fromJson(e)).toList();

  Future<PagedResources> list({String? q, int? subjectId, String? type, bool bookmarked = false, int page = 1}) async {
    final d = await api.get('/api/v1/resources', query: {
      if (q != null && q.isNotEmpty) 'q': q,
      if (subjectId != null) 'subject_id': subjectId,
      if (type != null) 'type': type,
      if (bookmarked) 'bookmarked': 1,
      'page': page,
      'per_page': 12,
    });
    final p = d['pagination'];
    return PagedResources(
      (d['items'] as List).map((e) => StudyResource.fromJson(e)).toList(),
      p['page'], p['pages'], p['total'],
    );
  }

  Future<StudyResource> detail(int id) async => StudyResource.fromJson(await api.get('/api/v1/resources/$id'));

  Future<void> setBookmark(int id, bool on) =>
      on ? api.post('/api/v1/resources/$id/bookmark') : api.delete('/api/v1/resources/$id/bookmark');

  Future<void> createNote({required String title, required String body, String? description, int? subjectId, String visibility = 'private'}) =>
      api.post('/api/v1/resources', body: {
        'title': title, 'body_text': body, 'description': description, 'subject_id': subjectId, 'visibility': visibility,
      });

  Future<void> upload({
    required String filePath, required String title, String? description,
    int? subjectId, String visibility = 'private', void Function(int, int)? onProgress,
  }) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: filePath.split(Platform.pathSeparator).last),
      'title': title,
      if (description != null && description.isNotEmpty) 'description': description,
      if (subjectId != null) 'subject_id': subjectId,
      'visibility': visibility,
    });
    await api.postForm('/api/v1/resources/upload', form, onProgress: onProgress);
  }

  /// Saves to Documents/StudFor Downloads and returns the local path.
  Future<String> download(StudyResource r, {void Function(int, int)? onProgress}) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}StudFor Downloads');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final safe = (r.originalName.isNotEmpty ? r.originalName : '${r.title}.bin').replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    final path = '${dir.path}${Platform.pathSeparator}${r.id}_$safe';
    await api.download('/api/v1/resources/${r.id}/download', path, onProgress: onProgress);
    return path;
  }
}

class AiRepository {
  final ApiClient api;
  AiRepository(this.api);

  Future<List<Conversation>> conversations() async =>
      (await api.get('/api/v1/ai/conversations') as List).map((e) => Conversation.fromJson(e)).toList();

  Future<List<ChatMessage>> messages(int conversationId) async {
    final d = await api.get('/api/v1/ai/conversations/$conversationId');
    return (d['messages'] as List).map((m) => ChatMessage(role: m['role'], content: m['content'])).toList();
  }

  Future<({int conversationId, ChatMessage answer})> chat(String message, {int? conversationId, int? resourceId}) async {
    final d = await api.post('/api/v1/ai/chat', body: {
      'message': message,
      if (conversationId != null) 'conversation_id': conversationId,
      if (resourceId != null) 'resource_id': resourceId,
    });
    final sources = (d['sources'] as List).map((s) => s['title'] as String).toList();
    return (
      conversationId: (d['conversation_id'] as num).toInt(),
      answer: ChatMessage(role: 'assistant', content: d['answer'] as String, sources: sources),
    );
  }
}
