"use strict";

const element = (id) => document.getElementById(id);
const lobby = element("lobby");
const operation = element("operation");
const mission = element("mission");
const answer = element("answer");
const form = element("answer-form");
const feedback = element("feedback");
const error = element("error");
const outcomes = { correct: "Doğru ve zamanında", late: "Doğru fakat geç", wrong: "Yanlış" };
const statuses = { completed: "Operasyon tamamlandı", failed: "Operasyon başarısız", abandoned: "Operasyondan ayrıldın" };
const players = { bored: "Sıkıldı", flow: "Akışta", overwhelmed: "Bunaldı", other: "Hiçbiri" };
const labels = { medium: "Sabit orta", high: "Sabit zor", adaptive: "Adaptif" };
let screen;
let mode;
let busy = false;
let reveal = 0;
let interval = 0;

function node(tag, content, className) {
  const item = document.createElement(tag);
  if (content !== undefined) item.textContent = content;
  if (className) item.className = className;
  return item;
}

function format(value, precision = 1) {
  return Number(value).toLocaleString("tr-TR", { maximumFractionDigits: precision });
}

function percent(value) {
  return value == null ? "—" : "%" + format(value);
}

function stat(label, value) {
  const item = node("div", undefined, "stat");
  item.append(node("span", label), node("strong", value));
  return item;
}

function meter(label, value, className) {
  const container = node("div", undefined, className);
  const line = node("div");
  line.append(node("span", label), node("strong", percent(value)));
  container.append(line);
  if (value == null) return container;
  const bar = node("progress");
  bar.max = 100;
  bar.value = value;
  bar.setAttribute("aria-label", label);
  container.append(bar);
  return container;
}

async function request(path, payload) {
  const config = payload === undefined ? {} : {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload)
  };
  const response = await fetch(path, config);
  const data = await response.json();
  if (!response.ok) throw new Error(data.message);
  return data;
}

function displayError(message = "") {
  error.textContent = message;
  error.hidden = !message;
}

function stopClock() {
  clearTimeout(reveal);
  clearInterval(interval);
}

function startTask(task) {
  const isCode = task.kind === "code";
  element("task-label").textContent = `GÖREV ${task.number} / 6`;
  const label = element("task-title");
  label.textContent = isCode ? "Erişim kodu" : "Örüntüyü tamamla";
  element("hint").textContent = task.hint;
  const prompt = element("prompt");
  prompt.textContent = task.prompt;
  answer.value = "";
  form.hidden = isCode;
  label.focus();

  const startAnswerClock = () => {
    if (isCode) prompt.textContent = "• ".repeat(task.prompt.length).trimEnd();
    form.hidden = false;
    const startedAt = performance.now();
    const timer = element("timer");
    timer.textContent = `Hedef ${task.seconds} sn`;
    interval = setInterval(() => {
      const remaining = task.seconds - (performance.now() - startedAt) / 1000;
      timer.textContent = remaining > 0 ? `Hedef ${Math.ceil(remaining)} sn` : "Hedef süre aşıldı";
    }, 200);
    answer.focus();
  };

  if (isCode) {
    element("timer").textContent = `Ezberle · ${task.reveal_seconds} sn`;
    reveal = setTimeout(startAnswerClock, task.reveal_seconds * 1000);
  } else {
    startAnswerClock();
  }
}

function showDecision(decision) {
  const panel = element("analysis");
  if (!decision) {
    panel.replaceChildren(node("p", mode === "adaptive" ? "İlk değerlendirme ikinci görevden sonra gelir." : "Sabit zorluk · model değerlendirmesi kapalı."));
    return;
  }

  const messages = {
    applied: `Model kararı: ${players[decision.choice]}`,
    other: "Hiçbiri · zorluk korundu.",
    uncertain: "Düşük güven · zorluk korundu.",
    error: "Geçerli karar alınamadı · zorluk korundu."
  };
  panel.replaceChildren(
    node("p", `${decision.task}. görev sonrası · Seviye ${decision.before} → ${decision.after}`),
    node("strong", messages[decision.status])
  );
  if (decision.probabilities) {
    Object.entries(decision.probabilities).forEach(([id, probability]) => {
      panel.append(meter(players[id], probability * 100, "progress-row"));
    });
    panel.append(node("p", `API kararı ${format(decision.latency_ms)} ms`));
  } else if (decision.message) {
    panel.append(node("p", decision.message));
  }
}

function showReport(report) {
  mission.hidden = true;
  element("quit").hidden = true;
  element("report").hidden = false;
  const reportTitle = element("report-title");
  reportTitle.textContent = statuses[report.status];
  const count = (status) => report.attempts.filter((attempt) => attempt.outcome === status).length;
  element("report-stats").replaceChildren(
    stat("Doğru / Yanlış / Geç", `${count("correct")} / ${count("wrong")} / ${count("late")}`),
    stat("Seviye", `${report.initial_level} → ${report.level}`),
    stat("Ortalama cevap", report.average_seconds == null ? "—" : `${format(report.average_seconds * 1000)} ms`),
    stat("Hiçbiri / Düşük güven", `${report.decisions.filter((item) => item.status === "other").length} / ${report.decisions.filter((item) => item.status === "uncertain").length}`)
  );
  element("report-history").textContent = report.attempts.length
    ? `Görev seviyeleri: ${report.attempts.map((attempt) => attempt.level).join(" → ")}` : "";
  const history = element("report-decisions");
  history.hidden = !report.decisions.length;
  history.replaceChildren(...report.decisions.map((decision) => {
    const latency = decision.latency_ms == null ? "Süre yok" : `${format(decision.latency_ms)} ms`;
    const result = decision.status === "applied" ? players[decision.choice] :
      { other: "Hiçbiri", uncertain: "Düşük güven", error: "API hatası" }[decision.status];
    return node("li", `Görev ${decision.task} · ${result} · ${decision.before} → ${decision.after} · ${latency}`);
  }));
  reportTitle.focus();
}

function render(data) {
  stopClock();
  screen = data;
  lobby.hidden = true;
  operation.hidden = false;
  const report = data.report;
  element("mission-grid").classList.toggle("finished", !data.task);
  element("stats").replaceChildren(
    stat("Zorluk", `${report.level} / 5`), stat("Can", `${report.lives} / 3`),
    stat("XP", report.xp), stat("İlerleme", `${report.attempts.length} / 6`)
  );
  element("operation-progress").value = report.attempts.length;
  if (data.last_attempt) {
    const last = data.last_attempt;
    feedback.dataset.outcome = last.outcome;
    feedback.textContent = `Önceki görev: ${outcomes[last.outcome]} · ${format(last.seconds * 1000)} ms`;
  }
  feedback.hidden = !data.last_attempt;
  showDecision(report.decisions.at(-1));
  if (data.task) {
    mission.hidden = false;
    element("quit").hidden = false;
    element("report").hidden = true;
    startTask(data.task);
  } else {
    showReport(report);
  }
}

async function play(selectedMode) {
  if (busy) return;
  mode = selectedMode;
  busy = true;
  displayError();
  try {
    render(await request("/api/play", { mode }));
  } catch (failure) {
    displayError(failure.message);
  } finally {
    busy = false;
  }
}

async function send(payload) {
  if (busy || !screen?.task) return;
  busy = true;
  displayError();
  stopClock();
  [...form.elements].forEach((control) => { control.disabled = true; });
  const waitingForModel = mode === "adaptive" && [2, 4].includes(screen.task.number) && !payload.quit;
  element("timer").textContent = waitingForModel ? "System 1 değerlendiriyor…" : "İşleniyor…";
  try {
    render(await request(`/api/play/${screen.id}`, payload));
  } catch (failure) {
    displayError(failure.message);
    element("timer").textContent = `Hedef ${screen.task.seconds} sn`;
  } finally {
    busy = false;
    [...form.elements].forEach((control) => { control.disabled = false; });
    if (!form.hidden && !mission.hidden) answer.focus();
  }
}

async function loadExperiment() {
  try {
    const { experiment } = await request("/api/experiment");
    if (!experiment) {
      element("experiment-date").textContent = "Kayıtlı deney yok.";
      return;
    }
    const date = new Date(experiment.measured_at);
    element("experiment-date").textContent = "Sentetik oyuncular · " + date.toLocaleDateString("tr-TR", { timeZone: "Europe/Istanbul" });
    element("experiment-cards").replaceChildren(...Object.entries(experiment.summary).map(([condition, result]) => {
      const card = node("article", undefined, "card");
      card.append(
        node("h3", labels[condition]),
        node("p", `${result.runs} koşu · ${result.attempted} görev`),
        meter("Dengeli meydan okuma", result.challenge_pct, "metric"),
        meter("Gönüllü ayrılma", result.dropout_pct, "metric"),
        meter("Tamamlama", result.completion_pct, "metric")
      );
      if (result.decision_ms != null) card.append(node("p", `API ortalaması ${format(result.decision_ms)} ms · ${result.valid_decisions} karar`));
      return card;
    }));
  } catch (failure) {
    element("experiment-date").textContent = "Deney kaydı okunamadı.";
  }
}

document.querySelectorAll("[data-mode]").forEach((button) => {
  button.addEventListener("click", () => play(button.dataset.mode));
});
form.addEventListener("submit", (event) => {
  event.preventDefault();
  if (!form.hidden && screen?.task) send({ number: screen.task.number, answer: answer.value });
});
element("quit").addEventListener("click", () => send({ quit: true }));
element("restart").addEventListener("click", () => {
  operation.hidden = true;
  lobby.hidden = false;
  lobby.querySelector("button").focus();
});
element("presentation").addEventListener("click", (event) => {
  const enabled = document.body.classList.toggle("presentation");
  event.currentTarget.setAttribute("aria-pressed", String(enabled));
});
loadExperiment();
