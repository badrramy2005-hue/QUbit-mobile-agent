import '../../features/studio/domain/studio_models.dart';
import 'html_common.dart';

String _wrapGlossaryTerms(String text, List<GlossaryEntry> glossary) {
  final terms = glossary
      .map((g) => g.term.trim())
      .where((t) => t.isNotEmpty)
      .toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  if (terms.isEmpty || text.isEmpty) return escapeHtml(text);
  final pattern = RegExp(
    terms.map(RegExp.escape).join('|'),
    caseSensitive: false,
  );
  final buffer = StringBuffer();
  var cursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      buffer.write(escapeHtml(text.substring(cursor, match.start)));
    }
    final matched = match.group(0)!;
    buffer.write(
      '<button type="button" class="term" '
      'data-term="${escapeHtml(matched.toLowerCase())}">'
      '${escapeHtml(matched)}</button>',
    );
    cursor = match.end;
  }
  if (cursor < text.length) {
    buffer.write(escapeHtml(text.substring(cursor)));
  }
  return buffer.toString();
}

Map<String, dynamic> _glossaryJson(List<GlossaryEntry> glossary) {
  return {
    for (final entry in glossary)
      entry.term.toLowerCase(): {
        'term': entry.term,
        'definition': entry.definition,
        'examples': entry.examples,
        'sourceRef': entry.sourceRef,
      },
  };
}

const String _glossaryStyles = r'''
.term {
  appearance: none; border: 0; background: transparent; color: inherit;
  font: inherit; padding: 0 2px; cursor: pointer;
  border-bottom: 1px dashed var(--accent); border-radius: 4px;
}
.term:hover { background: color-mix(in srgb, var(--accent) 18%, transparent); }
.search-row { padding: 0 2px 12px; }
.sec { padding: 4px 16px 12px; margin-bottom: 12px; }
.sec > summary {
  cursor: pointer; list-style: none; padding: 12px 0 6px;
  font-weight: 650; font-size: 17px; display: flex; align-items: center; gap: 8px;
}
.sec > summary::-webkit-details-marker { display: none; }
.sec > summary::before { content: '▸'; color: var(--accent); transition: transform .18s ease; }
.sec[open] > summary::before { transform: rotate(90deg); }
.sec ul { margin: 4px 0 0; padding-inline-start: 22px; }
.sec li { margin-bottom: 7px; }
.sec li.hidden { display: none; }
.term-tip {
  position: fixed; z-index: 50; max-width: 320px; padding: 12px 14px;
  background: var(--bg-2); border: 1px solid var(--border); border-radius: 16px;
  box-shadow: var(--shadow); font-size: 13.5px; display: none;
}
.term-tip.open { display: block; }
.term-tip h4 { margin: 0 0 4px; font-size: 14px; }
.glossary-list { display: flex; flex-wrap: wrap; gap: 8px; padding-top: 8px; }
.glossary-chip {
  appearance: none; border: 1px solid var(--border); background: var(--surface-2);
  color: var(--text); border-radius: 999px; padding: 6px 12px; cursor: pointer; font: inherit; font-size: 13px;
}
.glossary-chip:hover { border-color: var(--accent); }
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

const String _searchScript = r'''
var search = document.getElementById('search');
var noResults = document.getElementById('no-results');
function applySearch() {
  var q = ((search && search.value) || '').trim().toLowerCase();
  var visible = 0;
  document.querySelectorAll('details.sec').forEach(function (sec) {
    var matched = 0;
    sec.querySelectorAll('li').forEach(function (li) {
      var hit = !q || li.textContent.toLowerCase().indexOf(q) !== -1;
      li.classList.toggle('hidden', !hit);
      if (hit) matched++;
    });
    var headHit = !q || sec.querySelector('summary').textContent.toLowerCase().indexOf(q) !== -1;
    var show = !q || headHit || matched > 0;
    sec.hidden = !show;
    if (q && show) sec.setAttribute('open', '');
    if (show) visible++;
  });
  if (noResults) noResults.classList.toggle('hidden', visible > 0);
}
if (search) search.addEventListener('input', applySearch);
''';

const String _escScript = r'''
function escHtml(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
    return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];
  });
}
''';

String buildSummaryHtml({
  required SummaryArtifact summary,
  required String languageCode,
  required bool studyGuide,
}) {
  final strings = ExportHtmlStrings.forLanguage(languageCode);
  final glossary = summary.glossary;

  final sections = StringBuffer();
  for (var i = 0; i < summary.sections.length; i++) {
    final section = summary.sections[i];
    sections
      ..writeln('<details class="sec glass" open data-section="$i">')
      ..writeln('<summary>${escapeHtml(section.heading)}</summary>')
      ..writeln('<ul>');
    for (final bullet in section.bullets) {
      sections.writeln('<li>${_wrapGlossaryTerms(bullet, glossary)}</li>');
    }
    sections.writeln('</ul></details>');
  }

  final body = StringBuffer()
    ..writeln('<div class="title-block">')
    ..writeln('<h1>${escapeHtml(summary.title)}</h1>')
    ..writeln(
      '<span class="chip">${escapeHtml(studyGuide ? strings.studyGuide : strings.summary)}</span>',
    )
    ..writeln('</div>')
    ..writeln(
      '<div class="search-row"><input id="search" type="search" '
      'placeholder="${escapeHtml(strings.searchPlaceholder)}" '
      'aria-label="${escapeHtml(strings.searchPlaceholder)}"></div>',
    );

  if (glossary.isNotEmpty) {
    body
      ..writeln('<div class="glass note-box" style="padding:12px 14px;margin-bottom:12px">')
      ..writeln('<h3>${escapeHtml(strings.glossary)}</h3>')
      ..writeln('<div class="glossary-list">');
    for (final entry in glossary) {
      body.writeln(
        '<button type="button" class="glossary-chip term" '
        'data-term="${escapeHtml(entry.term.toLowerCase())}">'
        '${escapeHtml(entry.term)}</button>',
      );
    }
    body.writeln('</div></div>');
  }

  body
    ..writeln(sections)
    ..writeln(
      '<p id="no-results" class="muted hidden" style="padding:24px;text-align:center">'
      '${escapeHtml(strings.noResults)}</p>',
    );

  final labels = jsonForScript({
    'definition': strings.definition,
    'examples': strings.examples,
    'noExamples': strings.noExamples,
    'sourceRef': strings.sourceRef,
    'noCitation': strings.noCitation,
  });

  final String bodyExtra;
  final String script;
  if (studyGuide) {
    body.writeln(
      '<div id="overlay" class="overlay"></div>'
      '<aside id="drawer" class="drawer" aria-label="${escapeHtml(strings.glossary)}">'
      '<div class="drawer-head"><h4 id="drawer-title"></h4>'
      '<button type="button" id="drawer-close" class="btn small">${escapeHtml(strings.close)}</button></div>'
      '<div id="drawer-content"></div></aside>',
    );
    bodyExtra = '';
    script = '''
const GLOSSARY = ${jsonForScript(_glossaryJson(glossary))};
const LABELS = $labels;
$_escScript
$_searchScript
var overlay = document.getElementById('overlay');
var drawer = document.getElementById('drawer');
var drawerTitle = document.getElementById('drawer-title');
var drawerContent = document.getElementById('drawer-content');
function closeDrawer() {
  drawer.classList.remove('open');
  overlay.classList.remove('open');
}
function openTerm(key) {
  var item = GLOSSARY[String(key || '').toLowerCase()];
  if (!item) return;
  drawerTitle.textContent = item.term;
  var html = '<div class="block"><h5>' + escHtml(LABELS.definition) + '</h5><p dir="auto">' + escHtml(item.definition || '') + '</p></div>';
  var examples = item.examples || [];
  html += '<div class="block"><h5>' + escHtml(LABELS.examples) + '</h5>';
  if (examples.length) {
    html += '<ul>' + examples.map(function (e) { return '<li dir="auto">' + escHtml(e) + '</li>'; }).join('') + '</ul>';
  } else {
    html += '<p class="muted">' + escHtml(LABELS.noExamples) + '</p>';
  }
  html += '</div>';
  html += '<div class="block"><h5>' + escHtml(LABELS.sourceRef) + '</h5><p dir="auto">' +
    (item.sourceRef ? escHtml(item.sourceRef) : '<span class="muted">' + escHtml(LABELS.noCitation) + '</span>') + '</p></div>';
  drawerContent.innerHTML = html;
  drawer.classList.add('open');
  overlay.classList.add('open');
}
document.querySelectorAll('.term').forEach(function (el) {
  el.addEventListener('click', function () { openTerm(el.getAttribute('data-term')); });
});
document.getElementById('drawer-close').addEventListener('click', closeDrawer);
overlay.addEventListener('click', closeDrawer);
document.addEventListener('keydown', function (e) { if (e.key === 'Escape') closeDrawer(); });
''';
  } else {
    body.writeln('<div id="term-tip" class="term-tip"></div>');
    bodyExtra = '';
    script = '''
const GLOSSARY = ${jsonForScript(_glossaryJson(glossary))};
const LABELS = $labels;
$_escScript
$_searchScript
var tip = document.getElementById('term-tip');
function showTip(el, key) {
  var item = GLOSSARY[key];
  if (!tip || !item) return;
  var html = '<h4>' + escHtml(item.term) + '</h4><p>' + escHtml(item.definition) + '</p>';
  if (item.sourceRef) html += '<p class="muted small">' + escHtml(LABELS.sourceRef) + ': ' + escHtml(item.sourceRef) + '</p>';
  tip.innerHTML = html;
  tip.classList.add('open');
  var rect = el.getBoundingClientRect();
  tip.style.left = Math.min(window.innerWidth - 340, Math.max(8, rect.left)) + 'px';
  tip.style.top = Math.min(window.innerHeight - 140, rect.bottom + 8) + 'px';
}
document.querySelectorAll('.term').forEach(function (el) {
  el.addEventListener('click', function (e) {
    e.stopPropagation();
    var key = el.getAttribute('data-term');
    if (tip.classList.contains('open') && tip.dataset.term === key) {
      tip.classList.remove('open');
      return;
    }
    tip.dataset.term = key;
    showTip(el, key);
  });
});
document.addEventListener('click', function () { if (tip) tip.classList.remove('open'); });
''';
  }

  return buildHtmlDocument(
    title: summary.title,
    languageCode: languageCode,
    strings: strings,
    bodyHtml: '<style>$_glossaryStyles</style>\n${body.toString()}$bodyExtra',
    script: script,
    pageType: studyGuide ? 'study-guide' : 'summary',
  );
}

String buildOutlineHtml({
  required SummaryArtifact outline,
  required String languageCode,
}) {
  final strings = ExportHtmlStrings.forLanguage(languageCode);
  final body = StringBuffer()
    ..writeln(
      '<div class="title-block"><h1>${escapeHtml(outline.title)}</h1>'
      '<span class="chip">${escapeHtml(strings.outline)}</span></div>',
    )
    ..writeln(
      '<div class="row" style="padding:0 2px 12px">'
      '<button type="button" id="expand-all" class="btn small">${escapeHtml(strings.expandAll)}</button>'
      '<button type="button" id="collapse-all" class="btn small">${escapeHtml(strings.collapseAll)}</button>'
      '</div>',
    )
    ..writeln(
      '<div class="search-row"><input id="filter" type="text" '
      'placeholder="${escapeHtml(strings.filterBranches)}" '
      'aria-label="${escapeHtml(strings.filterBranches)}"></div>',
    )
    ..writeln('<div id="tree" class="stack">');

  for (var i = 0; i < outline.sections.length; i++) {
    final section = outline.sections[i];
    body
      ..writeln('<div class="branch glass" data-branch="$i">')
      ..writeln(
        '<button type="button" class="branch-head">'
        '<span class="caret">▾</span>'
        '<span class="branch-title">${escapeHtml(section.heading)}</span>'
        '<span class="chip">${section.bullets.length}</span>'
        '</button>',
      )
      ..writeln('<ul class="branch-children">');
    for (final bullet in section.bullets) {
      body.writeln(
        '<li><span class="leaf-dot">•</span><span>${escapeHtml(bullet)}</span></li>',
      );
    }
    body.writeln('</ul></div>');
  }
  body
    ..writeln('</div>')
    ..writeln(
      '<p id="no-results" class="muted hidden" style="padding:24px;text-align:center">'
      '${escapeHtml(strings.noResults)}</p>',
    );

  const css = r'''
.branch { overflow: hidden; }
.branch-head {
  width: 100%; appearance: none; border: 0; background: transparent; color: var(--text);
  font: inherit; font-weight: 650; font-size: 16px; cursor: pointer;
  display: flex; align-items: center; gap: 8px; padding: 14px 16px; text-align: start;
}
.branch-title { flex: 1; }
.caret { color: var(--accent); transition: transform .18s ease; display: inline-block; }
.branch.collapsed .caret { transform: rotate(-90deg); }
[dir="rtl"] .branch.collapsed .caret { transform: rotate(90deg); }
.branch-children { margin: 0; padding: 0 16px 14px 18px; list-style: none; display: flex; flex-direction: column; gap: 7px; }
[dir="rtl"] .branch-children { padding: 0 18px 14px 16px; }
.branch-children li { display: flex; gap: 8px; align-items: flex-start; }
.branch.collapsed .branch-children { display: none; }
.branch.hidden { display: none; }
.branch-children li.hidden { display: none; }
.leaf-dot { color: var(--accent); flex: 0 0 auto; }
.hidden { display: none !important; }
''';

  const script = r'''
var branches = Array.prototype.slice.call(document.querySelectorAll('.branch'));
branches.forEach(function (branch) {
  var head = branch.querySelector('.branch-head');
  if (head) head.addEventListener('click', function () { branch.classList.toggle('collapsed'); });
});
document.getElementById('expand-all').addEventListener('click', function () {
  branches.forEach(function (b) { b.classList.remove('collapsed'); });
});
document.getElementById('collapse-all').addEventListener('click', function () {
  branches.forEach(function (b) { b.classList.add('collapsed'); });
});
var filter = document.getElementById('filter');
var noResults = document.getElementById('no-results');
function applyFilter() {
  var q = ((filter && filter.value) || '').trim().toLowerCase();
  var visible = 0;
  branches.forEach(function (branch) {
    var matched = 0;
    branch.querySelectorAll('li').forEach(function (li) {
      var hit = !q || li.textContent.toLowerCase().indexOf(q) !== -1;
      li.classList.toggle('hidden', !hit);
      if (hit) matched++;
    });
    var headHit = !q || branch.querySelector('.branch-title').textContent.toLowerCase().indexOf(q) !== -1;
    var show = !q || headHit || matched > 0;
    branch.classList.toggle('hidden', !show);
    if (q && show) branch.classList.remove('collapsed');
    if (show) visible++;
  });
  if (noResults) noResults.classList.toggle('hidden', visible > 0);
}
if (filter) filter.addEventListener('input', applyFilter);
''';

  return buildHtmlDocument(
    title: outline.title,
    languageCode: languageCode,
    strings: strings,
    bodyHtml: '<style>$css</style>\n${body.toString()}',
    script: script,
    pageType: 'outline',
  );
}
