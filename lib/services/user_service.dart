import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_interview/services/api_service.dart';

class UserService {
  // ── Get Profile ──────────────────────────────────────────────────
  // GET /auth/me -> flat user object:
  // {id, name, email, experience_level, total_interviews, joined_at}
  static Future<Map<String, dynamic>?> getProfile() async {
    try {
      final response = await ApiService.get('/auth/me');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body is Map<String, dynamic>) {
          return body;
        }
      }
    } catch (_) {}
    return null;
  }

  // ── Update Profile ───────────────────────────────────────────────
  // PATCH /auth/profile only persists `name` and `experience_level`
  // (one of Junior|Mid|Senior). `fieldOfInterest`/`targetRole` are kept in the
  // signature for caller compatibility but are not stored on the backend user —
  // the desired role is chosen per-session as a JobPosition at interview start.
  static Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? fieldOfInterest,
    String? targetRole,
    String? experienceLevel,
  }) async {
    try {
      final response = await ApiService.patch(
        '/auth/profile',
        body: {
          if (name != null) 'name': name,
          if (experienceLevel != null) 'experience_level': experienceLevel,
        },
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body is Map<String, dynamic>) {
        if (name != null && name.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('user_name', name);
        }
        // Backend returns the updated user object flat.
        return {'success': true, 'data': body};
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Failed to update profile')
            : 'Failed to update profile',
      };
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // ── Setup Profile (After Registration) ───────────────────────────
  // There is no dedicated backend endpoint. The only persistable profile field
  // here is `experience_level` (+ name). The job field / target role are kept
  // locally so the interview setup screen can pre-select a matching JobPosition.
  static Future<Map<String, dynamic>> setupProfile({
    required String jobField,
    required String experienceLevel,
    required String targetRole,
    String? name,
    String? skills,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('job_field', jobField);
    await prefs.setString('target_role', targetRole);

    return updateProfile(
      name: name,
      experienceLevel: experienceLevel,
    );
  }
}
