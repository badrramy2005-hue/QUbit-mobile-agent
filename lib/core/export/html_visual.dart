import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../features/visuals/domain/diagram_graph.dart';
import '../../features/visuals/domain/svg_sanitizer.dart';
import '../../features/visuals/domain/visual_payload.dart';
import 'html_common.dart';

String _svgText(String value) => escapeHtml(value);

String buildVisualHtml({
  required String title,
  required VisualPayload payload,
  required String languageCode,
  Uint8List? imageBytes,
}) {
  final strings = ExportHtmlStrings.forLanguage(languageCode);
  final String canvasMarkup;
  final Map<String, dynamic> nodesJson;
  final Map<String, dynamic> meta;
  final bool isGraph;

  switch (payload.mode) {
    case VisualMode.mermaid:
      final graph = parseMermaidDiagram(
        payload.mermaid ?? '',
        fallbackTitle: title,
      );
      final layout = computeDiagramLayout(graph);
      isGraph = true;
      final svg = StringBuffer()
        ..writeln(
          '<svg id="vis-svg" class="vis-svg" viewBox="0 0 ${layout.width.toStringAsFixed(0)} '
          '${layout.height.toStringAsFixed(0)}" role="img" aria-label="${escapeHtml(title)}">',
        )
        ..writeln(
          '<rect x="0" y="0" width="${layout.width.toStringAsFixed(0)}" '
          'height="${layout.height.toStringAsFixed(0)}" fill="var(--vis-bg)"/>',
        );
      for (final le in layout.edges) {
        final dash = le.edge.dashed ? ' stroke-dasharray="8 6"' : '';
        svg.writeln(
          '<line x1="${le.from.dx.toStringAsFixed(1)}" y1="${le.from.dy.toStringAsFixed(1)}" '
          'x2="${le.to.dx.toStringAsFixed(1)}" y2="${le.to.dy.toStringAsFixed(1)}" '
          'stroke="var(--vis-edge)" stroke-width="3" stroke-linecap="round"$dash/>',
        );
        final angle = math.atan2(
          le.to.dy - le.from.dy,
          le.to.dx - le.from.dx,
        );
        const headLength = 16.0;
        const headAngle = 0.45;
        final p1 = (
          x: le.to.dx - headLength * math.cos(angle - headAngle),
          y: le.to.dy - headLength * math.sin(angle - headAngle),
        );
        final p2 = (
          x: le.to.dx - headLength * math.cos(angle + headAngle),
          y: le.to.dy - headLength * math.sin(angle + headAngle),
        );
        svg.writeln(
          '<polygon points="${le.to.dx.toStringAsFixed(1)},${le.to.dy.toStringAsFixed(1)} '
          '${p1.x.toStringAsFixed(1)},${p1.y.toStringAsFixed(1)} '
          '${p2.x.toStringAsFixed(1)},${p2.y.toStringAsFixed(1)}" fill="var(--vis-edge)"/>',
        );
        final label = le.edge.label;
        if (label != null && label.isNotEmpty) {
          svg.writeln(
            '<text x="${le.labelPosition.dx.toStringAsFixed(1)}" '
            'y="${le.labelPosition.dy.toStringAsFixed(1)}" font-size="14" '
            'fill="var(--vis-edge)" text-anchor="middle" dir="auto">'
            '${_svgText(label)}</text>',
          );
        }
      }
      for (final ln in layout.nodes) {
        final rect = ln.rect;
        final idAttr = escapeHtml(ln.node.id);
        final cx = rect.center.dx.toStringAsFixed(1);
        final cy = rect.center.dy.toStringAsFixed(1);
        final x = rect.left.toStringAsFixed(1);
        final y = rect.top.toStringAsFixed(1);
        final w = rect.width.toStringAsFixed(1);
        final h = rect.height.toStringAsFixed(1);
        svg.writeln(
          '<g class="vis-node" data-id="$idAttr" tabindex="0" role="button" '
          'aria-label="${escapeHtml(ln.node.label)}">',
        );
        switch (ln.node.shape) {
          case DiagramShape.diamond:
            svg.writeln(
              '<polygon points="$cx,${rect.top.toStringAsFixed(1)} '
              '${rect.right.toStringAsFixed(1)},$cy $cx,${rect.bottom.toStringAsFixed(1)} '
              '${rect.left.toStringAsFixed(1)},$cy" fill="var(--vis-node)" '
              'stroke="var(--vis-stroke)" stroke-width="3"/>',
            );
          case DiagramShape.stadium:
            svg.writeln(
              '<rect x="$x" y="$y" width="$w" height="$h" '
              'rx="${(rect.height / 2).toStringAsFixed(1)}" fill="var(--vis-node)" '
              'stroke="var(--vis-stroke)" stroke-width="3"/>',
            );
          case DiagramShape.box:
            svg.writeln(
              '<rect x="$x" y="$y" width="$w" height="$h" rx="4" '
              'fill="var(--vis-node)" stroke="var(--vis-stroke)" stroke-width="3"/>',
            );
          case DiagramShape.rounded:
            svg.writeln(
              '<rect x="$x" y="$y" width="$w" height="$h" rx="14" '
              'fill="var(--vis-node)" stroke="var(--vis-stroke)" stroke-width="3"/>',
            );
        }
        final lines = ln.lines;
        final lineHeight = 19.0;
        final startY =
            rect.center.dy - ((lines.length - 1) * lineHeight) / 2 + 5;
        final text = StringBuffer(
          '<text x="$cx" y="${startY.toStringAsFixed(1)}" font-size="15" '
          'font-weight="600" fill="var(--vis-text)" text-anchor="middle" '
          'pointer-events="none">',
        );
        for (var i = 0; i < lines.length; i++) {
          final dy = i == 0 ? 0 : lineHeight;
          text.write(
            '<tspan x="$cx" dy="$dy">${_svgText(lines[i])}</tspan>',
          );
        }
        text.write('</text>');
        svg
          ..writeln(text.toString())
          ..writeln('</g>');
      }
      svg.writeln('</svg>');
      canvasMarkup = svg.toString();

      nodesJson = {};
      final labelById = {for (final n in graph.nodes) n.id: n.label};
      for (final node in graph.nodes) {
        final incoming = graph.edges
            .where((e) => e.to == node.id)
            .map(
              (e) => {
                'other': labelById[e.from] ?? e.from,
                'label': e.label,
              },
            )
            .toList();
        final outgoing = graph.edges
            .where((e) => e.from == node.id)
            .map(
              (e) => {
                'other': labelById[e.to] ?? e.to,
                'label': e.label,
              },
            )
            .toList();
        final detail = payload.nodeDetails[node.id];
        nodesJson[node.id] = {
          'label': node.label,
          'shape': node.shape.name,
          'incoming': incoming,
          'outgoing': outgoing,
          'definition': detail?.definition,
          'examples': detail?.examples ?? const <String>[],
          'citation': detail?.citation,
        };
      }
      meta = {
        'title': title,
        'prompt': payload.prompt,
        'citations': payload.citations,
      };
    case VisualMode.svg:
      final sanitized = sanitizeSvg(payload.svg ?? '');
      isGraph = false;
      canvasMarkup = '<div id="svg-host" class="svg-host">$sanitized</div>';
      nodesJson = {};
      meta = {
        'title': title,
        'prompt': payload.prompt,
        'citations': payload.citations,
      };
    case VisualMode.image:
      isGraph = false;
      if (imageBytes == null || imageBytes.isEmpty) {
        throw const FormatException('missing_visual_image');
      }
      final data = base64Encode(imageBytes);
      canvasMarkup =
          '<div class="image-host"><img id="vis-image" alt="${escapeHtml(title)}" '
          'src="data:image/png;base64,$data"></div>';
      nodesJson = {};
      meta = {
        'title': title,
        'prompt': payload.prompt,
        'citations': payload.citations,
      };
  }

  final body = StringBuffer()
    ..writeln('<div class="title-block">')
    ..writeln('<h1>${escapeHtml(title)}</h1>')
    ..writeln(
      '<span class="chip">${escapeHtml(strings.visual)} · ${escapeHtml(switch (payload.mode) {
        VisualMode.mermaid => 'Mermaid',
        VisualMode.svg => 'SVG',
        VisualMode.image => 'Image',
      })}</span>',
    )
    ..writeln('</div>')
    ..writeln(
      '<p class="muted small" style="padding:0 2px 10px">'
      '${escapeHtml(strings.clickNodeHint)}</p>',
    )
    ..writeln('<div class="glass canvas-card">$canvasMarkup</div>')
    ..writeln(
      '<div id="overlay" class="overlay"></div>'
      '<aside id="drawer" class="drawer" aria-label="${escapeHtml(strings.detailsTitle)}">'
      '<div class="drawer-head"><h4 id="detail-title"></h4>'
      '<button type="button" id="drawer-close" class="btn small">'
      '${escapeHtml(strings.close)}</button></div>'
      '<div id="detail-content"></div></aside>',
    );

  const css = r'''
:root {
  --vis-bg: #0A0A0C;
  --vis-node: rgba(138,180,248,.16);
  --vis-stroke: #8AB4F8;
  --vis-edge: #34D399;
  --vis-text: #FFFFFF;
}
html.light {
  --vis-bg: #F8F9FA;
  --vis-node: rgba(37,99,235,.10);
  --vis-stroke: #2563EB;
  --vis-edge: #059669;
  --vis-text: #0A0A0C;
}
.canvas-card { padding: 10px; }
.vis-svg { width: 100%; height: auto; display: block; border-radius: 16px; background: var(--vis-bg); }
.vis-node { cursor: pointer; }
.vis-node:hover rect, .vis-node:hover polygon, .vis-node:focus rect, .vis-node:focus polygon {
  filter: brightness(1.12); stroke-width: 4;
}
.svg-host { padding: 12px; border-radius: 16px; background: var(--vis-bg); overflow: auto; }
.svg-host svg { max-width: 100%; height: auto; display: block; margin: 0 auto; }
.svg-host g, .svg-host rect, .svg-host circle, .svg-host ellipse, .svg-host polygon, .svg-host path {
  cursor: pointer;
}
.image-host { display: flex; justify-content: center; padding: 8px; background: var(--vis-bg); border-radius: 16px; }
.image-host img { max-width: 100%; height: auto; border-radius: 12px; cursor: pointer; }
.overlay { position: fixed; inset: 0; background: rgba(0,0,0,.45); z-index: 40; display: none; }
.overlay.open { display: block; }
.drawer {
  position: fixed; top: 0; bottom: 0; inset-inline-end: 0; width: min(420px, 92vw);
  z-index: 45; padding: 20px 18px; overflow-y: auto;
  background: var(--bg-2); border-inline-start: 1px solid var(--border);
  transform: translateX(105%); transition: transform .22s ease;
}
[dir="rtl"] .drawer { transform: translateX(-105%); }
.drawer.open { transform: translateX(0); }
.drawer-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 12px; }
.drawer h4 { margin: 0; font-size: 18px; }
.drawer .block { padding: 12px 0; border-top: 1px solid var(--border); }
.drawer .block h5 { margin: 0 0 6px; font-size: 12px; text-transform: uppercase; letter-spacing: .06em; color: var(--muted); }
.drawer ul { margin: 0; padding-inline-start: 18px; }
''';

  final script = '''
const NODES = ${jsonForScript(nodesJson)};
const META = ${jsonForScript(meta)};
const IS_GRAPH = ${isGraph ? 'true' : 'false'};
const L = ${jsonForScript({
    'definition': strings.definition,
    'relations': strings.relations,
    'incoming': strings.incoming,
    'outgoing': strings.outgoing,
    'examples': strings.examples,
    'noExamples': strings.noExamples,
    'citation': strings.citation,
    'noCitation': strings.noCitation,
    'context': strings.context,
    'detailsTitle': strings.detailsTitle,
    'noTermFound': strings.noTermFound,
  })};
var overlay = document.getElementById('overlay');
var drawer = document.getElementById('drawer');
var detailTitle = document.getElementById('detail-title');
var detailContent = document.getElementById('detail-content');
function escHtml(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
    return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];
  });
}
function closeDrawer() {
  drawer.classList.remove('open');
  overlay.classList.remove('open');
}
function openDetail(id, fallback) {
  var node = NODES[id];
  var title = node ? node.label : (fallback && fallback.title) || id || L.detailsTitle;
  var definition = node
    ? (node.definition || (node.label + (node.shape ? ' (' + node.shape + ')' : '')))
    : (fallback && fallback.text) || id || '';
  detailTitle.textContent = title;
  var html = '<div class="block"><h5>' + L.definition + '</h5><p dir="auto">' + escHtml(definition) + '</p></div>';
  if (node) {
    var inc = node.incoming || [], out = node.outgoing || [];
    var relations = '';
    if (inc.length) {
      relations += '<div><strong>' + L.incoming + '</strong><ul>' +
        inc.map(function (r) { return '<li dir="auto">' + escHtml(r.other) + (r.label ? ' — ' + escHtml(r.label) : '') + '</li>'; }).join('') +
        '</ul></div>';
    }
    if (out.length) {
      relations += '<div><strong>' + L.outgoing + '</strong><ul>' +
        out.map(function (r) { return '<li dir="auto">' + escHtml(r.other) + (r.label ? ' — ' + escHtml(r.label) : '') + '</li>'; }).join('') +
        '</ul></div>';
    }
    html += '<div class="block"><h5>' + L.relations + '</h5>' + (relations || '<p class="muted">—</p>') + '</div>';
    var examples = node.examples || [];
    html += '<div class="block"><h5>' + L.examples + '</h5>';
    if (examples.length) {
      html += '<ul>' + examples.map(function (e) { return '<li dir="auto">' + escHtml(e) + '</li>'; }).join('') + '</ul>';
    } else {
      html += '<p class="muted">' + L.noExamples + '</p>';
    }
    html += '</div>';
    var citations = [];
    if (node.citation) citations.push(node.citation);
    if (META.citations && META.citations.length) {
      META.citations.forEach(function (c) { if (citations.indexOf(c) === -1) citations.push(c); });
    }
    html += '<div class="block"><h5>' + L.citation + '</h5>';
    if (citations.length) {
      html += '<ul>' + citations.map(function (c) { return '<li dir="auto">' + escHtml(c) + '</li>'; }).join('') + '</ul>';
    } else {
      html += '<p class="muted">' + L.noCitation + '</p>';
    }
    html += '</div>';
  } else {
    var citations = (META.citations || []);
    html += '<div class="block"><h5>' + L.citation + '</h5>';
    if (citations.length) {
      html += '<ul>' + citations.map(function (c) { return '<li dir="auto">' + escHtml(c) + '</li>'; }).join('') + '</ul>';
    } else {
      html += '<p class="muted">' + L.noCitation + '</p>';
    }
    html += '</div>';
  }
  if (META.prompt && META.prompt.trim()) {
    html += '<div class="block"><h5>' + L.context + '</h5><p dir="auto" class="muted">' + escHtml(META.prompt) + '</p></div>';
  }
  detailContent.innerHTML = html;
  drawer.classList.add('open');
  overlay.classList.add('open');
}
if (IS_GRAPH) {
  document.querySelectorAll('.vis-node').forEach(function (el) {
    el.addEventListener('click', function () { openDetail(el.getAttribute('data-id')); });
    el.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); openDetail(el.getAttribute('data-id')); }
    });
  });
} else {
  var host = document.getElementById('svg-host');
  if (host) {
    host.querySelectorAll('g, rect, circle, ellipse, polygon, path, text').forEach(function (el) {
      el.addEventListener('click', function (e) {
        e.stopPropagation();
        var group = el.closest('g[id]') || el.closest('g') || el;
        var id = group.getAttribute('id') || el.getAttribute('id') || '';
        var text = (group.textContent || el.textContent || '').trim().replace(/\\s+/g, ' ');
        openDetail(NODES[id] ? id : '', { title: id || text || el.tagName, text: text || id || el.tagName });
      });
    });
  }
  var img = document.getElementById('vis-image');
  if (img) img.addEventListener('click', function () { openDetail('', { title: META.title, text: META.prompt || META.title }); });
}
document.getElementById('drawer-close').addEventListener('click', closeDrawer);
overlay.addEventListener('click', closeDrawer);
document.addEventListener('keydown', function (e) { if (e.key === 'Escape') closeDrawer(); });
''';

  return buildHtmlDocument(
    title: title,
    languageCode: languageCode,
    strings: strings,
    bodyHtml: '<style>$css</style>\n${body.toString()}',
    script: script,
    pageType: 'visual-diagram',
  );
}
