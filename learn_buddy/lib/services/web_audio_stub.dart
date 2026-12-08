void initWebAudioContext() {}
void stopWebAudio() {}
bool playWebAudioBase64(String base64Data, void Function() onEnded) => false;
bool speakWebAudioText(String text, String lang, void Function() onEnded) => false;

// Live WebSocket Voice-to-Voice methods (Voice_AI)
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
}) {}

void stopLiveVoiceSession() {}
void sendLiveTextPrompt(String text) {}
