import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;

import 'api_service.dart';

/// Talks to the text-based interview API:
///   POST /sessions                               create session
///   POST /sessions/{id}/questions/next           one question at a time
///   POST /sessions/{id}/answers                  record a typed answer
///   POST /sessions/{id}/answers/{aid}/finalize   generate per-answer feedback
///   POST /sessions/{id}/complete                 final scoring
///   GET  /sessions/{id}/report                   full report
///   GET  /sessions                               history
///   GET  /dashboard/stats                        dashboard metrics
///   GET  /api/jobs/                              selectable job positions
class InterviewService {
  // ── List available job positions ───────────────────────────────────
  // GET /api/jobs/ -> flat list [{id, title, description, skills:[...]}]
  static Future<List<Map<String, dynamic>>> getJobs() async {
    try {
      final res = await ApiService.get('/api/jobs/', auth: false);
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is List) {
          return body.cast<Map<String, dynamic>>();
        }
      }
    } catch (_) {}
    return [];
  }

  // ── Start session ──────────────────────────────────────────────────
  // POST /sessions {position_id, session_type, max_questions?}
  static Future<Map<String, dynamic>> startSession({
    required int positionId,
    String sessionType = 'standard',
    int? maxQuestions,
  }) async {
    try {
      final res = await ApiService.post(
        '/sessions',
        body: {
          'position_id': positionId,
          'session_type': sessionType,
          if (maxQuestions != null) 'max_questions': maxQuestions,
        },
        auth: true,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 201 && body is Map<String, dynamic>) {
        return {
          'success': true,
          'session_id': body['id'],
          'max_questions': body['max_questions'],
          'status': body['status'],
        };
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not start session')
            : 'Could not start session',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // ── Next question ───────────────────────────────────────────────────
  // POST /sessions/<id>/questions/next ->
  // {session_id, question_id, question_text, question_count, is_finished}
  static Future<Map<String, dynamic>> getNextQuestion(int sessionId) async {
    try {
      final res = await ApiService.post('/sessions/$sessionId/questions/next');
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        return {
          'success': true,
          'question_id': body['question_id'],
          'question_text': body['question_text'] ?? '',
          'question_count': body['question_count'] ?? 0,
          'is_finished': body['is_finished'] == true,
        };
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not load question')
            : 'Could not load question',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // ── Submit a typed answer ───────────────────────────────────────────
  // POST /sessions/<id>/answers {question_id, answer_text} -> {answer_id}
  // then POST /sessions/<id>/answers/<answer_id>/finalize {generate_feedback}
  static Future<Map<String, dynamic>> submitAnswer({
    required int sessionId,
    required int questionId,
    required String answerText,
    bool generateFeedback = true,
  }) async {
    try {
      final startRes = await ApiService.post(
        '/sessions/$sessionId/answers',
        body: {'question_id': questionId, 'answer_text': answerText},
      );
      final startBody = jsonDecode(startRes.body);
      if (startRes.statusCode != 201 || startBody is! Map<String, dynamic>) {
        return {
          'success': false,
          'message': (startBody is Map<String, dynamic>)
              ? (startBody['message'] ?? 'Could not submit answer')
              : 'Could not submit answer',
        };
      }
      final answerId = startBody['answer_id'];

      final finalizeRes = await ApiService.post(
        '/sessions/$sessionId/answers/$answerId/finalize',
        body: {'generate_feedback': generateFeedback},
      );
      if (finalizeRes.statusCode != 200) {
        final fb = jsonDecode(finalizeRes.body);
        return {
          'success': false,
          'message': (fb is Map<String, dynamic>)
              ? (fb['message'] ?? 'Could not finalize answer')
              : 'Could not finalize answer',
        };
      }
      return {'success': true, 'answer_id': answerId};
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // ── Complete the session ────────────────────────────────────────────
  // POST /sessions/<id>/complete -> final scores
  static Future<Map<String, dynamic>> endSession(int sessionId) async {
    try {
      final res = await ApiService.post('/sessions/$sessionId/complete');
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        return {'success': true, 'data': body};
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not complete session')
            : 'Could not complete session',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // ── Session history ─────────────────────────────────────────────────
  // GET /sessions -> {sessions: [{id, status, session_type, start_time, ...}]}
  static Future<List<Map<String, dynamic>>> getSessionHistory() async {
    try {
      final res = await ApiService.get('/sessions', auth: true);
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        final sessions = (body['sessions'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
        // Surface the type under the key the history UI reads.
        return sessions
            .map((s) => {
                  ...s,
                  'length_type': s['session_type'] ?? 'standard',
                })
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> deleteSession(int sessionId) async {
    try {
      final res = await ApiService.delete('/sessions/$sessionId');
      if (res.statusCode == 200) return {'success': true};
      final body = jsonDecode(res.body);
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not delete session')
            : 'Could not delete session',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // ── Feedback / report ───────────────────────────────────────────────
  // GET /sessions/<id>/report, mapped to the feedback UI's expected shape.
  // Backend per-answer feedback fields are stored as plain strings, so each
  // answer contributes one bullet to the aggregated strengths/weaknesses/
  // suggestions lists.
  static Future<Map<String, dynamic>> generateFeedback(int sessionId) async {
    try {
      final res = await ApiService.get('/sessions/$sessionId/report');
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        final answers = (body['answers'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();

        final strengths = <String>[];
        final weaknesses = <String>[];
        final suggestions = <String>[];
        final qaPairs = <Map<String, dynamic>>[];

        void addBullet(List<String> target, dynamic value) {
          if (value == null) return;
          if (value is List) {
            target.addAll(
                value.map((e) => e.toString().trim()).where((e) => e.isNotEmpty));
          } else {
            final s = value.toString().trim();
            if (s.isNotEmpty) target.add(s);
          }
        }

        for (final a in answers) {
          final fb = (a['feedback'] as Map<String, dynamic>?) ?? const {};
          addBullet(strengths, fb['strengths']);
          addBullet(weaknesses, fb['weaknesses']);
          addBullet(suggestions, fb['suggestions']);
          qaPairs.add({
            'question': a['question_text'] ?? '',
            'answer': a['answer_text'] ?? '',
          });
        }

        double asScore(dynamic v) => v == null ? 0.0 : (v as num).toDouble();

        return {
          'success': true,
          'feedback': {
            'overall_score': asScore(body['final_interview_score']),
            // Text mode has no voice/facial analysis; surface the backend's
            // communication/behavioural/technical scores in those slots.
            'voice_score': asScore(body['communication_score']),
            'facial_score': asScore(body['behavioral_score']),
            'content_score': asScore(body['technical_score']),
            'strengths': strengths,
            'weaknesses': weaknesses,
            'suggestions': suggestions,
            'qa_pairs': qaPairs,
          },
        };
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not load feedback')
            : 'Could not load feedback',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // ── Dashboard metrics ───────────────────────────────────────────────
  // GET /dashboard/stats, mapped to the fields the home page reads.
  static Future<Map<String, dynamic>> getDashboardMetrics() async {
    try {
      final res = await ApiService.get('/dashboard/stats');
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        final avg = body['weekly_avg_interview_score'];
        return {
          'success': true,
          'data': {
            'average_score': avg == null ? 0 : (avg as num).round(),
            'total_sessions': body['completed_sessions_this_week'] ?? 0,
            'total_practice_minutes': body['total_practice_minutes'] ?? 0,
            // Backend doesn't compute a weakest category yet.
            'weakest_category': '',
            'status_message': body['status_message'] ?? '',
          },
        };
      }
      return {'success': false, 'message': 'Could not load metrics'};
    } catch (e) {
      return {'success': false, 'message': 'Failed to load metrics: $e'};
    }
  }

  static Future<Map<String, dynamic>> getProgressSummary() async {
    try {
      final res = await ApiService.get('/progress/summary');
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        return {'success': true, 'data': body};
      }
      return {'success': false, 'message': 'Could not load progress'};
    } catch (e) {
      return {'success': false, 'message': 'Failed to load progress: $e'};
    }
  }

  // ── Video answer flow (Phase 2) ─────────────────────────────────────
  // Split from submitAnswer (which creates+finalizes in one call): video needs
  // an answer_id BEFORE the clip is uploaded.

  // POST /sessions/<id>/answers {question_id} -> {answer_id}
  static Future<Map<String, dynamic>> createAnswer({
    required int sessionId,
    required int questionId,
  }) async {
    try {
      final res = await ApiService.post(
        '/sessions/$sessionId/answers',
        body: {'question_id': questionId},
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 201 && body is Map<String, dynamic>) {
        return {'success': true, 'answer_id': body['answer_id']};
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not create answer')
            : 'Could not create answer',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // POST (multipart) /sessions/<id>/answers/<answer_id>/media — field 'file'.
  // Backend transcribes + extracts facial metrics and stores them on the answer.
  static Future<Map<String, dynamic>> uploadAnswerMedia({
    required int sessionId,
    required int answerId,
    required XFile mediaFile,
  }) async {
    try {
      final uri = Uri.parse(
        '${ApiService.baseUrl}/sessions/$sessionId/answers/$answerId/media',
      );
      final request = http.MultipartRequest('POST', uri);

      final token = await ApiService.getToken();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      final bytes = await mediaFile.readAsBytes();
      request.files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: mediaFile.name,
      ));

      final streamed = await request.send();
      final res = await http.Response.fromStream(streamed);
      final body = jsonDecode(res.body);

      if ((res.statusCode == 200 || res.statusCode == 202) &&
          body is Map<String, dynamic>) {
        return {
          'success': true,
          'answer_id': body['answer_id'] ?? answerId,
          'media_status': body['media_status'],
          'transcript': body['transcript'] ?? '',
          'metrics': body['metrics'],
          'warning': body['warning'],
        };
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not upload answer')
            : 'Could not upload answer',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }

  // GET /sessions/<id>/answers/<answer_id>/media/status
  static Future<Map<String, dynamic>> getAnswerMediaStatus({
    required int sessionId,
    required int answerId,
  }) async {
    try {
      final res = await ApiService.get(
        '/sessions/$sessionId/answers/$answerId/media/status',
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        return {
          'success': true,
          'answer_id': body['answer_id'] ?? answerId,
          'media_status': body['media_status'],
          'metrics': body['metrics'],
        };
      }
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not check analysis status')
            : 'Could not check analysis status',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost â€” check your network and try again.',
      };
    }
  }

  // POST /sessions/<id>/answers/<answer_id>/finalize {generate_feedback}
  static Future<Map<String, dynamic>> finalizeAnswer({
    required int sessionId,
    required int answerId,
    bool generateFeedback = true,
  }) async {
    try {
      final res = await ApiService.post(
        '/sessions/$sessionId/answers/$answerId/finalize',
        body: {'generate_feedback': generateFeedback},
      );
      if (res.statusCode == 200) {
        return {'success': true, 'answer_id': answerId};
      }
      final body = jsonDecode(res.body);
      return {
        'success': false,
        'message': (body is Map<String, dynamic>)
            ? (body['message'] ?? 'Could not finalize answer')
            : 'Could not finalize answer',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection lost — check your network and try again.',
      };
    }
  }
}
