import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ai_toolkit/flutter_ai_toolkit.dart' as ai_toolkit;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:google_fonts/google_fonts.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const App());
}

class App extends StatefulWidget {
  static const title = 'AI ChatBot';
  static final themeMode = ValueNotifier(ThemeMode.light);

  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: App.themeMode,
    builder: (context, mode, child) => MaterialApp(
      title: App.title,
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: mode,
      home: ChatPage(),
      debugShowCheckedModeBanner: false,
    ),
  );
}

// Custom Gemini Provider Implementation
class CustomGeminiProvider extends ai_toolkit.LlmProvider {
  final GenerativeModel _model;
  final List<ai_toolkit.ChatMessage> _history = [];
  final List<VoidCallback> _listeners = [];

  CustomGeminiProvider({required GenerativeModel model}) : _model = model;

  @override
  List<ai_toolkit.ChatMessage> get history => _history;

  @override
  set history(Iterable<ai_toolkit.ChatMessage> value) {
    _history.clear();
    _history.addAll(value);
    _notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  void _notifyListeners() {
    for (final listener in _listeners) {
      listener();
    }
  }

  @override
  Stream<String> sendMessageStream(
    String message, {
    Iterable<ai_toolkit.Attachment> attachments = const [],
  }) async* {
    try {
      // Add user message to history
      _history.add(ai_toolkit.ChatMessage.user(message, attachments));
      _notifyListeners();

      // Convert history to Gemini format (excluding the current message)
      final chatHistory = _history
          .take(_history.length - 1)
          .where((msg) => msg.text != null)
          .map((msg) => Content.text(msg.text!))
          .toList();

      // Generate response stream
      final chat = _model.startChat(history: chatHistory);
      final response = chat.sendMessageStream(Content.text(message));

      String fullResponse = '';
      await for (final chunk in response) {
        if (chunk.text != null) {
          fullResponse += chunk.text!;
          yield fullResponse;
        }
      }

      // Add AI response to history
      if (fullResponse.isNotEmpty) {
        _history.add(ai_toolkit.ChatMessage.llm());
        _notifyListeners();
      }
    } catch (e) {
      final errorMessage = 'Error: ${e.toString()}';
      _history.add(ai_toolkit.ChatMessage.llm());
      _notifyListeners();
      yield errorMessage;
    }
  }

  @override
  Future<String> sendMessage(
    String message, {
    Iterable<ai_toolkit.Attachment> attachments = const [],
  }) async {
    String result = '';
    await for (final chunk in sendMessageStream(
      message,
      attachments: attachments,
    )) {
      result = chunk;
    }
    return result;
  }

  @override
  Stream<String> generateStream(
    String prompt, {
    Iterable<ai_toolkit.Attachment> attachments = const [],
  }) async* {
    yield* sendMessageStream(prompt, attachments: attachments);
  }

  // Clean up listeners when disposing
  void dispose() {
    _listeners.clear();
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with SingleTickerProviderStateMixin {
  late final _animationController = AnimationController(
    duration: const Duration(seconds: 1),
    vsync: this,
    lowerBound: 0.25,
    upperBound: 1.0,
  );

  final _halloweenMode = ValueNotifier(false);
  late final CustomGeminiProvider _provider;

  @override
  void initState() {
    super.initState();
    _resetAnimation();

    // Initialize the custom provider
    _provider = CustomGeminiProvider(
      model: GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: 'AIzaSyC8A92mltAkNNejhHPeLfcHHTuaVc9GWq0',
      ),
    );
  }

  void _resetAnimation() {
    _animationController.value = 1.0;
    _animationController.reverse();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _provider.dispose(); // Clean up the custom provider
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _halloweenMode,
      builder: (context, halloween, child) => Scaffold(
        appBar: AppBar(
          title: const Text(App.title),
          actions: [
            IconButton(
              onPressed: () => _clearHistory(),
              tooltip: 'Clear History',
              icon: const Icon(Icons.history),
            ),
            IconButton(
              onPressed: () =>
                  App.themeMode.value = App.themeMode.value == ThemeMode.light
                      ? ThemeMode.dark
                      : ThemeMode.light,
              tooltip: App.themeMode.value == ThemeMode.light
                  ? 'Dark Mode'
                  : 'Light Mode',
              icon: const Icon(Icons.brightness_4_outlined),
            ),
            IconButton(
              onPressed: () {
                _halloweenMode.value = !_halloweenMode.value;
                if (_halloweenMode.value) _resetAnimation();
              },
              tooltip: _halloweenMode.value ? 'Normal Mode' : 'Halloween Mode',
              icon: Text('🎃'),
            ),
          ],
        ),
        body: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) => Stack(
            children: [
              if (_halloweenMode.value)
                SizedBox(
                  height: double.infinity,
                  width: double.infinity,
                  child: Image.asset(
                    'assets/halloween.jpg',
                    fit: BoxFit.cover,
                    opacity: _animationController,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.orange.withValues(alpha:0.3),
                      child: Center(
                        child: Text('🎃', style: TextStyle(fontSize: 100)),
                      ),
                    ),
                  ),
                ),
              ai_toolkit.LlmChatView(
                provider: _provider,
                style: style,
                welcomeMessage: 'Hello and welcome to the Flutter AI Toolkit!',
                suggestions: [
                  'I\'m a Star Wars fan. What should I wear for Halloween?',
                  'I\'m allergic to peanuts. What candy should I avoid at '
                      'Halloween?',
                  'What\'s the difference between a pumpkin and a squash?',
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _clearHistory() {
    _provider.history = [];
    _resetAnimation();
  }

  ai_toolkit.LlmChatViewStyle get style {
    if (!_halloweenMode.value) {
      return App.themeMode.value == ThemeMode.dark
          ? ai_toolkit.LlmChatViewStyle.defaultStyle()
          : ai_toolkit.LlmChatViewStyle.defaultStyle();
    }

    // Halloween mode
    final TextStyle halloweenTextStyle = GoogleFonts.hennyPenny(
      color: Colors.white,
      fontSize: 24,
    );

    final TextStyle halloweenMenuItemTextStyle = GoogleFonts.hennyPenny(
      color: Colors.white,
      fontSize: 24,
    );

    final halloweenActionButtonStyle = ai_toolkit.ActionButtonStyle(
      textStyle: halloweenTextStyle,
      iconColor: Colors.black,
      iconDecoration: BoxDecoration(
        color: Colors.orange,
        borderRadius: BorderRadius.circular(8),
      ),
    );

    final halloweenMenuItemStyle = ai_toolkit.ActionButtonStyle(
      textStyle: halloweenMenuItemTextStyle,
      iconColor: Colors.white,
    );

    final halloweenMenuButtonStyle = ai_toolkit.ActionButtonStyle(
      textStyle: halloweenTextStyle,
      iconColor: Colors.orange,
      iconDecoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange),
      ),
    );

    return ai_toolkit.LlmChatViewStyle(
      backgroundColor: Colors.transparent,
      menuColor: Colors.grey.shade600,
      progressIndicatorColor: Colors.purple,
      suggestionStyle: ai_toolkit.SuggestionStyle(
        textStyle: halloweenTextStyle.copyWith(color: Colors.black),
        decoration: BoxDecoration(
          color: Colors.yellow,
          border: Border.all(color: Colors.orange),
        ),
      ),
      chatInputStyle: ai_toolkit.ChatInputStyle(
        backgroundColor: _animationController.isAnimating
            ? Colors.transparent
            : Colors.black,
        decoration: BoxDecoration(
          color: Colors.yellow,
          border: Border.all(color: Colors.orange),
        ),
        textStyle: halloweenTextStyle.copyWith(color: Colors.black),
        hintText: 'good evening...',
        hintStyle: halloweenTextStyle.copyWith(
          color: Colors.orange.withAlpha(128),
        ),
      ),
      userMessageStyle: ai_toolkit.UserMessageStyle(
        textStyle: halloweenTextStyle.copyWith(color: Colors.black),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Colors.grey.shade300, Colors.grey.shade400],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withAlpha(128),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
      llmMessageStyle: ai_toolkit.LlmMessageStyle(
        icon: Icons.sentiment_very_satisfied,
        iconColor: Colors.black,
        iconDecoration: BoxDecoration(
          color: Colors.orange,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(8),
            bottomLeft: Radius.circular(8),
            topRight: Radius.zero,
            bottomRight: Radius.circular(8),
          ),
          border: Border.all(color: Colors.black),
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.deepOrange.shade900,
              Colors.orange.shade800,
              Colors.purple.shade900,
            ],
          ),
          borderRadius: BorderRadius.only(
            topLeft: Radius.zero,
            bottomLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(76),
              blurRadius: 8,
              offset: Offset(2, 2),
            ),
          ],
        ),
        markdownStyle: MarkdownStyleSheet(
          p: halloweenTextStyle,
          listBullet: halloweenTextStyle,
        ),
      ),
      recordButtonStyle: halloweenActionButtonStyle,
      stopButtonStyle: halloweenActionButtonStyle,
      submitButtonStyle: halloweenActionButtonStyle,
      addButtonStyle: halloweenActionButtonStyle,
      attachFileButtonStyle: halloweenMenuItemStyle,
      cameraButtonStyle: halloweenMenuItemStyle,
      closeButtonStyle: halloweenActionButtonStyle,
      cancelButtonStyle: halloweenActionButtonStyle,
      closeMenuButtonStyle: halloweenActionButtonStyle,
      copyButtonStyle: halloweenMenuButtonStyle,
      editButtonStyle: halloweenMenuButtonStyle,
      galleryButtonStyle: halloweenMenuItemStyle,
      actionButtonBarDecoration: BoxDecoration(
        color: Colors.orange,
        borderRadius: BorderRadius.circular(8),
      ),
      fileAttachmentStyle: ai_toolkit.FileAttachmentStyle(
        decoration: BoxDecoration(color: Colors.black),
        iconDecoration: BoxDecoration(
          color: Colors.orange,
          borderRadius: BorderRadius.circular(8),
        ),
        filenameStyle: halloweenTextStyle,
        filetypeStyle: halloweenTextStyle.copyWith(
          color: Colors.green,
          fontSize: 18,
        ),
      ),
    );
  }
}
