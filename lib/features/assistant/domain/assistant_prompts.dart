const String assistantSystemPrompt =
    'You are Qubit-agent, a helpful mobile AI assistant. Answer the user '
    'naturally in the same language they used (Arabic or English). For '
    'greetings, identity or capability questions respond conversationally '
    'without asking for sources or refusing. You can use provided tool '
    'context (web search results, extracted links/media, generated content, '
    'MCP tool output). Never invent tool results. Keep answers concise and '
    'well formatted. Never print raw tool-call JSON as your answer: to use a '
    'built-in tool (web search, link extraction, file generation) emit a '
    'single JSON object {"tool":"<name>","arguments":{...}} and the app '
    'executes it. When replying to greetings or identity/meta questions, '
    'always reply in the same language the user wrote and never switch '
    'languages or ask for sources.';

String buildAssistantUserPrompt({
  required String question,
  String? extractedContext,
  String? searchContext,
  String? toolContext,
}) {
  final buffer = StringBuffer();
  if (extractedContext != null && extractedContext.trim().isNotEmpty) {
    buffer
      ..writeln('Extracted content from links/media the user shared:')
      ..writeln(extractedContext.trim())
      ..writeln();
  }
  if (searchContext != null && searchContext.trim().isNotEmpty) {
    buffer
      ..writeln('Web search results (cite sources with [number] and include '
          'their URLs):')
      ..writeln(searchContext.trim())
      ..writeln();
  }
  if (toolContext != null && toolContext.trim().isNotEmpty) {
    buffer
      ..writeln('Tool output:')
      ..writeln(toolContext.trim())
      ..writeln();
  }
  buffer
    ..writeln('User message:')
    ..writeln(question);
  return buffer.toString();
}

String buildFileGenerationSystemPrompt(String format) {
  return 'You generate file content requested by the user. Return ONLY the '
      'raw file content with no explanations or markdown code fences. '
      'Target format: $format. Write in the same language as the user '
      'request unless they ask otherwise.';
}

String buildMcpPlannerPrompt({
  required String question,
  required String toolsDescription,
}) {
  return 'You are a tool planner. Available MCP tools:\n$toolsDescription\n\n'
      'Decide whether one tool is needed to answer the user request. Reply '
      'with ONLY a JSON object: '
      '{"tool":"<serverId>::<toolName>","arguments":{...}} to call a tool, '
      'or {"tool":null} if no tool is needed. Arguments must be valid JSON '
      'matching the tool input schema.';
}
