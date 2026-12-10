// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:js' as js;

void initWebAudioContext() {
  try {
    final v = js.context['voiceAiAudio'];
    if (v != null) {
      v.callMethod('initContext');
    }
  } catch (e) {
    // ignore
  }
}

void stopWebAudio() {
  try {
    final v = js.context['voiceAiAudio'];
    if (v != null) {
      v.callMethod('stop');
    }
  } catch (e) {
    // ignore
  }
}

bool playWebAudioBase64(String base64Data, void Function() onEnded) {
  try {
    final v = js.context['voiceAiAudio'];
    if (v != null) {
      final res = v.callMethod(
        'playBase64Mp3',
        [base64Data, onEnded],
      );
      return res == true;
    }
    return false;
  } catch (e) {
    return false;
  }
}

bool speakWebAudioText(String text, String lang, void Function() onEnded) {
  try {
    final v = js.context['voiceAiAudio'];
    if (v != null) {
      final res = v.callMethod(
        'speakText',
        [text, lang, onEnded],
      );
      return res == true;
    }
    return false;
  } catch (e) {
    return false;
  }
}

// ── Real-Time Gemini Live WebSocket Voice-to-Voice Manager ──
void startLiveVoiceSession({
  required String language,
  required String voice,
  required String name,
  String? userId,
  String? token,
  int? studentClass,
  String? board,
  String? school,
  String? stream,
  String? subjects,
  double? previousClassPercentage,
  String? weakSubjects,
  String? strongSubjects,
  String mode = 'mentor',
  String? subject,
  String? topic,
  String? baseUrl,
  required void Function(String state) onStateChange,
  required void Function(String text) onTranscript,
  void Function(String text)? onUserTranscript,
  void Function()? onTurnComplete,
  void Function(String text)? onStatusHint,
  required void Function(double level) onAudioLevel,
  required void Function(String error) onError,
  required void Function(String detailsJson) onDetailsUpdated,
}) {
  try {
    final session = js.context['liveVoiceSession'];
    if (session != null) {
      final options = js.JsObject.jsify({
        'language': language,
        'voice': voice,
        'name': name,
        'mode': mode,
        if (userId != null && userId.isNotEmpty) 'userId': userId,
        if (token != null && token.isNotEmpty) 'token': token,
        if (studentClass != null) 'studentClass': studentClass,
        if (board != null && board.isNotEmpty) 'board': board,
        if (school != null && school.isNotEmpty) 'school': school,
        if (stream != null && stream.isNotEmpty) 'stream': stream,
        if (subjects != null && subjects.isNotEmpty) 'subjects': subjects,
        if (previousClassPercentage != null)
          'previousClassPercentage': previousClassPercentage,
        if (weakSubjects != null && weakSubjects.isNotEmpty)
          'weakSubjects': weakSubjects,
        if (strongSubjects != null && strongSubjects.isNotEmpty)
          'strongSubjects': strongSubjects,
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (topic != null && topic.isNotEmpty) 'topic': topic,
        if (baseUrl != null && baseUrl.isNotEmpty) 'baseUrl': baseUrl,
        'onStateChange': (dynamic state) {
          onStateChange(state.toString());
        },
        'onTranscript': (dynamic text) {
          onTranscript(text.toString());
        },
        'onUserTranscript': (dynamic text) {
          onUserTranscript?.call(text.toString());
        },
        'onTurnComplete': () {
          onTurnComplete?.call();
        },
        'onStatusHint': (dynamic text) {
          onStatusHint?.call(text.toString());
        },
        'onAudioLevel': (dynamic lvl) {
          if (lvl is num) {
            onAudioLevel(lvl.toDouble());
          }
        },
        'onError': (dynamic err) {
          onError(err.toString());
        },
        'onDetailsUpdated': (dynamic det) {
          onDetailsUpdated(det.toString());
        },
      });

      session.callMethod('start', [options]);
    }
  } catch (e) {
    onError(e.toString());
  }
}

void interruptLiveVoiceSession() {
  try {
    final session = js.context['liveVoiceSession'];
    if (session != null) {
      session.callMethod('interruptPlayback');
    }
  } catch (e) {
    // ignore
  }
}

void stopLiveVoiceSession() {
  try {
    final session = js.context['liveVoiceSession'];
    if (session != null) {
      session.callMethod('stop');
    }
  } catch (e) {
    // ignore
  }
}

void sendLiveTextPrompt(String text) {
  try {
    final session = js.context['liveVoiceSession'];
    if (session != null) {
      session.callMethod('sendTextPrompt', [text]);
    }
  } catch (e) {
    // ignore
  }
}
