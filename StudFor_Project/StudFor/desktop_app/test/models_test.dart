import 'package:flutter_test/flutter_test.dart';
import 'package:studfor_desktop/models/models.dart';

void main() {
  test('StudyResource parses the JSON returned by the PHP API', () {
    final r = StudyResource.fromJson({
      'id': 42, 'title': 'Computer Networks Study Notes', 'resource_type': 'note',
      'subject': null, 'visibility': 'public', 'has_file': false, 'bookmarked': true,
    });
    expect(r.id, 42);
    expect(r.subject, 'General'); // null subject falls back safely
    expect(r.bookmarked, isTrue);
  });

  test('AppUser role helpers', () {
    final u = AppUser.fromJson({'id': 1, 'full_name': 'Grace Teacher', 'email': 'g@x.test', 'roles': ['teacher']});
    expect(u.canShare, isTrue);
    expect(u.initials, 'GT');
  });
}
