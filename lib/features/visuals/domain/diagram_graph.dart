import 'dart:math' as math;
import 'dart:ui';

const int maxDiagramNodes = 40;
const int maxDiagramEdges = 80;
const int maxDiagramLabelChars = 120;
const double diagramCanvasWidth = 1000;
const double diagramCanvasHeight = 650;

enum DiagramDirection { topDown, leftRight }

enum DiagramShape { box, rounded, stadium, diamond }

class DiagramNode {
  const DiagramNode({
    required this.id,
    required this.label,
    required this.shape,
  });

  final String id;
  final String label;
  final DiagramShape shape;
}

class DiagramEdge {
  const DiagramEdge({
    required this.from,
    required this.to,
    this.label,
    this.dashed = false,
  });

  final String from;
  final String to;
  final String? label;
  final bool dashed;
}

class DiagramGraph {
  const DiagramGraph({
    required this.title,
    required this.direction,
    required this.nodes,
    required this.edges,
  });

  final String title;
  final DiagramDirection direction;
  final List<DiagramNode> nodes;
  final List<DiagramEdge> edges;

  Map<String, dynamic> toJson() => {
    'title': title,
    'direction': direction == DiagramDirection.leftRight ? 'LR' : 'TD',
    'nodes': nodes
        .map(
          (n) => {
            'id': n.id,
            'label': n.label,
            'shape': n.shape.name,
          },
        )
        .toList(),
    'edges': edges
        .map(
          (e) => {
            'from': e.from,
            'to': e.to,
            if (e.label != null) 'label': e.label,
            if (e.dashed) 'dashed': true,
          },
        )
        .toList(),
  };

  factory DiagramGraph.fromJson(Map<String, dynamic> json) {
    final rawNodes = json['nodes'];
    final rawEdges = json['edges'];
    if (rawNodes is! List || rawNodes.isEmpty || rawEdges is! List) {
      throw const FormatException('invalid_diagram');
    }
    final nodes = <DiagramNode>[];
    for (final raw in rawNodes) {
      if (nodes.length >= maxDiagramNodes) break;
      if (raw is! Map) throw const FormatException('invalid_diagram_node');
      final map = Map<String, dynamic>.from(raw);
      final id = map['id'];
      final label = map['label'];
      if (id is! String || id.trim().isEmpty || label is! String) {
        throw const FormatException('invalid_diagram_node');
      }
      final shape = DiagramShape.values.firstWhere(
        (s) => s.name == map['shape'],
        orElse: () => DiagramShape.rounded,
      );
      nodes.add(
        DiagramNode(
          id: id.trim(),
          label: _truncateLabel(label.trim()),
          shape: shape,
        ),
      );
    }
    if (nodes.isEmpty) throw const FormatException('invalid_diagram');
    final edges = <DiagramEdge>[];
    for (final raw in rawEdges) {
      if (edges.length >= maxDiagramEdges) break;
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final from = map['from'];
      final to = map['to'];
      if (from is! String || to is! String) continue;
      final label = map['label'];
      edges.add(
        DiagramEdge(
          from: from,
          to: to,
          label: label is String && label.trim().isNotEmpty
              ? _truncateLabel(label.trim())
              : null,
          dashed: map['dashed'] == true,
        ),
      );
    }
    return DiagramGraph(
      title: json['title'] is String ? json['title'] as String : 'Diagram',
      direction: json['direction'] == 'LR'
          ? DiagramDirection.leftRight
          : DiagramDirection.topDown,
      nodes: nodes,
      edges: edges,
    );
  }
}

String _truncateLabel(String text) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.length <= maxDiagramLabelChars) return clean;
  return '${clean.substring(0, maxDiagramLabelChars - 1)}…';
}

String? _extractMermaidSource(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final fence = RegExp(
    r'```(?:mermaid)?\s*([\s\S]*?)```',
    caseSensitive: false,
  ).allMatches(trimmed);
  for (final match in fence) {
    final content = match.group(1)?.trim() ?? '';
    if (RegExp(
      r'^(?:flowchart|graph)\b',
      caseSensitive: false,
    ).hasMatch(content)) {
      return content;
    }
  }
  final header = RegExp(
    r'^[ \t]*(?:flowchart|graph)\b.*$',
    caseSensitive: false,
    multiLine: true,
  ).firstMatch(trimmed);
  if (header == null) return null;
  var content = trimmed.substring(header.start).trim();
  final closing = content.indexOf('```');
  if (closing >= 0) content = content.substring(0, closing).trim();
  return content;
}

class _NodeToken {
  const _NodeToken({
    required this.id,
    required this.label,
    required this.shape,
    required this.end,
  });

  final String id;
  final String label;
  final DiagramShape shape;
  final int end;
}

class _EdgeToken {
  const _EdgeToken({required this.label, required this.dashed, required this.end});

  final String? label;
  final bool dashed;
  final int end;
}

int _skipWhitespace(String input, int pos) {
  while (pos < input.length && RegExp(r'\s').hasMatch(input[pos])) {
    pos++;
  }
  return pos;
}

String _cleanLabel(String raw) {
  var text = raw.trim();
  if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
    text = text.substring(1, text.length - 1);
  }
  if (text.length >= 2 && text.startsWith("'") && text.endsWith("'")) {
    text = text.substring(1, text.length - 1);
  }
  text = text
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('#quot;', '"')
      .replaceAll('#35;', '#');
  return _truncateLabel(text);
}

_NodeToken? _parseNodeToken(String input, int start) {
  var pos = _skipWhitespace(input, start);
  final idMatch = RegExp(
    r'[A-Za-z0-9_\u0600-\u06FF][A-Za-z0-9_\u0600-\u06FF-]*',
  ).matchAsPrefix(input, pos);
  if (idMatch == null) return null;
  final id = idMatch.group(0)!;
  pos = idMatch.end;
  pos = _skipWhitespace(input, pos);
  var shape = DiagramShape.rounded;
  String? rawLabel;
  String? open;
  String? close;
  if (input.startsWith('((', pos)) {
    open = '((';
    close = '))';
    shape = DiagramShape.stadium;
  } else if (input.startsWith('([', pos)) {
    open = '([';
    close = '])';
    shape = DiagramShape.stadium;
  } else if (input.startsWith('[[', pos)) {
    open = '[[';
    close = ']]';
    shape = DiagramShape.box;
  } else if (input.startsWith('[', pos)) {
    open = '[';
    close = ']';
    shape = DiagramShape.box;
  } else if (input.startsWith('{{', pos)) {
    open = '{{';
    close = '}}';
    shape = DiagramShape.diamond;
  } else if (input.startsWith('{', pos)) {
    open = '{';
    close = '}';
    shape = DiagramShape.diamond;
  } else if (input.startsWith('(', pos)) {
    open = '(';
    close = ')';
    shape = DiagramShape.rounded;
  } else if (input.startsWith('>', pos)) {
    open = '>';
    close = ']';
    shape = DiagramShape.box;
  }
  if (open != null && close != null) {
    final contentStart = pos + open.length;
    final end = input.indexOf(close, contentStart);
    if (end < 0) return null;
    rawLabel = input.substring(contentStart, end);
    pos = end + close.length;
  }
  // Optional class suffix `:::className`.
  if (input.startsWith(':::', pos)) {
    final suffix = RegExp(
      r':::[A-Za-z0-9_-]+',
    ).matchAsPrefix(input, pos);
    if (suffix != null) pos = suffix.end;
  }
  final label = rawLabel == null ? id : _cleanLabel(rawLabel);
  return _NodeToken(
    id: id,
    label: label.isEmpty ? id : label,
    shape: shape,
    end: pos,
  );
}

_EdgeToken? _parseEdgeToken(String input, int start) {
  final slice = input.substring(start);
  // `A -- label --> B`
  var match = RegExp(
    r'^--\s+([^->\n]+?)\s+-->\s*',
  ).firstMatch(slice);
  if (match != null) {
    return _EdgeToken(
      label: _cleanOptionalLabel(match.group(1)),
      dashed: false,
      end: start + match.end,
    );
  }
  // `A == label ==> B`
  match = RegExp(r'^==\s+([^=>\n]+?)\s+==>\s*').firstMatch(slice);
  if (match != null) {
    return _EdgeToken(
      label: _cleanOptionalLabel(match.group(1)),
      dashed: false,
      end: start + match.end,
    );
  }
  // `A -. label .-> B`
  match = RegExp(r'^-\.\s+([^.\n]+?)\s+\.->\s*').firstMatch(slice);
  if (match != null) {
    return _EdgeToken(
      label: _cleanOptionalLabel(match.group(1)),
      dashed: true,
      end: start + match.end,
    );
  }
  match = RegExp(
    r'^(-->|---|==>|-\.->|-\.-|~~~|<-->)\s*(?:\|([^|]*)\|)?\s*',
  ).firstMatch(slice);
  if (match == null) return null;
  final op = match.group(1)!;
  return _EdgeToken(
    label: _cleanOptionalLabel(match.group(2)),
    dashed: op.startsWith('-.' ) || op == '-.-',
    end: start + match.end,
  );
}

String? _cleanOptionalLabel(String? raw) {
  if (raw == null) return null;
  final cleaned = _cleanLabel(raw);
  return cleaned.isEmpty ? null : cleaned;
}

bool _parseStatement(
  String statement,
  Map<String, DiagramNode> nodes,
  List<DiagramEdge> edges,
) {
  var pos = 0;
  final first = _parseNodeToken(statement, pos);
  if (first == null) return false;
  pos = first.end;
  final firstNode = _ensureNode(nodes, first);
  if (firstNode == null) return false;
  var current = firstNode;
  var sawEdge = false;
  while (true) {
    pos = _skipWhitespace(statement, pos);
    if (pos >= statement.length) break;
    if (statement.startsWith(':::', pos)) {
      final suffix = RegExp(r':::[A-Za-z0-9_-]+').matchAsPrefix(
        statement,
        pos,
      );
      if (suffix == null) return false;
      pos = suffix.end;
      continue;
    }
    final edge = _parseEdgeToken(statement, pos);
    if (edge == null) return false;
    final next = _parseNodeToken(statement, edge.end);
    if (next == null) return false;
    final target = _ensureNode(nodes, next);
    if (target == null) break;
    if (edges.length < maxDiagramEdges) {
      edges.add(
        DiagramEdge(
          from: current.id,
          to: target.id,
          label: edge.label,
          dashed: edge.dashed,
        ),
      );
    }
    current = target;
    pos = next.end;
    sawEdge = true;
  }
  return sawEdge || first.label != first.id || first.shape != DiagramShape.rounded;
}

DiagramNode? _ensureNode(Map<String, DiagramNode> nodes, _NodeToken token) {
  final existing = nodes[token.id];
  if (existing != null) return existing;
  if (nodes.length >= maxDiagramNodes) {
    return null;
  }
  final node = DiagramNode(
    id: token.id,
    label: token.label,
    shape: token.shape,
  );
  nodes[token.id] = node;
  return node;
}

/// Returns the Mermaid source block contained in a model response, if any.
String? extractMermaidCode(String raw) => _extractMermaidSource(raw);

/// Parses a Mermaid flowchart definition into a bounded, renderable graph.
/// Supports `flowchart`/`graph` headers, common node shapes, chained edges,
/// edge labels and dashed arrows. Unknown directives are ignored.
DiagramGraph parseMermaidDiagram(
  String raw, {
  String fallbackTitle = 'Diagram',
}) {
  final source = _extractMermaidSource(raw);
  if (source == null) throw const FormatException('invalid_mermaid');
  final nodes = <String, DiagramNode>{};
  final edges = <DiagramEdge>[];
  var direction = DiagramDirection.topDown;
  var title = fallbackTitle;
  var headerSeen = false;

  for (final rawLine in source.split(RegExp(r'\r?\n'))) {
    var line = rawLine.trim();
    if (line.isEmpty || line.startsWith('%%')) continue;
    if (line.startsWith('%%{')) continue;
    line = line.replaceAll(RegExp(r'%%.*$'), '').trim();
    if (line.isEmpty) continue;
    for (final rawStatement in line.split(';')) {
      final statement = rawStatement.trim();
      if (statement.isEmpty) continue;
      if (!headerSeen) {
        final header = RegExp(
          r'^(?:flowchart|graph)(?:\s+(TD|TB|BT|RL|LR))?\b',
          caseSensitive: false,
        ).firstMatch(statement);
        if (header != null) {
          headerSeen = true;
          final dir = (header.group(1) ?? 'TD').toUpperCase();
          direction = (dir == 'LR' || dir == 'RL')
              ? DiagramDirection.leftRight
              : DiagramDirection.topDown;
          final rest = statement.substring(header.end).trim();
          if (rest.isEmpty) continue;
          _parseStatement(rest, nodes, edges);
          continue;
        }
      }
      if (RegExp(
        r'^(?:classDef|class|style|linkStyle|click|direction)\b',
        caseSensitive: false,
      ).hasMatch(statement)) {
        continue;
      }
      if (statement == 'end' ||
          RegExp(r'^subgraph\b', caseSensitive: false).hasMatch(statement)) {
        continue;
      }
      if (RegExp(r'^title\s+', caseSensitive: false).hasMatch(statement)) {
        final value = statement.substring(6).trim();
        if (value.isNotEmpty) title = _cleanLabel(value);
        continue;
      }
      _parseStatement(statement, nodes, edges);
    }
  }
  if (nodes.isEmpty) throw const FormatException('invalid_mermaid');
  return DiagramGraph(
    title: title,
    direction: direction,
    nodes: nodes.values.toList(),
    edges: edges,
  );
}

List<String> wrapDiagramLabel(String label, {int maxChars = 22}) {
  return _wrapLabel(label, maxChars);
}

List<String> _wrapLabel(String label, int maxChars) {
  final clean = label.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return const [''];
  final words = clean.split(' ');
  final lines = <String>[];
  var current = StringBuffer();
  for (final word in words) {
    if (word.length > maxChars) {
      if (current.isNotEmpty) {
        lines.add(current.toString());
        current = StringBuffer();
      }
      for (var i = 0; i < word.length; i += maxChars) {
        final end = math.min(i + maxChars, word.length);
        final piece = word.substring(i, end);
        if (end < word.length) {
          lines.add(piece);
        } else {
          current.write(piece);
        }
      }
      continue;
    }
    final candidate = current.isEmpty ? word : '${current.toString()} $word';
    if (candidate.length <= maxChars) {
      current = StringBuffer(candidate);
    } else {
      lines.add(current.toString());
      current = StringBuffer(word);
    }
  }
  if (current.isNotEmpty) lines.add(current.toString());
  if (lines.isEmpty) lines.add(clean);
  return lines;
}

class DiagramLayoutNode {
  const DiagramLayoutNode({
    required this.node,
    required this.rect,
    required this.lines,
  });

  final DiagramNode node;
  final Rect rect;
  final List<String> lines;
}

class DiagramLayoutEdge {
  const DiagramLayoutEdge({
    required this.edge,
    required this.from,
    required this.to,
    required this.labelPosition,
  });

  final DiagramEdge edge;
  final Offset from;
  final Offset to;
  final Offset labelPosition;
}

class DiagramLayout {
  const DiagramLayout({
    required this.nodes,
    required this.edges,
    required this.width,
    required this.height,
  });

  final List<DiagramLayoutNode> nodes;
  final List<DiagramLayoutEdge> edges;
  final double width;
  final double height;
}

Offset _boundaryPoint(Rect rect, Offset target) {
  final center = rect.center;
  final dx = target.dx - center.dx;
  final dy = target.dy - center.dy;
  if (dx == 0 && dy == 0) return center;
  if (dx.abs() > dy.abs()) {
    final x = dx > 0 ? rect.right : rect.left;
    final t = (x - center.dx) / dx;
    final y = (rect.center.dy + dy * t).clamp(rect.top, rect.bottom);
    return Offset(x, y.toDouble());
  }
  final y = dy > 0 ? rect.bottom : rect.top;
  final t = (y - center.dy) / dy;
  final x = (rect.center.dx + dx * t).clamp(rect.left, rect.right);
  return Offset(x.toDouble(), y);
}

DiagramLayout computeDiagramLayout(
  DiagramGraph graph, {
  double width = diagramCanvasWidth,
  double height = diagramCanvasHeight,
}) {
  const nodeWidth = 190.0;
  const nodeHeight = 64.0;
  const padding = 48.0;
  final outgoing = <String, List<String>>{};
  final incoming = <String, int>{};
  for (final node in graph.nodes) {
    outgoing[node.id] = [];
    incoming[node.id] = 0;
  }
  for (final edge in graph.edges) {
    if (!outgoing.containsKey(edge.from) || !outgoing.containsKey(edge.to)) {
      continue;
    }
    outgoing[edge.from]!.add(edge.to);
    incoming[edge.to] = (incoming[edge.to] ?? 0) + 1;
  }
  final layers = <String, int>{};
  final visiting = <String>{};
  final maxDepth = graph.nodes.length + 2;
  void visit(String id, int depth) {
    if (depth > maxDepth) return;
    final existing = layers[id];
    if (existing != null && existing >= depth) return;
    if (visiting.contains(id)) return;
    layers[id] = depth;
    visiting.add(id);
    for (final next in outgoing[id] ?? const <String>[]) {
      visit(next, depth + 1);
    }
    visiting.remove(id);
  }

  final roots = graph.nodes.where((n) => (incoming[n.id] ?? 0) == 0).toList();
  for (final root in roots) {
    visit(root.id, 0);
  }
  for (final node in graph.nodes) {
    visit(node.id, layers[node.id] ?? 0);
  }
  final maxLayerStored = layers.values.fold<int>(0, math.max);

  final grouped = <int, List<DiagramNode>>{};
  for (final node in graph.nodes) {
    final layer = (layers[node.id] ?? maxLayerStored)
        .clamp(0, math.max(0, graph.nodes.length - 1))
        .toInt();
    grouped.putIfAbsent(layer, () => []).add(node);
  }

  final layoutNodes = <DiagramLayoutNode>[];
  final rectById = <String, Rect>{};
  final isHorizontal = graph.direction == DiagramDirection.leftRight;
  final baseWidth = width;
  final baseHeight = height;

  final prepared = <_PreparedNode>[];
  for (final node in graph.nodes) {
    final lines = wrapDiagramLabel(node.label);
    final heightExtra = math.max(0, lines.length - 2) * 16.0;
    prepared.add(
      _PreparedNode(
        node: node,
        lines: lines,
        width: node.shape == DiagramShape.diamond ? nodeWidth + 20 : nodeWidth,
        height: nodeHeight + heightExtra,
      ),
    );
  }

  // Group nodes into layers, then split overly wide layers into non-overlapping
  // bands so large graphs expand the canvas instead of overlapping.
  const gap = 20.0;
  final crossCapacity = (isHorizontal ? baseHeight : baseWidth) - padding * 2;
  final bands = <List<_PreparedNode>>[];
  final layerKeys = grouped.keys.toList()..sort();
  for (final key in layerKeys) {
    final nodesInLayer = grouped[key]!;
    var currentBand = <_PreparedNode>[];
    var maxCross = 0.0;
    for (final node in nodesInLayer) {
      final item = prepared.firstWhere((p) => p.node.id == node.id);
      final itemCross = isHorizontal ? item.height : item.width;
      final candidateMax = math.max(maxCross, itemCross);
      final candidateCount = currentBand.length + 1;
      final required =
          candidateCount * candidateMax + (candidateCount - 1) * gap;
      if (currentBand.isNotEmpty && required > crossCapacity) {
        bands.add(currentBand);
        currentBand = [item];
        maxCross = itemCross;
      } else {
        currentBand.add(item);
        maxCross = candidateMax;
      }
    }
    if (currentBand.isNotEmpty) bands.add(currentBand);
  }

  double bandSpan(List<_PreparedNode> band) {
    var span = 0.0;
    for (final item in band) {
      span = math.max(span, isHorizontal ? item.width : item.height);
    }
    return span;
  }

  final bandSpans = bands.map(bandSpan).toList();
  final totalPrimary =
      padding * 2 +
      bandSpans.fold<double>(0, (sum, span) => sum + span) +
      gap * math.max(0, bands.length - 1);
  final effectiveWidth = isHorizontal
      ? math.max(baseWidth, totalPrimary)
      : baseWidth;
  final effectiveHeight = isHorizontal
      ? baseHeight
      : math.max(baseHeight, totalPrimary);
  final primarySpan = isHorizontal ? effectiveWidth : effectiveHeight;
  final crossSpan = isHorizontal ? effectiveHeight : effectiveWidth;
  final extraGap = bands.length > 1
      ? math.max(0.0, primarySpan - totalPrimary) / (bands.length - 1)
      : 0.0;

  var cursor = padding;
  for (var bi = 0; bi < bands.length; bi++) {
    final band = bands[bi];
    final span = bandSpans[bi];
    final primary = bands.length == 1
        ? primarySpan / 2
        : cursor + span / 2;
    var bandCross = 0.0;
    for (final item in band) {
      bandCross = math.max(
        bandCross,
        isHorizontal ? item.height : item.width,
      );
    }
    final usableCross = crossSpan - padding * 2;
    for (var ni = 0; ni < band.length; ni++) {
      final item = band[ni];
      final cross = band.length == 1
          ? crossSpan / 2
          : padding +
                bandCross / 2 +
                (usableCross - bandCross) * ni / (band.length - 1);
      final rect = isHorizontal
          ? Rect.fromCenter(
              center: Offset(primary, cross),
              width: item.width,
              height: item.height,
            )
          : Rect.fromCenter(
              center: Offset(cross, primary),
              width: item.width,
              height: item.height,
            );
      rectById[item.node.id] = rect;
      layoutNodes.add(
        DiagramLayoutNode(node: item.node, rect: rect, lines: item.lines),
      );
    }
    cursor += span + gap + extraGap;
  }

  final layoutEdges = <DiagramLayoutEdge>[];
  for (final edge in graph.edges) {
    final fromRect = rectById[edge.from];
    final toRect = rectById[edge.to];
    if (fromRect == null || toRect == null) continue;
    if (edge.from == edge.to) {
      final start = Offset(fromRect.right - 12, fromRect.top);
      final end = Offset(fromRect.right - 34, fromRect.top);
      layoutEdges.add(
        DiagramLayoutEdge(
          edge: edge,
          from: start,
          to: end,
          labelPosition: Offset(fromRect.right + 20, fromRect.top - 14),
        ),
      );
      continue;
    }
    final fromPoint = _boundaryPoint(fromRect, toRect.center);
    final toPoint = _boundaryPoint(toRect, fromRect.center);
    layoutEdges.add(
      DiagramLayoutEdge(
        edge: edge,
        from: fromPoint,
        to: toPoint,
        labelPosition: Offset(
          (fromPoint.dx + toPoint.dx) / 2,
          (fromPoint.dy + toPoint.dy) / 2 - 10,
        ),
      ),
    );
  }
  return DiagramLayout(
    nodes: layoutNodes,
    edges: layoutEdges,
    width: effectiveWidth,
    height: effectiveHeight,
  );
}

class _PreparedNode {
  const _PreparedNode({
    required this.node,
    required this.lines,
    required this.width,
    required this.height,
  });

  final DiagramNode node;
  final List<String> lines;
  final double width;
  final double height;
}

String _xmlEscape(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

final RegExp _arabicRegex = RegExp(r'[\u0600-\u06FF]');

/// Builds a standalone, script-free SVG representation of the diagram.
String buildDiagramSvg(
  DiagramGraph graph, {
  String background = '#FFFFFF',
  String nodeFill = '#E8F0FE',
  String nodeBorder = '#2563EB',
  String textColor = '#1A1C1E',
  String edgeColor = '#0F766E',
}) {
  final layout = computeDiagramLayout(graph);
  final buffer = StringBuffer()
    ..writeln(
      '<svg xmlns="http://www.w3.org/2000/svg" width="${layout.width.toInt()}" '
      'height="${layout.height.toInt()}" viewBox="0 0 ${layout.width.toInt()} '
      '${layout.height.toInt()}">',
    )
    ..writeln(
      '<rect x="0" y="0" width="${layout.width.toInt()}" '
      'height="${layout.height.toInt()}" fill="$background"/>',
    );

  for (final le in layout.edges) {
    final color = _xmlEscape(edgeColor);
    final dash = le.edge.dashed ? ' stroke-dasharray="8 6"' : '';
    buffer.writeln(
      '<line x1="${le.from.dx.toStringAsFixed(1)}" '
      'y1="${le.from.dy.toStringAsFixed(1)}" '
      'x2="${le.to.dx.toStringAsFixed(1)}" '
      'y2="${le.to.dy.toStringAsFixed(1)}" stroke="$color" '
      'stroke-width="3" stroke-linecap="round"$dash/>',
    );
    final angle = math.atan2(
      le.to.dy - le.from.dy,
      le.to.dx - le.from.dx,
    );
    const headLength = 16.0;
    const headAngle = 0.45;
    final p1 = Offset(
      le.to.dx - headLength * math.cos(angle - headAngle),
      le.to.dy - headLength * math.sin(angle - headAngle),
    );
    final p2 = Offset(
      le.to.dx - headLength * math.cos(angle + headAngle),
      le.to.dy - headLength * math.sin(angle + headAngle),
    );
    buffer.writeln(
      '<polygon points="${le.to.dx.toStringAsFixed(1)},'
      '${le.to.dy.toStringAsFixed(1)} '
      '${p1.dx.toStringAsFixed(1)},${p1.dy.toStringAsFixed(1)} '
      '${p2.dx.toStringAsFixed(1)},${p2.dy.toStringAsFixed(1)}" '
      'fill="$color"/>',
    );
    final label = le.edge.label;
    if (label != null && label.isNotEmpty) {
      final rtl = _arabicRegex.hasMatch(label);
      buffer.writeln(
        '<text x="${le.labelPosition.dx.toStringAsFixed(1)}" '
        'y="${le.labelPosition.dy.toStringAsFixed(1)}" '
        'font-family="sans-serif" font-size="14" fill="$color" '
        'text-anchor="middle" direction="${rtl ? 'rtl' : 'ltr'}">'
        '${_xmlEscape(label)}</text>',
      );
    }
  }

  for (final ln in layout.nodes) {
    final rect = ln.rect;
    final fill = _xmlEscape(nodeFill);
    final border = _xmlEscape(nodeBorder);
    final x = rect.left.toStringAsFixed(1);
    final y = rect.top.toStringAsFixed(1);
    final w = rect.width.toStringAsFixed(1);
    final h = rect.height.toStringAsFixed(1);
    switch (ln.node.shape) {
      case DiagramShape.diamond:
        final cx = rect.center.dx.toStringAsFixed(1);
        final cy = rect.center.dy.toStringAsFixed(1);
        buffer.writeln(
          '<polygon points="$cx,${rect.top.toStringAsFixed(1)} '
          '${rect.right.toStringAsFixed(1)},$cy $cx,'
          '${rect.bottom.toStringAsFixed(1)} '
          '${rect.left.toStringAsFixed(1)},$cy" fill="$fill" '
          'stroke="$border" stroke-width="3"/>',
        );
      case DiagramShape.stadium:
        buffer.writeln(
          '<rect x="$x" y="$y" width="$w" height="$h" '
          'rx="${(rect.height / 2).toStringAsFixed(1)}" fill="$fill" '
          'stroke="$border" stroke-width="3"/>',
        );
      case DiagramShape.box:
        buffer.writeln(
          '<rect x="$x" y="$y" width="$w" height="$h" rx="4" '
          'fill="$fill" stroke="$border" stroke-width="3"/>',
        );
      case DiagramShape.rounded:
        buffer.writeln(
          '<rect x="$x" y="$y" width="$w" height="$h" rx="14" '
          'fill="$fill" stroke="$border" stroke-width="3"/>',
        );
    }
    final rtl = _arabicRegex.hasMatch(ln.lines.join(' '));
    final fontSize = 18.0;
    final lineHeight = fontSize + 4;
    final startY =
        rect.center.dy - (ln.lines.length - 1) * lineHeight / 2 + 5;
    final tspans = StringBuffer();
    for (var i = 0; i < ln.lines.length; i++) {
      final ty = startY + i * lineHeight;
      tspans.writeln(
        '<tspan x="${rect.center.dx.toStringAsFixed(1)}" '
        'y="${ty.toStringAsFixed(1)}">${_xmlEscape(ln.lines[i])}</tspan>',
      );
    }
    buffer.writeln(
      '<text font-family="sans-serif" font-size="${fontSize.toInt()}" '
      'font-weight="500" fill="${_xmlEscape(textColor)}" '
      'text-anchor="middle" direction="${rtl ? 'rtl' : 'ltr'}">'
      '$tspans</text>',
    );
  }
  buffer.writeln('</svg>');
  return buffer.toString();
}
