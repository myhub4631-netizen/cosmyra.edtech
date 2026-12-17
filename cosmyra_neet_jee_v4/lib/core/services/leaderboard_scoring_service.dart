import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_service.dart';

/// Manages the neet-jee.in Points & Exam Marking Leaderboard System:
/// - Points: +10 per correct answer (Practice & Mock Tests), 0 for wrong,
///   0 for repeating the same question within 24 hours.
/// - Timeframes (IST UTC+5:30): Daily (00:00 IST), Weekly (Mon 00:00 IST),
///   Monthly (1st 00:00 IST), All Time.
/// - Marks & Ranks: Average test score per exam (NEET, JEE Main, JEE Advanced)
///   from submitted Mock Tests / Test Series only (negative scores allowed),
///   with exam-specific subject tie-breakers.
class LeaderboardScoringService {
  static const String _configKey = 'leaderboard_scoring_config';
  static const String _statsPrefix = 'leaderboard_stats_';

  /// Current IST DateTime (UTC+5:30)
  static DateTime nowIst() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

  static String dailyKeyIst([DateTime? ist]) {
    final d = ist ?? nowIst();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  /// Monday 00:00 IST week key (YYYY-MM-DD of that Monday)
  static String weeklyKeyIst([DateTime? ist]) {
    final d = ist ?? nowIst();
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return dailyKeyIst(monday);
  }

  static String monthlyKeyIst([DateTime? ist]) {
    final d = ist ?? nowIst();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
  }

  static String normalizeExamBucket(String? rawExam) {
    final e = (rawExam ?? 'NEET').toUpperCase();
    if (e.contains('ADV')) return 'JEE Advanced';
    if (e.contains('JEE')) return 'JEE Main';
    return 'NEET';
  }

  static Future<Map<String, dynamic>> getScoringConfig() async {
    try {
      final res = await SupabaseService.client
          .from('system_config')
          .select('value')
          .eq('key', _configKey)
          .maybeSingle();
      if (res != null && res['value'] != null) {
        final raw = res['value'] is String ? jsonDecode(res['value']) : res['value'];
        if (raw is Map) {
          return {
            'points_per_correct': (raw['points_per_correct'] as num?)?.toInt() ?? 10,
            'points_per_wrong': (raw['points_per_wrong'] as num?)?.toInt() ?? 0,
            'repeat_cooldown_hours': (raw['repeat_cooldown_hours'] as num?)?.toInt() ?? 24,
          };
        }
      }
    } catch (e) {
      debugPrint('Notice loading scoring config: $e');
    }
    return {
      'points_per_correct': 10,
      'points_per_wrong': 0,
      'repeat_cooldown_hours': 24,
    };
  }

  static Future<void> saveScoringConfig({
    required int pointsPerCorrect,
    required int pointsPerWrong,
    required int repeatCooldownHours,
  }) async {
    final payload = {
      'points_per_correct': pointsPerCorrect,
      'points_per_wrong': pointsPerWrong,
      'repeat_cooldown_hours': repeatCooldownHours,
      'updated_at': DateTime.now().toIso8601String(),
    };
    await SupabaseService.client.from('system_config').upsert({
      'key': _configKey,
      'value': payload,
    }, onConflict: 'key');
  }

  static Map<String, dynamic> _rolloverTimeframes(Map<String, dynamic> stats) {
    final dKey = dailyKeyIst();
    final wKey = weeklyKeyIst();
    final mKey = monthlyKeyIst();

    if (stats['daily_key'] != dKey) {
      stats['daily_key'] = dKey;
      stats['daily_pts'] = 0;
    }
    if (stats['weekly_key'] != wKey) {
      stats['weekly_key'] = wKey;
      stats['weekly_pts'] = 0;
    }
    if (stats['monthly_key'] != mKey) {
      stats['monthly_key'] = mKey;
      stats['monthly_pts'] = 0;
    }
    stats['all_time_pts'] = (stats['all_time_pts'] as num?)?.toInt() ?? 0;
    stats['admin_bonus_pts'] = (stats['admin_bonus_pts'] as num?)?.toInt() ?? 0;
    return stats;
  }

  static Future<Map<String, dynamic>> _loadOrInitUserStats(String userId) async {
    final key = '$_statsPrefix$userId';
    try {
      final res = await SupabaseService.client
          .from('system_config')
          .select('value')
          .eq('key', key)
          .maybeSingle();
      if (res != null && res['value'] != null) {
        final raw = res['value'] is String ? jsonDecode(res['value']) : res['value'];
        if (raw is Map) {
          return _rolloverTimeframes(Map<String, dynamic>.from(raw));
        }
      }
    } catch (e) {
      debugPrint('Notice loading user leaderboard stats ($userId): $e');
    }
    return _rolloverTimeframes({
      'user_id': userId,
      'recent_questions': <String, dynamic>{},
      'practice_attempted': 0,
      'practice_correct': 0,
      'exam_test_stats': <String, dynamic>{},
    });
  }

  static Future<void> _saveUserStats(String userId, Map<String, dynamic> stats) async {
    final key = '$_statsPrefix$userId';
    stats['user_id'] = userId;
    stats['updated_at'] = DateTime.now().toIso8601String();
    await SupabaseService.client.from('system_config').upsert({
      'key': key,
      'value': stats,
    }, onConflict: 'key');
  }

  /// Resolves the canonical `profiles.id` for the current user (ID first, then email).
  static Future<Map<String, dynamic>?> resolveUserProfileRow([String? explicitUserId]) async {
    final String? uid = (explicitUserId != null &&
            explicitUserId.isNotEmpty &&
            explicitUserId != 'usr-current' &&
            explicitUserId != 'student_anon')
        ? explicitUserId
        : (SupabaseService.client.auth.currentUser?.id ?? SupabaseService.activeUserSession?.id);
    if (uid != null && uid.isNotEmpty && uid != 'usr-current' && uid != 'student_anon') {
      try {
        final targetUid = SupabaseService.toValidUuid(uid);
        final byId = await SupabaseService.client
            .from('profiles')
            .select('id, email, full_name, questions_attempted, total_correct, accuracy')
            .eq('id', targetUid)
            .maybeSingle();
        if (byId != null) return Map<String, dynamic>.from(byId);
      } catch (_) {}
    }
    final String? email = (SupabaseService.client.auth.currentUser?.email ??
            SupabaseService.activeUserSession?.email)
        ?.trim();
    if (email != null && email.isNotEmpty) {
      try {
        final byEmail = await SupabaseService.client
            .from('profiles')
            .select('id, email, full_name, questions_attempted, total_correct, accuracy')
            .ilike('email', email)
            .limit(1)
            .maybeSingle();
        if (byEmail != null) return Map<String, dynamic>.from(byEmail);
      } catch (_) {}
    }
    return null;
  }

  /// Records a single answered question in Practice mode:
  /// - Awards +10 pts if correct AND same questionId was NOT answered correctly in the last 24h.
  /// - Awards 0 pts for wrong answers or 24h repeats.
  /// - Does NOT affect "Marks & Ranks" (Mock Tests / Test Series only).
  static Future<int> recordPracticeQuestion({
    required String questionId,
    required bool isCorrect,
  }) async {
    try {
      final prof = await resolveUserProfileRow();
      if (prof == null) return 0;
      final String targetUid = prof['id'].toString();
      final cfg = await getScoringConfig();
      final int ptsCorrect = (cfg['points_per_correct'] as num).toInt();
      final int ptsWrong = (cfg['points_per_wrong'] as num).toInt();
      final int cooldownHrs = (cfg['repeat_cooldown_hours'] as num).toInt();

      final stats = await _loadOrInitUserStats(targetUid);
      final Map<String, dynamic> recent = stats['recent_questions'] is Map
          ? Map<String, dynamic>.from(stats['recent_questions'] as Map)
          : {};

      final nowUtc = DateTime.now().toUtc();
      // Prune entries older than cooldownHrs
      recent.removeWhere((_, ts) {
        final dt = DateTime.tryParse(ts.toString())?.toUtc();
        return dt == null || nowUtc.difference(dt).inHours >= cooldownHrs;
      });

      int awarded = 0;
      if (isCorrect) {
        final String qKey = questionId.trim().isNotEmpty ? questionId.trim() : 'anon_${nowUtc.microsecondsSinceEpoch}';
        final prevTs = recent[qKey] != null ? DateTime.tryParse(recent[qKey].toString())?.toUtc() : null;
        final bool withinCooldown = prevTs != null && nowUtc.difference(prevTs).inHours < cooldownHrs;
        if (!withinCooldown) {
          awarded = ptsCorrect;
          recent[qKey] = nowUtc.toIso8601String();
        }
      } else {
        awarded = ptsWrong;
      }

      if (awarded != 0) {
        stats['daily_pts'] = ((stats['daily_pts'] as num?)?.toInt() ?? 0) + awarded;
        stats['weekly_pts'] = ((stats['weekly_pts'] as num?)?.toInt() ?? 0) + awarded;
        stats['monthly_pts'] = ((stats['monthly_pts'] as num?)?.toInt() ?? 0) + awarded;
        stats['all_time_pts'] = ((stats['all_time_pts'] as num?)?.toInt() ?? 0) + awarded;
      }
      stats['recent_questions'] = recent;
      stats['practice_attempted'] = ((stats['practice_attempted'] as num?)?.toInt() ?? 0) + 1;
      if (isCorrect) {
        stats['practice_correct'] = ((stats['practice_correct'] as num?)?.toInt() ?? 0) + 1;
      }
      await _saveUserStats(targetUid, stats);

      // Sync aggregate accuracy/attempts on profiles
      final int prevAttempted = (prof['questions_attempted'] as num?)?.toInt() ?? 0;
      final int prevCorrect = (prof['total_correct'] as num?)?.toInt() ?? 0;
      final int newAttempted = prevAttempted + 1;
      final int newCorrect = prevCorrect + (isCorrect ? 1 : 0);
      final double newAcc = newAttempted > 0 ? ((newCorrect / newAttempted) * 100.0).clamp(0.0, 100.0) : 0.0;
      await SupabaseService.client.from('profiles').update({
        'questions_attempted': newAttempted,
        'total_correct': newCorrect,
        'accuracy': double.parse(newAcc.toStringAsFixed(1)),
      }).eq('id', targetUid);

      return awarded;
    } catch (e) {
      debugPrint('Notice in recordPracticeQuestion: $e');
      return 0;
    }
  }

  /// Records a submitted Mock Test / Test Series attempt:
  /// - Updates "Marks & Ranks" average test score for the respective exam (negative scores allowed).
  /// - Awards +10 pts per correct question (0 for wrong, 0 for 24h repeats) to Points leaderboard.
  static Future<void> recordSubmittedMockTest({
    required String? userId,
    required String exam,
    required double score,
    required double maxScore,
    required int attemptedCount,
    required int correctCount,
    required int incorrectCount,
    required List<String> correctQuestionIds,
    required Map<String, double> subjectScores,
  }) async {
    try {
      final prof = await resolveUserProfileRow(userId);
      if (prof == null) return;
      final String targetUid = prof['id'].toString();
      final cfg = await getScoringConfig();
      final int ptsCorrect = (cfg['points_per_correct'] as num).toInt();
      final int cooldownHrs = (cfg['repeat_cooldown_hours'] as num).toInt();

      final stats = await _loadOrInitUserStats(targetUid);
      final Map<String, dynamic> recent = stats['recent_questions'] is Map
          ? Map<String, dynamic>.from(stats['recent_questions'] as Map)
          : {};
      final nowUtc = DateTime.now().toUtc();
      recent.removeWhere((_, ts) {
        final dt = DateTime.tryParse(ts.toString())?.toUtc();
        return dt == null || nowUtc.difference(dt).inHours >= cooldownHrs;
      });

      int awarded = 0;
      for (final qId in correctQuestionIds) {
        final qKey = qId.trim();
        if (qKey.isEmpty) continue;
        final prevTs = recent[qKey] != null ? DateTime.tryParse(recent[qKey].toString())?.toUtc() : null;
        if (prevTs == null || nowUtc.difference(prevTs).inHours >= cooldownHrs) {
          awarded += ptsCorrect;
          recent[qKey] = nowUtc.toIso8601String();
        }
      }

      if (awarded > 0) {
        stats['daily_pts'] = ((stats['daily_pts'] as num?)?.toInt() ?? 0) + awarded;
        stats['weekly_pts'] = ((stats['weekly_pts'] as num?)?.toInt() ?? 0) + awarded;
        stats['monthly_pts'] = ((stats['monthly_pts'] as num?)?.toInt() ?? 0) + awarded;
        stats['all_time_pts'] = ((stats['all_time_pts'] as num?)?.toInt() ?? 0) + awarded;
      }
      stats['recent_questions'] = recent;

      // Update Exam-specific Average Test Score (Marks & Ranks)
      final String examBucket = normalizeExamBucket(exam);
      final Map<String, dynamic> allExamStats = stats['exam_test_stats'] is Map
          ? Map<String, dynamic>.from(stats['exam_test_stats'] as Map)
          : {};
      final Map<String, dynamic> cur = allExamStats[examBucket] is Map
          ? Map<String, dynamic>.from(allExamStats[examBucket] as Map)
          : {
              'total_score': 0.0,
              'test_count': 0,
              'avg_score': 0.0,
              'max_score': maxScore,
              'total_correct': 0,
              'total_attempted': 0,
              'total_incorrect': 0,
              'subject_totals': <String, dynamic>{},
            };

      final double newTotalScore = ((cur['total_score'] as num?)?.toDouble() ?? 0.0) + score;
      final int newTestCount = ((cur['test_count'] as num?)?.toInt() ?? 0) + 1;
      final double newAvgScore = double.parse((newTotalScore / newTestCount).toStringAsFixed(2));
      final int newCorr = ((cur['total_correct'] as num?)?.toInt() ?? 0) + correctCount;
      final int newAtt = ((cur['total_attempted'] as num?)?.toInt() ?? 0) + attemptedCount;
      final int newInc = ((cur['total_incorrect'] as num?)?.toInt() ?? 0) + incorrectCount;

      final Map<String, dynamic> subjTotals = cur['subject_totals'] is Map
          ? Map<String, dynamic>.from(cur['subject_totals'] as Map)
          : {};
      subjectScores.forEach((subj, val) {
        subjTotals[subj] = ((subjTotals[subj] as num?)?.toDouble() ?? 0.0) + val;
      });

      cur['total_score'] = newTotalScore;
      cur['test_count'] = newTestCount;
      cur['avg_score'] = newAvgScore;
      cur['max_score'] = maxScore;
      cur['total_correct'] = newCorr;
      cur['total_attempted'] = newAtt;
      cur['total_incorrect'] = newInc;
      cur['subject_totals'] = subjTotals;
      cur['last_submitted_at'] = nowUtc.toIso8601String();
      allExamStats[examBucket] = cur;
      stats['exam_test_stats'] = allExamStats;

      await _saveUserStats(targetUid, stats);

      // Also sync aggregate attempts/correct/accuracy to profiles
      final int prevAttempted = (prof['questions_attempted'] as num?)?.toInt() ?? 0;
      final int prevCorrect = (prof['total_correct'] as num?)?.toInt() ?? 0;
      final int totalAtt = prevAttempted + attemptedCount;
      final int totalCor = prevCorrect + correctCount;
      final double newAcc = totalAtt > 0 ? ((totalCor / totalAtt) * 100.0).clamp(0.0, 100.0) : 0.0;
      await SupabaseService.client.from('profiles').update({
        'questions_attempted': totalAtt,
        'total_correct': totalCor,
        'accuracy': double.parse(newAcc.toStringAsFixed(1)),
      }).eq('id', targetUid);
    } catch (e) {
      debugPrint('Notice in recordSubmittedMockTest: $e');
    }
  }

  /// Fetch all per-user stats from `system_config` (`leaderboard_stats_%`).
  static Future<Map<String, Map<String, dynamic>>> fetchAllUserStats() async {
    final Map<String, Map<String, dynamic>> out = {};
    try {
      final res = await SupabaseService.client
          .from('system_config')
          .select('key, value')
          .like('key', '$_statsPrefix%');
      for (final row in (res as List)) {
        final key = (row['key'] ?? '').toString();
        final uid = key.replaceFirst(_statsPrefix, '');
        if (uid.isEmpty) continue;
        final raw = row['value'] is String ? jsonDecode(row['value']) : row['value'];
        if (raw is Map) {
          out[uid] = _rolloverTimeframes(Map<String, dynamic>.from(raw));
        }
      }
    } catch (e) {
      debugPrint('Notice fetching all leaderboard_stats: $e');
    }
    return out;
  }

  /// Admin action: Award or deduct bonus points for a specific user (or reset to 0).
  static Future<void> adminAdjustUserPoints({
    required String userId,
    required int deltaPoints,
    bool resetUser = false,
  }) async {
    final stats = resetUser
        ? _rolloverTimeframes({
            'user_id': userId,
            'recent_questions': <String, dynamic>{},
            'practice_attempted': 0,
            'practice_correct': 0,
            'exam_test_stats': <String, dynamic>{},
            'all_time_pts': 0,
            'admin_bonus_pts': 0,
          })
        : await _loadOrInitUserStats(userId);

    if (!resetUser) {
      stats['admin_bonus_pts'] = ((stats['admin_bonus_pts'] as num?)?.toInt() ?? 0) + deltaPoints;
      stats['daily_pts'] = ((stats['daily_pts'] as num?)?.toInt() ?? 0) + deltaPoints;
      stats['weekly_pts'] = ((stats['weekly_pts'] as num?)?.toInt() ?? 0) + deltaPoints;
      stats['monthly_pts'] = ((stats['monthly_pts'] as num?)?.toInt() ?? 0) + deltaPoints;
      stats['all_time_pts'] = ((stats['all_time_pts'] as num?)?.toInt() ?? 0) + deltaPoints;
    } else {
      await SupabaseService.client.from('profiles').update({
        'questions_attempted': 0,
        'total_correct': 0,
        'accuracy': 0,
        'rank': 0,
      }).eq('id', userId);
    }

    await _saveUserStats(userId, stats);
  }

  /// Admin action: Reset ALL users' leaderboard stats and profile counters to 0.
  static Future<void> resetAllUsersLeaderboardStats() async {
    try {
      await SupabaseService.client
          .from('system_config')
          .delete()
          .like('key', '$_statsPrefix%');
    } catch (e) {
      debugPrint('Notice deleting leaderboard_stats rows: $e');
    }
    try {
      await SupabaseService.client
          .from('profiles')
          .update({
            'questions_attempted': 0,
            'total_correct': 0,
            'accuracy': 0,
            'rank': 0,
          })
          .neq('id', '00000000-0000-0000-0000-000000000000');
    } catch (e) {
      debugPrint('Notice resetting profiles stats: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cosmyra_test_attempts_history');
    } catch (_) {}
  }

  /// Exam-pattern tie-breaker comparator for Marks & Ranks:
  /// - NEET: Avg Score -> Biology (Botany+Zoology) -> Chemistry -> Physics -> Accuracy -> Fewer Incorrect
  /// - JEE: Avg Score -> Mathematics -> Physics -> Chemistry -> Accuracy -> Fewer Incorrect
  static int compareMarksEntries(Map<String, dynamic> a, Map<String, dynamic> b, String examBucket) {
    final double scoreA = (a['avg_score'] as num?)?.toDouble() ?? (a['score'] as num?)?.toDouble() ?? 0.0;
    final double scoreB = (b['avg_score'] as num?)?.toDouble() ?? (b['score'] as num?)?.toDouble() ?? 0.0;
    final int cScore = scoreB.compareTo(scoreA);
    if (cScore != 0) return cScore;

    final Map<String, dynamic> sA = (a['subject_totals'] is Map) ? Map<String, dynamic>.from(a['subject_totals']) : {};
    final Map<String, dynamic> sB = (b['subject_totals'] is Map) ? Map<String, dynamic>.from(b['subject_totals']) : {};

    if (examBucket == 'NEET') {
      final double bioA = ((sA['Biology'] ?? 0) as num).toDouble() + ((sA['Botany'] ?? 0) as num).toDouble() + ((sA['Zoology'] ?? 0) as num).toDouble();
      final double bioB = ((sB['Biology'] ?? 0) as num).toDouble() + ((sB['Botany'] ?? 0) as num).toDouble() + ((sB['Zoology'] ?? 0) as num).toDouble();
      if (bioB.compareTo(bioA) != 0) return bioB.compareTo(bioA);

      final double chemA = ((sA['Chemistry'] ?? 0) as num).toDouble();
      final double chemB = ((sB['Chemistry'] ?? 0) as num).toDouble();
      if (chemB.compareTo(chemA) != 0) return chemB.compareTo(chemA);

      final double phyA = ((sA['Physics'] ?? 0) as num).toDouble();
      final double phyB = ((sB['Physics'] ?? 0) as num).toDouble();
      if (phyB.compareTo(phyA) != 0) return phyB.compareTo(phyA);
    } else {
      final double mathA = ((sA['Mathematics'] ?? 0) as num).toDouble();
      final double mathB = ((sB['Mathematics'] ?? 0) as num).toDouble();
      if (mathB.compareTo(mathA) != 0) return mathB.compareTo(mathA);

      final double phyA = ((sA['Physics'] ?? 0) as num).toDouble();
      final double phyB = ((sB['Physics'] ?? 0) as num).toDouble();
      if (phyB.compareTo(phyA) != 0) return phyB.compareTo(phyA);

      final double chemA = ((sA['Chemistry'] ?? 0) as num).toDouble();
      final double chemB = ((sB['Chemistry'] ?? 0) as num).toDouble();
      if (chemB.compareTo(chemA) != 0) return chemB.compareTo(chemA);
    }

    final double accA = (a['accuracy'] as num?)?.toDouble() ?? 0.0;
    final double accB = (b['accuracy'] as num?)?.toDouble() ?? 0.0;
    if (accB.compareTo(accA) != 0) return accB.compareTo(accA);

    final int incA = (a['incorrect_count'] as num?)?.toInt() ?? 0;
    final int incB = (b['incorrect_count'] as num?)?.toInt() ?? 0;
    return incA.compareTo(incB);
  }
}
