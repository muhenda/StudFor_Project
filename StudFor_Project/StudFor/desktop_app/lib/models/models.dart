/// Plain data classes that mirror the JSON returned by the PHP API.
library;

class AppUser {
  final int id;
  final String fullName;
  final String email;
  final List<String> roles;
  AppUser({required this.id, required this.fullName, required this.email, required this.roles});

  bool get canShare => roles.contains('teacher') || roles.contains('admin');
  String get primaryRole => roles.isEmpty ? 'student' : roles.first;
  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
  }

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: (j['id'] as num).toInt(),
        fullName: j['full_name'] as String,
        email: j['email'] as String,
        roles: (j['roles'] as List? ?? []).cast<String>(),
      );
}

class Subject {
  final int id;
  final String name;
  final String level;
  Subject({required this.id, required this.name, required this.level});
  factory Subject.fromJson(Map<String, dynamic> j) =>
      Subject(id: (j['id'] as num).toInt(), name: j['name'] as String, level: j['level'] as String);
  String get label => '$name · $level';
}

class StudyResource {
  final int id;
  final String title;
  final String description;
  final String subject;
  final String level;
  final String type; // pdf | image | video | note
  final String visibility;
  final String uploadedBy;
  final String createdAt;
  final String originalName;
  final int? sizeBytes;
  final bool hasFile;
  final bool bookmarked;
  final String? bodyText;

  StudyResource({
    required this.id,
    required this.title,
    required this.description,
    required this.subject,
    required this.level,
    required this.type,
    required this.visibility,
    required this.uploadedBy,
    required this.createdAt,
    required this.originalName,
    required this.sizeBytes,
    required this.hasFile,
    required this.bookmarked,
    this.bodyText,
  });

  StudyResource copyWith({bool? bookmarked}) => StudyResource(
        id: id, title: title, description: description, subject: subject, level: level, type: type,
        visibility: visibility, uploadedBy: uploadedBy, createdAt: createdAt, originalName: originalName,
        sizeBytes: sizeBytes, hasFile: hasFile, bookmarked: bookmarked ?? this.bookmarked, bodyText: bodyText,
      );

  factory StudyResource.fromJson(Map<String, dynamic> j) => StudyResource(
        id: (j['id'] as num).toInt(),
        title: j['title'] as String,
        description: j['description'] as String? ?? '',
        subject: j['subject'] as String? ?? 'General',
        level: j['level'] as String? ?? '',
        type: j['resource_type'] as String,
        visibility: j['visibility'] as String? ?? 'private',
        uploadedBy: j['uploaded_by_name'] as String? ?? 'Unknown',
        createdAt: j['created_at'] as String? ?? '',
        originalName: j['original_name'] as String? ?? '',
        sizeBytes: (j['size_bytes'] as num?)?.toInt(),
        hasFile: j['has_file'] as bool? ?? false,
        bookmarked: j['bookmarked'] as bool? ?? false,
        bodyText: j['body_text'] as String?,
      );
}

class PagedResources {
  final List<StudyResource> items;
  final int page;
  final int pages;
  final int total;
  PagedResources(this.items, this.page, this.pages, this.total);
}

class Conversation {
  final int id;
  final String title;
  Conversation({required this.id, required this.title});
  factory Conversation.fromJson(Map<String, dynamic> j) =>
      Conversation(id: (j['id'] as num).toInt(), title: j['title'] as String);
}

class ChatMessage {
  final String role; // user | assistant
  final String content;
  final List<String> sources;
  ChatMessage({required this.role, required this.content, this.sources = const []});
  bool get isUser => role == 'user';
}
