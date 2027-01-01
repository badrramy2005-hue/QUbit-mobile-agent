import '../../features/studio/domain/studio_models.dart';
import 'html_common.dart';

String buildFlashcardsHtml({
  required FlashcardDeck deck,
  required String languageCode,
}) {
  final strings = ExportHtmlStrings.forLanguage(languageCode);
  final cardsJson = deck.cards
      .map((c) => {'front': c.front, 'back': c.back})
      .toList();

  final body = '''
<div class="title-block">
  <h1>${escapeHtml(deck.title)}</h1>
  <span class="chip">${escapeHtml(strings.flashcards)}</span>
</div>
<div class="row" style="justify-content:space-between;padding:0 2px 12px">
  <div class="row">
    <span class="chip" id="know-count">${escapeHtml(strings.knowCount)}: 0</span>
    <span class="chip" id="review-count">${escapeHtml(strings.reviewCount)}: 0</span>
  </div>
  <span class="muted small" id="progress"></span>
</div>
<div class="stage" id="stage">
  <div class="flip-card" id="flip-card" tabindex="0" role="button" aria-label="${escapeHtml(strings.flip)}">
    <div class="flip-inner" id="flip-inner">
      <div class="face front glass">
        <span class="face-tag">${escapeHtml(strings.flashcards)}</span>
        <div class="face-text" id="front-text" dir="auto"></div>
        <span class="muted small">${escapeHtml(strings.flip)}</span>
      </div>
      <div class="face back glass">
        <span class="face-tag">${escapeHtml(strings.definition)}</span>
        <div class="face-text" id="back-text" dir="auto"></div>
      </div>
    </div>
  </div>
</div>
<div class="row" style="justify-content:center;padding-top:14px">
  <button class="btn" id="prev" type="button">${escapeHtml(strings.previous)}</button>
  <button class="btn primary" id="flip" type="button">${escapeHtml(strings.flip)}</button>
  <button class="btn" id="next" type="button">${escapeHtml(strings.next)}</button>
</div>
<div class="row" style="justify-content:center;padding-top:10px">
  <button class="btn" id="know" type="button">${escapeHtml(strings.know)}</button>
  <button class="btn" id="review" type="button">${escapeHtml(strings.reviewAgain)}</button>
</div>
<p class="muted small" style="text-align:center;padding-top:12px">${escapeHtml(strings.tapHint)}</p>
''';

  const css = r'''
.stage { display: flex; justify-content: center; padding: 10px 0 4px; perspective: 1200px; }
.flip-card {
  width: min(640px, 100%); height: 300px; cursor: pointer;
  perspective: 1200px; outline: none;
}
.flip-inner {
  position: relative; width: 100%; height: 100%;
  transform-style: preserve-3d; transition: transform .5s cubic-bezier(.2,.8,.2,1);
}
.flip-card.flipped .flip-inner { transform: rotateY(180deg); }
.face {
  position: absolute; inset: 0; backface-visibility: hidden; -webkit-backface-visibility: hidden;
  display: flex; flex-direction: column; justify-content: center; align-items: center;
  padding: 28px; text-align: center; gap: 14px; overflow: auto;
  background: var(--surface-2);
}
.face.back { transform: rotateY(180deg); }
.face-tag { font-size: 11px; letter-spacing: .08em; text-transform: uppercase; color: var(--muted); }
.face-text { font-size: 21px; font-weight: 600; line-height: 1.45; white-space: pre-wrap; }
@media (max-width: 560px) {
  .flip-card { height: 250px; }
  .face-text { font-size: 18px; }
}
''';

  final script = '''
const CARDS = ${jsonForScript(cardsJson)};
const L = ${jsonForScript({
    'cardOf': strings.cardOf,
    'knowCount': strings.knowCount,
    'reviewCount': strings.reviewCount,
  })};
var index = 0;
var know = 0;
var review = 0;
var flipped = false;
var cardEl = document.getElementById('flip-card');
var innerEl = document.getElementById('flip-inner');
var frontEl = document.getElementById('front-text');
var backEl = document.getElementById('back-text');
var progressEl = document.getElementById('progress');
var knowEl = document.getElementById('know-count');
var reviewEl = document.getElementById('review-count');
function render() {
  if (!CARDS.length) return;
  if (index < 0) index = 0;
  if (index >= CARDS.length) index = CARDS.length - 1;
  var card = CARDS[index];
  frontEl.textContent = card.front;
  backEl.textContent = card.back;
  flipped = false;
  cardEl.classList.remove('flipped');
  progressEl.textContent = L.cardOf.replace('{current}', index + 1).replace('{total}', CARDS.length);
  knowEl.textContent = L.knowCount + ': ' + know;
  reviewEl.textContent = L.reviewCount + ': ' + review;
}
function flip() {
  flipped = !flipped;
  cardEl.classList.toggle('flipped', flipped);
}
function go(delta) {
  index = (index + delta + CARDS.length) % CARDS.length;
  render();
}
cardEl.addEventListener('click', flip);
document.getElementById('flip').addEventListener('click', flip);
document.getElementById('prev').addEventListener('click', function () { go(-1); });
document.getElementById('next').addEventListener('click', function () { go(1); });
document.getElementById('know').addEventListener('click', function () {
  know++; if (CARDS.length > 1) { index = (index + 1) % CARDS.length; } render();
});
document.getElementById('review').addEventListener('click', function () {
  review++; if (CARDS.length > 1) { index = (index + 1) % CARDS.length; } render();
});
document.addEventListener('keydown', function (e) {
  if (e.target && /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return;
  if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); flip(); }
  else if (e.key === 'ArrowRight') { go(1); }
  else if (e.key === 'ArrowLeft') { go(-1); }
});
render();
''';

  return buildHtmlDocument(
    title: deck.title,
    languageCode: languageCode,
    strings: strings,
    bodyHtml: '<style>$css</style>\n$body',
    script: script,
    pageType: 'flashcards',
  );
}

String buildQuizHtml({
  required QuizArtifact quiz,
  required String languageCode,
}) {
  final strings = ExportHtmlStrings.forLanguage(languageCode);
  final questionsJson = quiz.questions
      .map(
        (q) => {
          'type': q.type == QuizQuestionType.mcq ? 'mcq' : 'true_false',
          'question': q.question,
          'options': q.options,
          'correctIndex': q.correctIndex,
          'correctBool': q.correctBool,
          'rationale': q.rationale,
        },
      )
      .toList();

  final body = '''
<div class="title-block">
  <h1>${escapeHtml(quiz.title)}</h1>
  <span class="chip">${escapeHtml(strings.quiz)}</span>
</div>
<div id="quiz" class="stack"></div>
<div class="glass" id="summary" style="display:none;padding:18px;margin-top:14px">
  <div class="row" style="justify-content:space-between">
    <div>
      <div class="muted small">${escapeHtml(strings.score)}</div>
      <div id="score-text" style="font-size: 26px; font-weight: 700"></div>
    </div>
    <div class="row">
      <button type="button" class="btn" id="retry-missed">${escapeHtml(strings.retryMissed)}</button>
    </div>
  </div>
</div>
<div class="row" style="justify-content:flex-end;padding-top:14px">
  <button type="button" class="btn primary" id="show-score">${escapeHtml(strings.showScore)}</button>
</div>
''';

  const css = r'''
.q-card { padding: 16px; }
.q-head { display: flex; align-items: center; gap: 8px; margin-bottom: 8px; }
.q-num { font-size: 12px; color: var(--muted); }
.q-text { font-size: 17px; font-weight: 600; margin-bottom: 12px; white-space: pre-wrap; }
.opts { display: flex; flex-direction: column; gap: 8px; }
.opt {
  text-align: start; appearance: none; width: 100%;
  border: 1px solid var(--border); background: var(--surface-2); color: var(--text);
  padding: 11px 14px; border-radius: 14px; font: inherit; cursor: pointer;
  transition: border-color .15s ease, background .15s ease, transform .1s ease;
}
.opt:hover { border-color: var(--accent); }
.opt:active { transform: scale(.99); }
.opt.selected { border-color: var(--accent); background: color-mix(in srgb, var(--accent) 18%, transparent); }
.opt.correct { border-color: var(--accent-2); background: color-mix(in srgb, var(--accent-2) 18%, transparent); }
.opt.wrong { border-color: var(--danger); background: color-mix(in srgb, var(--danger) 16%, transparent); }
.opt:disabled { cursor: default; }
.result { margin-top: 10px; padding: 10px 12px; border-radius: 12px; font-size: 14px; }
.result.correct { background: color-mix(in srgb, var(--accent-2) 16%, transparent); border: 1px solid var(--accent-2); }
.result.wrong { background: color-mix(in srgb, var(--danger) 14%, transparent); border: 1px solid var(--danger); }
.result .badge { font-weight: 700; display: block; margin-bottom: 4px; }
''';

  final script = '''
const QUESTIONS = ${jsonForScript(questionsJson)};
const L = ${jsonForScript({
    'questionOf': strings.questionOf,
    'correct': strings.correct,
    'incorrect': strings.incorrect,
    'rationale': strings.rationale,
    'score': strings.score,
    'trueLabel': strings.trueLabel,
    'falseLabel': strings.falseLabel,
  })};
var state = QUESTIONS.map(function () { return { selected: null, checked: false }; });
var quizEl = document.getElementById('quiz');
var summaryEl = document.getElementById('summary');
var scoreText = document.getElementById('score-text');
function optionsFor(q) {
  if (q.type === 'true_false') {
    return [{ label: L.trueLabel, value: true }, { label: L.falseLabel, value: false }];
  }
  return (q.options || []).map(function (o, i) { return { label: o, value: i }; });
}
function isCorrect(q, value) {
  if (q.type === 'true_false') return value === q.correctBool;
  return value === q.correctIndex;
}
function answeredCount() {
  return state.filter(function (s) { return s.checked; }).length;
}
function correctCount() {
  return QUESTIONS.reduce(function (acc, q, i) {
    return acc + (state[i].checked && isCorrect(q, state[i].selected) ? 1 : 0);
  }, 0);
}
function render() {
  quizEl.innerHTML = '';
  QUESTIONS.forEach(function (q, qi) {
    var st = state[qi];
    if (st.hidden) return;
    var card = document.createElement('div');
    card.className = 'q-card glass';
    var head = document.createElement('div');
    head.className = 'q-head';
    var num = document.createElement('span');
    num.className = 'chip q-num';
    num.textContent = L.questionOf.replace('{current}', qi + 1).replace('{total}', QUESTIONS.length);
    head.appendChild(num);
    card.appendChild(head);
    var text = document.createElement('div');
    text.className = 'q-text';
    text.setAttribute('dir', 'auto');
    text.textContent = q.question;
    card.appendChild(text);
    var opts = document.createElement('div');
    opts.className = 'opts';
    optionsFor(q).forEach(function (opt) {
      var btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'opt';
      btn.setAttribute('dir', 'auto');
      btn.textContent = opt.label;
      if (st.checked) {
        btn.disabled = true;
        if (isCorrect(q, opt.value)) btn.classList.add('correct');
        else if (st.selected === opt.value) btn.classList.add('wrong');
      } else if (st.selected === opt.value) {
        btn.classList.add('selected');
      }
      btn.addEventListener('click', function () {
        if (st.checked) return;
        st.selected = opt.value;
        st.checked = true;
        render();
        if (answeredCount() === activeCount()) showSummary();
      });
      opts.appendChild(btn);
    });
    card.appendChild(opts);
    if (st.checked) {
      var ok = isCorrect(q, st.selected);
      var result = document.createElement('div');
      result.className = 'result ' + (ok ? 'correct' : 'wrong');
      result.innerHTML = '<span class="badge">' + (ok ? L.correct : L.incorrect) + '</span>' +
        '<div dir="auto">' + escHtml(L.rationale) + ': ' + escHtml(q.rationale || '') + '</div>';
      card.appendChild(result);
    }
    quizEl.appendChild(card);
  });
  if (activeCount() === 0) {
    quizEl.innerHTML = '<p class="muted" style="padding:18px;text-align:center">' + escHtml(L.correct) + '</p>';
  }
}
function activeCount() {
  return state.filter(function (s) { return !s.hidden; }).length;
}
function escHtml(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
    return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];
  });
}
function showSummary() {
  var total = activeCount();
  var score = 0;
  QUESTIONS.forEach(function (q, i) {
    if (!state[i].hidden && state[i].checked && isCorrect(q, state[i].selected)) score++;
  });
  scoreText.textContent = score + ' / ' + total;
  summaryEl.style.display = 'block';
}
document.getElementById('show-score').addEventListener('click', showSummary);
document.getElementById('retry-missed').addEventListener('click', function () {
  QUESTIONS.forEach(function (q, i) {
    if (state[i].checked && !isCorrect(q, state[i].selected)) {
      state[i].selected = null;
      state[i].checked = false;
    }
  });
  summaryEl.style.display = 'none';
  render();
});
render();
''';

  return buildHtmlDocument(
    title: quiz.title,
    languageCode: languageCode,
    strings: strings,
    bodyHtml: '<style>$css</style>\n$body',
    script: script,
    pageType: 'quiz',
  );
}
