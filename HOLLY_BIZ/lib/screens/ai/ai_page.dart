import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/ai_service.dart';
import '../../shared/common_ui.dart';

typedef _Message = ({String role, String text, List<String> sources});

class AiInsightsPage extends StatefulWidget {
  const AiInsightsPage({super.key, required this.eventIds});
  final List<String> eventIds;
  @override
  State<AiInsightsPage> createState() => _AiInsightsPageState();
}

class _AiInsightsPageState extends State<AiInsightsPage> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final messages = <_Message>[];
  String? pendingMessage;
  String? error;
  bool isSending = false;

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> send([String? question]) async {
    final text = (question ?? input.text).trim();
    if (isSending || text.isEmpty) return;
    if (text.length > 2000) {
      setState(() => error = 'Keep your question within 2000 characters.');
      return;
    }
    final history = messages
        .skip(messages.length > 20 ? messages.length - 20 : 0)
        .map((item) => {'role': item.role, 'text': item.text})
        .toList();
    setState(() {
      pendingMessage = text;
      isSending = true;
      error = null;
      input.clear();
    });
    scrollToLatest();
    try {
      final result = await context.read<AiService>().chat(
        text,
        history: history,
        eventIds: widget.eventIds,
      );
      if (!mounted) return;
      setState(() {
        messages.add((role: 'user', text: text, sources: const []));
        messages.add((
          role: 'assistant',
          text: result.summary,
          sources: result.sources,
        ));
        pendingMessage = null;
      });
    } catch (exception) {
      if (mounted) {
        setState(
          () => error = exception.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSending = false);
        scrollToLatest();
      }
    }
  }

  Widget bubble(_Message message) => Align(
    alignment: message.role == 'user'
        ? Alignment.centerRight
        : Alignment.centerLeft,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 640),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: message.role == 'user'
            ? const Color(0xFFDCECE3)
            : const Color(0xFFF0F2EF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message.role == 'user' ? 'You' : 'HOLLYBIZ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SelectableText(message.text),
          if (message.role == 'assistant') ...[
            const SizedBox(height: 8),
            Text(
              message.sources.isEmpty
                  ? 'General answer · no records queried'
                  : 'Sources: ${message.sources.join(', ')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SecondaryAppBar(title: 'AI insights'),
    bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
    body: SafeArea(
      child: Column(
        children: [
          if (MediaQuery.viewInsetsOf(context).bottom == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ask about your business',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'New chat',
                    icon: const Icon(Icons.add_comment_outlined),
                    onPressed: isSending
                        ? null
                        : () => setState(() {
                            messages.clear();
                            pendingMessage = null;
                            error = null;
                            input.clear();
                          }),
                  ),
                ],
              ),
            ),
          Expanded(
            child: messages.isEmpty && pendingMessage == null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const Text(
                        'Ask about sales, finances, product recipes, stock and expiry dates. Answers use the records your account can read.',
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final question in const [
                            'What events do we have?',
                            'Which event made the most profit?',
                            'Show the operating expenses.',
                            'Which ingredients are low in stock?',
                            'Which stock batches expire in the next 3 days?',
                            'What ingredients does each product use?',
                          ])
                            ActionChip(
                              label: Text(question),
                              onPressed: () => send(question),
                            ),
                        ],
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount:
                        messages.length +
                        (pendingMessage != null ? 1 : 0) +
                        (isSending ? 1 : 0) +
                        (error != null ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index < messages.length) {
                        return bubble(messages[index]);
                      }
                      if (index == messages.length && pendingMessage != null) {
                        return bubble((
                          role: 'user',
                          text: pendingMessage!,
                          sources: const [],
                        ));
                      }
                      if (error != null) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => send(pendingMessage),
                              child: const Text('Retry'),
                            ),
                          ],
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Semantics(
                          liveRegion: true,
                          child: const Text('Thinking…'),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    enabled: !isSending,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(
                      labelText: 'Your question',
                      hintText: 'Ask about your business…',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder(
                  valueListenable: input,
                  builder: (context, value, child) => IconButton.filled(
                    tooltip: 'Send message',
                    icon: const Icon(Icons.send),
                    onPressed: isSending || value.text.trim().isEmpty
                        ? null
                        : () => send(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
