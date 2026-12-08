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

// ── Live WebSocket Voice-to-Voice Manager (Exact Voice_AI match) ──
void startLiveVoiceSession({
  required String language,
  required String voice,
  required String name,
  String? baseUrl,
  required void Function(String state) onStateChange,
  required void Function(String text) onTranscript,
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
        if (baseUrl != null && baseUrl.isNotEmpty) 'baseUrl': baseUrl,
        'onStateChange': (dynamic state) {
          onStateChange(state.toString());
        },
        'onTranscript': (dynamic text) {
          onTranscript(text.toString());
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
