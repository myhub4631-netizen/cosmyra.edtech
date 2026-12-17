import 'dart:convert';

/// Parses and normalizes question arrays from uploaded JSON files for Step 1 & Step 2 bulk upload.
class JsonQuestionParser {
  /// Parses raw JSON text into a list of normalized question maps compatible with Step 2.
  /// Supports top-level JSON arrays (`[...]`) or objects containing `questions`, `data`, or `items`.
  static List<Map<String, dynamic>> parseQuestions(
    String rawJson, {
    String defaultSubject = 'Physics',
    String defaultPositiveMarks = '4',
    String defaultNegativeMarks = '-1',
  }) {
    final dynamic decoded = jsonDecode(rawJson);
    List<dynamic> rawList;

    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map) {
      final candidate = decoded['questions'] ?? decoded['data'] ?? decoded['items'];
      if (candidate is List) {
        rawList = candidate;
      } else {
        throw const FormatException(
          'JSON object must contain a "questions" array, or the root must be a JSON array.',
        );
      }
    } else {
      throw const FormatException('Root JSON value must be an array or an object with "questions".');
    }

    if (rawList.isEmpty) {
      throw const FormatException('The uploaded JSON file contains 0 questions.');
    }

    final List<Map<String, dynamic>> normalized = [];
    for (int i = 0; i < rawList.length; i++) {
      final item = rawList[i];
      if (item is! Map) {
        throw FormatException('Question at index $i is not a valid JSON object.');
      }
      final q = Map<String, dynamic>.from(item);

      final String qText = (q['question_text'] ??
              q['questionText'] ??
              q['question'] ??
              q['text'] ??
              '')
          .toString()
          .trim();

      final extracted = _extractOptionsAndImages(q);
      final List<String> opts = extracted['options'] as List<String>;
      final List<String?> optImgs = extracted['images'] as List<String?>;
      final List<dynamic> optIds = extracted['ids'] as List<dynamic>;
      final int? mapCorrectIdx = extracted['isCorrectIndex'] as int?;
      final int correctIdx = mapCorrectIdx ?? _extractCorrectIndex(q, opts, optIds);
      final String difficulty = _normalizeDifficulty(q['difficulty']);

      normalized.add({
        'id': '',
        'is_json_import': true,
        'question_number': q['question_number'] ?? q['questionNumber'] ?? (i + 1),
        'question_text': qText,
        'question_image': (q['question_image'] ?? q['questionImage'])?.toString(),
        'options': opts,
        'option_images': optImgs,
        'correct_option_index': correctIdx,
        'explanation': (q['explanation'] ?? q['solution'] ?? '').toString().trim(),
        'solution_video_url': (q['solution_video_url'] ?? q['solutionVideoUrl'])?.toString(),
        'difficulty': difficulty,
        'marks': (q['positive_marks'] ?? q['positiveMarks'] ?? q['marks'] ?? defaultPositiveMarks).toString(),
        'negative_marks': (q['negative_marks'] ?? q['negativeMarks'] ?? defaultNegativeMarks).toString(),
        'question_type': (q['question_type'] ?? q['questionType'] ?? q['q_type'] ?? 'MCQ (Single Correct)').toString(),
        'subject': (q['subject'] ?? defaultSubject).toString().trim().isNotEmpty
            ? (q['subject'] ?? defaultSubject).toString().trim()
            : defaultSubject,
        'chapter': (q['chapter'] ?? q['chapterTopic'] ?? '').toString().trim(),
        'chapter_id': (q['chapter_id'] ?? q['chapterId'] ?? '').toString().trim(),
        'topic': (q['topic'] ?? '').toString().trim(),
        'topic_id': (q['topic_id'] ?? q['topicId'] ?? '').toString().trim(),
      });
    }

    return normalized;
  }

  static Map<String, dynamic> _extractOptionsAndImages(Map<String, dynamic> q) {
    final List<String> opts = [];
    final List<String?> imgs = [];
    final List<dynamic> ids = [];
    int? isCorrectIndex;

    final rawOpts = q['options'];
    if (rawOpts is List) {
      for (int idx = 0; idx < rawOpts.length; idx++) {
        final o = rawOpts[idx];
        if (o is Map) {
          final text = (o['text'] ?? o['label'] ?? o['value'] ?? o['option'] ?? o['title'] ?? '').toString().trim();
          final rawImg = o['image'] ?? o['image_url'] ?? o['imageUrl'];
          final String? img = (rawImg != null && rawImg.toString().trim().isNotEmpty && rawImg.toString().trim().toLowerCase() != 'null')
              ? rawImg.toString().trim()
              : null;
          opts.add(text);
          imgs.add(img);
          ids.add(o['id']);
          if (o['is_correct'] == true || o['isCorrect'] == true) {
            isCorrectIndex = idx;
          }
        } else {
          opts.add(o?.toString().trim() ?? '');
          imgs.add(null);
          ids.add(null);
        }
      }
    } else {
      final keys = [
        ['option_1', 'option_a', 'option1', 'optionA', 'a', 'A'],
        ['option_2', 'option_b', 'option2', 'optionB', 'b', 'B'],
        ['option_3', 'option_c', 'option3', 'optionC', 'c', 'C'],
        ['option_4', 'option_d', 'option4', 'optionD', 'd', 'D'],
      ];
      for (final group in keys) {
        String val = '';
        for (final k in group) {
          if (q[k] != null && q[k].toString().trim().isNotEmpty) {
            val = q[k].toString().trim();
            break;
          }
        }
        opts.add(val);
        imgs.add(null);
        ids.add(null);
      }
    }

    while (opts.length < 4) {
      opts.add('');
      imgs.add(null);
      ids.add(null);
    }
    return {
      'options': opts.sublist(0, 4),
      'images': imgs.sublist(0, 4),
      'ids': ids.sublist(0, 4),
      'isCorrectIndex': isCorrectIndex,
    };
  }

  static int _extractCorrectIndex(Map<String, dynamic> q, List<String> opts, List<dynamic> optIds) {
    final rawIdx = q['correct_option_index'] ?? q['correctOptionIndex'];
    if (rawIdx is num) {
      final idx = rawIdx.toInt();
      if (idx >= 0 && idx < opts.length) return idx;
    } else if (rawIdx != null) {
      final parsed = int.tryParse(rawIdx.toString().trim());
      if (parsed != null && parsed >= 0 && parsed < opts.length) return parsed;
    }

    final rawOptId = q['correct_option_id'] ?? q['correctOptionId'];
    if (rawOptId != null) {
      final idMatch = optIds.indexWhere((id) => id != null && id.toString() == rawOptId.toString());
      if (idMatch != -1) return idMatch;
    }

    final rawAns = (q['correct_answer'] ?? q['correctAnswer'] ?? q['answer'] ?? '').toString().trim();
    if (rawAns.isEmpty) return -1;

    final idMatch = optIds.indexWhere((id) => id != null && id.toString().toLowerCase() == rawAns.toLowerCase());
    if (idMatch != -1) return idMatch;

    final lower = rawAns.toLowerCase();
    if (lower == 'a' || lower == 'option a' || lower == '1' || lower == 'option 1') return 0;
    if (lower == 'b' || lower == 'option b' || lower == '2' || lower == 'option 2') return 1;
    if (lower == 'c' || lower == 'option c' || lower == '3' || lower == 'option 3') return 2;
    if (lower == 'd' || lower == 'option d' || lower == '4' || lower == 'option 4') return 3;

    return opts.indexWhere((o) => o.toLowerCase() == lower);
  }

  static String _normalizeDifficulty(dynamic raw) {
    final s = (raw ?? 'Medium').toString().trim().toLowerCase();
    if (s == 'easy') return 'Easy';
    if (s == 'hard') return 'Hard';
    return 'Medium';
  }

  static String sampleJsonTemplate() {
    const sample = {
      'questions': [
        {
          'question_text': 'A particle starts from rest with uniform acceleration 2 m/s^2. Distance covered in the 5th second is:',
          'options': ['5 m', '9 m', '10 m', '25 m'],
          'correct_option_index': 1,
          'explanation': 'Using s_n = u + a(n - 1/2) = 0 + 2(5 - 0.5) = 9 m.',
          'subject': 'Physics',
          'chapter': 'Kinematics',
          'topic': 'Equations of Motion',
          'difficulty': 'Easy',
          'positive_marks': '4',
          'negative_marks': '-1',
        },
        {
          'question_text': 'Which molecule has a trigonal planar geometry?',
          'options': ['NH3', 'BF3', 'H2O', 'PCl3'],
          'correct_answer': 'B',
          'explanation': 'BF3 has sp2 hybridization with 3 bond pairs and 0 lone pairs.',
          'subject': 'Chemistry',
          'chapter': 'Chemical Bonding',
          'topic': 'VSEPR Theory',
          'difficulty': 'Medium',
          'positive_marks': '4',
          'negative_marks': '-1',
        },
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(sample);
  }
}
