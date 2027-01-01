class RetrievedChunk {
  const RetrievedChunk({
    required this.chunkId,
    required this.sourceId,
    required this.sourceTitle,
    required this.locatorLabel,
    required this.rawContent,
  });

  final String chunkId;
  final String sourceId;
  final String sourceTitle;
  final String locatorLabel;
  final String rawContent;
}

class GroundingSource {
  const GroundingSource({required this.marker, required this.chunk});

  final int marker;
  final RetrievedChunk chunk;
}

class GroundedPrompt {
  const GroundedPrompt({
    required this.system,
    required this.user,
    required this.sources,
  });

  final String system;
  final String user;
  final List<GroundingSource> sources;
}

class GroundedCitation {
  const GroundedCitation({
    required this.marker,
    required this.chunkId,
    required this.sourceId,
    required this.quoteSnippet,
  });

  final int marker;
  final String chunkId;
  final String sourceId;
  final String quoteSnippet;
}

class ParsedGroundedAnswer {
  const ParsedGroundedAnswer({
    required this.text,
    required this.citations,
    required this.unresolvedMarkers,
  });

  final String text;
  final List<GroundedCitation> citations;
  final List<int> unresolvedMarkers;
}

const int defaultTopK = 6;
const int quoteSnippetMaxChars = 200;

final RegExp _citationMarker = RegExp(r'\[(\d+)\]');

GroundedPrompt buildGroundedPrompt({
  required String question,
  required List<RetrievedChunk> chunks,
  int topK = defaultTopK,
}) {
  final selected = chunks.take(topK).toList();
  final sources = [
    for (var i = 0; i < selected.length; i++)
      GroundingSource(marker: i + 1, chunk: selected[i]),
  ];

  final system = StringBuffer()
    ..writeln(
      'Answer using ONLY the numbered sources below. '
      'Cite each claim with its source marker, like [1]. '
      'If the sources do not contain the answer, say so. Do not invent markers.',
    );

  final context = StringBuffer();
  for (final source in sources) {
    context.writeln(
      '[${source.marker}] ${source.chunk.sourceTitle}, '
      '${source.chunk.locatorLabel} (id: ${source.chunk.chunkId})',
    );
    context.writeln(source.chunk.rawContent);
    context.writeln();
  }

  return GroundedPrompt(
    system: system.toString(),
    user: 'Sources:\n$context\nQuestion: $question',
    sources: sources,
  );
}

ParsedGroundedAnswer parseGroundedAnswer({
  required String response,
  required List<GroundingSource> sources,
}) {
  final byMarker = {for (final s in sources) s.marker: s.chunk};
  final citations = <GroundedCitation>[];
  final seen = <int>{};
  final unresolved = <int>[];

  for (final match in _citationMarker.allMatches(response)) {
    final marker = int.parse(match.group(1)!);
    final chunk = byMarker[marker];
    if (chunk == null) {
      if (!unresolved.contains(marker)) unresolved.add(marker);
      continue;
    }
    if (seen.add(marker)) {
      final content = chunk.rawContent;
      citations.add(
        GroundedCitation(
          marker: marker,
          chunkId: chunk.chunkId,
          sourceId: chunk.sourceId,
          quoteSnippet: content.length <= quoteSnippetMaxChars
              ? content
              : content.substring(0, quoteSnippetMaxChars),
        ),
      );
    }
  }

  return ParsedGroundedAnswer(
    text: response,
    citations: citations,
    unresolvedMarkers: unresolved,
  );
}
