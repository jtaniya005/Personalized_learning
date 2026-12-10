void initWebAudioContext() {}
void stopWebAudio() {}
bool playWebAudioBase64(String base64Data, void Function() onEnded) => false;
bool speakWebAudioText(String text, String lang, void Function() onEnded) => false;

// Live WebSocket Voice-to-Voice stub for non-web targets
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
}) {}

void interruptLiveVoiceSession() {}
void stopLiveVoiceSession() {}
void sendLiveTextPrompt(String text) {}
