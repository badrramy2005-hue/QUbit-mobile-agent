import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/utils/tool_call_parser.dart';

void main() {
  test('extracts standalone tool call and strips it from prose', () {
    const text =
        'Sure, generating the file now.\n'
        '{"tool":"generate_pdf_file","arguments":{"title":"Cells","pages":2}}\n'
        'Done.';
    final calls = extractToolCalls(text);
    expect(calls, hasLength(1));
    expect(calls.single.name, 'generate_pdf_file');
    expect(calls.single.arguments['title'], 'Cells');
    expect(calls.single.arguments['pages'], 2);
    final clean = stripToolCalls(text);
    expect(clean, contains('Sure, generating the file now.'));
    expect(clean, contains('Done.'));
    expect(clean, isNot(contains('generate_pdf_file')));
  });

  test('parses OpenAI-style tool_calls arrays and string arguments', () {
    const text =
        'Let me search. '
        '{"tool_calls":[{"id":"c1","function":{"name":"web-search",'
        '"arguments":"{\\"query\\":\\"flutter glass ui\\"}"}}]}';
    final calls = extractToolCalls(text);
    expect(calls, hasLength(1));
    expect(calls.single.name, 'web-search');
    expect(calls.single.arguments['query'], 'flutter glass ui');
    expect(stripToolCalls(text), 'Let me search.');
  });

  test('leaves ordinary JSON prose alone', () {
    const text = 'Here is data: {"name":"cell","count":3}';
    expect(extractToolCalls(text), isEmpty);
    expect(stripToolCalls(text), contains('{"name":"cell","count":3}'));
  });

  test('hides unfinished streaming tool JSON but keeps prose', () {
    const partial =
        'Working on it.\n{"tool":"generate_pdf_file","arguments":{"tit';
    expect(displayTextForStreaming(partial), 'Working on it.');
    expect(
      displayTextForStreaming(
        'Working on it.\n{"tool":"generate_pdf_file","arguments":{"title":"A"}}',
      ),
      'Working on it.',
    );
  });

  test('strips fenced tool-call-only blocks', () {
    const text = '```json\n{"tool":"generate_pdf_file","arguments":{"title":"A"}}\n```';
    expect(stripToolCalls(text), isEmpty);
  });
}
