import 'package:flutter/foundation.dart';
import '../models/models.dart';

/// Which tab is open, and (optionally) which resource the AI tutor should focus on.
class NavState extends ChangeNotifier {
  int index = 0; // 0 Home, 1 Resources, 2 AI Tutor
  StudyResource? aiFocus;

  void go(int i) { index = i; notifyListeners(); }

  void askAiAbout(StudyResource r) { aiFocus = r; index = 2; notifyListeners(); }

  void clearFocus() { aiFocus = null; notifyListeners(); }
}
