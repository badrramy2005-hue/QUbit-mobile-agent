import '../../features/whiteboard/domain/whiteboard_timeline.dart';
import 'html_common.dart';

String buildWhiteboardHtml({
  required WhiteboardTimeline timeline,
  required String languageCode,
}) {
  final strings = ExportHtmlStrings.forLanguage(languageCode);
  final stepsJson = timeline.steps
      .map(
        (s) => {
          'title': s.title,
          'narration': s.narration,
          'primitives': s.primitives.map((p) => p.toJson()).toList(),
        },
      )
      .toList();

  final body = '''
<div class="title-block">
  <h1>${escapeHtml(timeline.title)}</h1>
  <span class="chip">${escapeHtml(strings.whiteboard)}</span>
</div>
<div class="glass canvas-card">
  <div class="canvas-wrap" id="canvas-wrap">
    <svg id="wb-svg" viewBox="0 0 1000 600" role="img" aria-label="${escapeHtml(timeline.title)}">
      <g id="wb-view"></g>
    </svg>
  </div>
  <div class="caption" id="caption"></div>
</div>
<div class="glass controls">
  <div class="row" style="justify-content:space-between;gap:10px">
    <span class="chip" id="step-label"></span>
    <span class="muted small">${escapeHtml(strings.zoomHint)}</span>
  </div>
  <input id="scrubber" type="range" min="0" max="${timeline.steps.length - 1}" step="1" value="0" aria-label="step">
  <div class="row" style="justify-content:center">
    <button class="btn" id="prev" type="button">${escapeHtml(strings.whiteboardPrev)}</button>
    <button class="btn primary" id="play" type="button">${escapeHtml(strings.play)}</button>
    <button class="btn" id="next" type="button">${escapeHtml(strings.whiteboardNext)}</button>
  </div>
</div>
''';

  const css = r'''
:root {
  --wb-bg: #0A0A0C;
  --wb-frame: rgba(255,255,255,.18);
  --wb-node: rgba(138,180,248,.16);
  --wb-node-border: #8AB4F8;
  --wb-arrow: #34D399;
  --wb-text: #FFFFFF;
  --wb-highlight: rgba(251,191,36,.18);
}
html.light {
  --wb-bg: #F8F9FA;
  --wb-frame: rgba(10,10,12,.20);
  --wb-node: rgba(37,99,235,.10);
  --wb-node-border: #2563EB;
  --wb-arrow: #059669;
  --wb-text: #0A0A0C;
  --wb-highlight: rgba(180,83,9,.14);
}
.canvas-card { padding: 10px; margin-bottom: 12px; }
.canvas-wrap {
  width: 100%; aspect-ratio: 1000 / 600; border-radius: 16px;
  background: var(--wb-bg); border: 1px solid var(--border);
  overflow: hidden; touch-action: none; cursor: grab;
}
.canvas-wrap:active { cursor: grabbing; }
#wb-svg { width: 100%; height: 100%; display: block; user-select: none; }
.caption { min-height: 44px; padding: 10px 6px 4px; }
.caption h3 { margin: 0 0 2px; font-size: 15px; }
.caption p { margin: 0; font-size: 13.5px; color: var(--text-2); }
.controls { padding: 14px 16px; display: flex; flex-direction: column; gap: 10px; }
.controls input[type="range"] { padding: 0; accent-color: var(--accent); background: transparent; border: 0; }
''';

  final script = '''
const STEPS = ${jsonForScript(stepsJson)};
const L = ${jsonForScript({
    'stepOf': strings.stepOf,
    'play': strings.play,
    'pause': strings.pause,
  })};
const NS = 'http://www.w3.org/2000/svg';
var W = 1000, H = 600;
var step = 0;
var playing = false;
var timer = null;
var scale = 1, tx = 0, ty = 0;
var svg = document.getElementById('wb-svg');
var view = document.getElementById('wb-view');
var scratch = document.createElementNS(NS, 'g');
function el(tag, attrs) {
  var node = document.createElementNS(NS, tag);
  if (attrs) Object.keys(attrs).forEach(function (k) { node.setAttribute(k, attrs[k]); });
  return node;
}
function wrapText(text, maxChars) {
  var words = String(text || '').split(/\\s+/).filter(Boolean);
  var lines = [], cur = '';
  words.forEach(function (w) {
    if (!cur) { cur = w; return; }
    if ((cur + ' ' + w).length <= maxChars) cur += ' ' + w;
    else { lines.push(cur); cur = w; }
  });
  if (cur) lines.push(cur);
  return lines.length ? lines : [''];
}
function drawPrimitive(p) {
  if (p.type === 'frame') {
    view.appendChild(el('rect', {
      x: p.x, y: p.y, width: p.w, height: p.h, rx: 14,
      fill: 'transparent', stroke: 'var(--wb-frame)', 'stroke-width': 2, 'stroke-dasharray': '7 6'
    }));
  } else if (p.type === 'highlight') {
    view.appendChild(el('rect', {
      x: p.x, y: p.y, width: p.w, height: p.h, rx: 8,
      fill: 'var(--wb-highlight)', stroke: 'none'
    }));
  } else if (p.type === 'arrow') {
    var color = 'var(--wb-arrow)';
    view.appendChild(el('line', {
      x1: p.fromX, y1: p.fromY, x2: p.toX, y2: p.toY,
      stroke: color, 'stroke-width': 3, 'stroke-linecap': 'round'
    }));
    var angle = Math.atan2(p.toY - p.fromY, p.toX - p.fromX);
    var hx = Math.cos(angle), hy = Math.sin(angle);
    var hl = 15, ha = 0.45;
    var p1x = p.toX - hl * Math.cos(angle - ha), p1y = p.toY - hl * Math.sin(angle - ha);
    var p2x = p.toX - hl * Math.cos(angle + ha), p2y = p.toY - hl * Math.sin(angle + ha);
    view.appendChild(el('polygon', {
      points: p.toX + ',' + p.toY + ' ' + p1x + ',' + p1y + ' ' + p2x + ',' + p2y,
      fill: color
    }));
    if (p.label) {
      var mid = el('text', {
        x: (p.fromX + p.toX) / 2, y: (p.fromY + p.toY) / 2 - 8,
        fill: color, 'font-size': 15, 'text-anchor': 'middle', 'font-family': 'sans-serif'
      });
      mid.textContent = p.label;
      view.appendChild(mid);
    }
  } else if (p.type === 'node') {
    view.appendChild(el('rect', {
      x: p.x, y: p.y, width: p.w, height: p.h, rx: 14,
      fill: 'var(--wb-node)', stroke: 'var(--wb-node-border)', 'stroke-width': 2.5
    }));
    var lines = wrapText(p.label, Math.max(10, Math.floor(p.w / 10)));
    var lineHeight = 20;
    var startY = p.y + p.h / 2 - ((lines.length - 1) * lineHeight) / 2 + 5;
    var text = el('text', {
      x: p.x + p.w / 2, y: startY, fill: 'var(--wb-text)',
      'font-size': 17, 'font-weight': 600, 'text-anchor': 'middle', 'font-family': 'sans-serif'
    });
    lines.forEach(function (lineText, i) {
      var tspan = el('tspan', { x: p.x + p.w / 2, dy: i === 0 ? 0 : lineHeight });
      tspan.textContent = lineText;
      text.appendChild(tspan);
    });
    view.appendChild(text);
  } else if (p.type === 'label' || p.type === 'equation') {
    var t = el('text', {
      x: p.x, y: p.y, fill: p.type === 'equation' ? 'var(--accent)' : 'var(--wb-text)',
      'font-size': p.fontSize || 20,
      'font-style': p.type === 'equation' ? 'italic' : 'normal',
      'font-weight': 600, 'font-family': 'sans-serif'
    });
    t.textContent = p.text;
    view.appendChild(t);
  }
}
function applyTransform() {
  view.setAttribute('transform', 'translate(' + tx + ' ' + ty + ') scale(' + scale + ')');
}
function render() {
  while (view.firstChild) view.removeChild(view.firstChild);
  for (var i = 0; i <= step && i < STEPS.length; i++) {
    STEPS[i].primitives.forEach(drawPrimitive);
  }
  applyTransform();
  var cur = STEPS[step] || { primitives: [] };
  var cap = document.getElementById('caption');
  var html = '';
  if (cur.title) html += '<h3 dir="auto">' + escHtml(cur.title) + '</h3>';
  if (cur.narration) html += '<p dir="auto">' + escHtml(cur.narration) + '</p>';
  cap.innerHTML = html;
  document.getElementById('step-label').textContent = L.stepOf
    .replace('{current}', step + 1).replace('{total}', STEPS.length);
  document.getElementById('scrubber').value = String(step);
  document.getElementById('prev').disabled = step <= 0;
  document.getElementById('next').disabled = step >= STEPS.length - 1;
}
function escHtml(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
    return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];
  });
}
function goTo(i) {
  step = Math.max(0, Math.min(STEPS.length - 1, i));
  render();
}
function setPlaying(v) {
  playing = v;
  document.getElementById('play').textContent = playing ? L.pause : L.play;
  if (timer) { clearInterval(timer); timer = null; }
  if (playing) {
    if (step >= STEPS.length - 1) goTo(0);
    timer = setInterval(function () {
      if (step >= STEPS.length - 1) { setPlaying(false); return; }
      goTo(step + 1);
    }, 2400);
  }
}
document.getElementById('prev').addEventListener('click', function () { setPlaying(false); goTo(step - 1); });
document.getElementById('next').addEventListener('click', function () { setPlaying(false); goTo(step + 1); });
document.getElementById('play').addEventListener('click', function () { setPlaying(!playing); });
document.getElementById('scrubber').addEventListener('input', function (e) {
  setPlaying(false);
  goTo(parseInt(e.target.value, 10) || 0);
});
document.addEventListener('keydown', function (e) {
  if (e.target && /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return;
  if (e.key === 'ArrowRight') { setPlaying(false); goTo(step + 1); }
  if (e.key === 'ArrowLeft') { setPlaying(false); goTo(step - 1); }
});
var wrap = document.getElementById('canvas-wrap');
wrap.addEventListener('wheel', function (e) {
  e.preventDefault();
  var rect = svg.getBoundingClientRect();
  var mx = (e.clientX - rect.left) / rect.width * W;
  var my = (e.clientY - rect.top) / rect.height * H;
  var sceneX = (mx - tx) / scale;
  var sceneY = (my - ty) / scale;
  var factor = e.deltaY < 0 ? 1.12 : 0.89;
  var next = Math.max(0.5, Math.min(5, scale * factor));
  tx = mx - sceneX * next;
  ty = my - sceneY * next;
  scale = next;
  applyTransform();
}, { passive: false });
var dragging = false, lastX = 0, lastY = 0;
wrap.addEventListener('pointerdown', function (e) {
  dragging = true; lastX = e.clientX; lastY = e.clientY;
  try { wrap.setPointerCapture(e.pointerId); } catch (_) {}
});
wrap.addEventListener('pointermove', function (e) {
  if (!dragging) return;
  var rect = svg.getBoundingClientRect();
  tx += (e.clientX - lastX) / rect.width * W;
  ty += (e.clientY - lastY) / rect.height * H;
  lastX = e.clientX; lastY = e.clientY;
  applyTransform();
});
function endDrag() { dragging = false; }
wrap.addEventListener('pointerup', endDrag);
wrap.addEventListener('pointercancel', endDrag);
render();
''';

  return buildHtmlDocument(
    title: timeline.title,
    languageCode: languageCode,
    strings: strings,
    bodyHtml: '<style>$css</style>\n$body',
    script: script,
    pageType: 'whiteboard',
  );
}
