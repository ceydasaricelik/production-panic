"use strict";

const element = (id) => document.getElementById(id);
const lobby = element("lobby");
const incident = element("incident");
const incidentDetails = element("incident-details");
const report = element("report");
const stopped = element("stopped");
const activity = element("activity");
const error = element("error");
const options = element("options");
let busy = false;

function node(tag, text, className) {
  const item = document.createElement(tag);
  if (text !== undefined) item.textContent = text;
  if (className) item.className = className;
  return item;
}

async function request(path, body) {
  const config = body === undefined ? {} : {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body)
  };
  const response = await fetch(path, config);
  if (!response.headers.get("content-type")?.startsWith("application/json")) {
    throw new Error("Yerel sunucudan geçerli yanıt alınamadı.");
  }
  const data = await response.json();
  if (!response.ok) throw new Error(data.message);
  return data;
}

function displayError(message = "") {
  error.textContent = message;
  error.hidden = !message;
}

function setBusy(message = "") {
  busy = Boolean(message);
  activity.textContent = message;
  activity.hidden = !busy;
  document.querySelectorAll("#lobby button, #options button").forEach((button) => {
    button.disabled = busy;
  });
}

function splitDescription(description) {
  const divider = description.indexOf(" — ");
  return divider === -1 ? [description, ""] : [description.slice(0, divider), description.slice(divider + 3)];
}

async function loadScenarios() {
  try {
    const { scenarios } = await request("/api/scenarios");
    element("scenarios").replaceChildren(...scenarios.map((scenario) => {
      const card = node("button", undefined, "scenario");
      card.type = "button";
      const arrow = node("span", "↗", "arrow");
      arrow.setAttribute("aria-hidden", "true");
      card.append(node("strong", scenario.title), arrow, node("span", scenario.intent, "description"));
      card.addEventListener("click", () => startRound({ scenario_id: scenario.id }));
      return card;
    }));
  } catch (failure) {
    displayError(failure.message);
  }
}

function setStep(index) {
  Array.from(element("steps").children).forEach((item, position) => {
    item.classList.toggle("done", position < index);
    if (position === index) item.setAttribute("aria-current", "step");
    else item.removeAttribute("aria-current");
  });
}

function showIncident(scenario) {
  element("incident-title").textContent = scenario.title;
  element("incident-context").textContent = scenario.context;
  element("incident-intent").textContent = scenario.intent;
  const telemetry = [
    ["Yanıt süresi", /([\d.]+\s*ms)\b/i],
    ["CPU", /CPU\s*(%\d+)/i],
    ["RAM", /RAM\s*(%\d+)/i],
    ["Tekrarlanan sorgular", /sorgularının\s*(%\d+)/i]
  ];
  const metrics = element("metrics");
  metrics.replaceChildren();
  for (const [label, pattern] of telemetry) {
    const value = scenario.context.match(pattern)?.[1];
    if (!value) continue;
    const metric = node("div");
    metric.append(node("dt", label), node("dd", value));
    metrics.append(metric);
  }
  metrics.hidden = !metrics.childElementCount;
}

function showStep(data) {
  lobby.hidden = true;
  incident.hidden = false;
  incidentDetails.hidden = false;
  report.hidden = true;
  setStep(data.step);
  showIncident(data.incident);
  element("stage-label").textContent = data.label;
  const stageTitle = element("stage-title");
  stageTitle.textContent = data.question;
  options.replaceChildren(...data.options.map((option) => {
    const button = node("button", undefined, option.id === "other" ? "option other" : "option");
    button.type = "button";
    const [title, description] = splitDescription(option.description);
    button.append(node("strong", title), node("span", description));
    button.addEventListener("click", () => choose(data.id, data.step, option.id));
    return button;
  }));
  stageTitle.focus();
}

function format(value, digits) {
  return Number(value).toLocaleString("tr-TR", { minimumFractionDigits: digits, maximumFractionDigits: digits });
}

function stat(label, value) {
  const card = node("div", undefined, "panel stat");
  card.append(node("p", label), node("strong", value));
  return card;
}

function stageCard(stage) {
  const card = node("section", undefined, "panel stage-card");
  const selected = stage.options.find((option) => option.id === stage.user_choice);
  card.append(
    node("h3", stage.label),
    node("p", `Sen: ${selected.name} (%${format(selected.probability * 100, 2)})`),
    node("p", `Puan ${format(stage.score, 2)}/10 · Ceza ${format(stage.penalty, 2)} · ${format(stage.latency_ms, 1)} ms`)
  );
  const list = node("ul");
  stage.options.forEach((option, index) => {
    const row = node("li");
    const label = index < 2 ? `Model ${index + 1} · ${option.name}` : option.name;
    const header = node("div");
    header.append(node("span", label), node("strong", `%${format(option.probability * 100, 2)}`));
    const bar = node("progress");
    bar.max = 1;
    bar.value = option.probability;
    bar.setAttribute("aria-label", label);
    row.append(header, bar);
    list.append(row);
  });
  card.append(list);
  return card;
}

function showReport(data) {
  setStep(3);
  incidentDetails.hidden = true;
  report.hidden = false;
  element("report-incident").textContent = `INCIDENT REPORT · ${data.incident.title}`;
  element("report-summary").replaceChildren(
    stat("Uyum puanı", `${format(data.score, 2)} / 30`),
    stat("Toplam ceza", format(data.penalty, 2)),
    stat("Unvan", data.title),
    stat("Toplam / ortalama API süresi", `${format(data.latency_ms, 1)} / ${format(data.average_latency_ms, 1)} ms`)
  );
  element("report-model").textContent = `Karar modeli: ${data.models.join(", ")}`;
  element("stage-results").replaceChildren(...data.stages.map(stageCard));
  element("benchmark").textContent = data.benchmark;
  element("principle").textContent = `TRIZ · ${data.principle}`;
  element("risk").textContent = data.risk;
  element("report-title").focus();
}

function showStopped(message) {
  lobby.hidden = true;
  incident.hidden = true;
  stopped.hidden = false;
  element("stop-reason").textContent = message;
  element("stopped-title").focus();
}

async function startRound(payload) {
  if (busy) return;
  displayError();
  setBusy("Senaryo açılıyor…");
  try {
    showStep(await request("/api/rounds", payload));
  } catch (failure) {
    displayError(failure.message);
  } finally {
    setBusy();
  }
}

async function choose(id, step, choice) {
  if (busy) return;
  displayError();
  setBusy("Model yanıtı bekleniyor…");
  try {
    const data = await request(`/api/rounds/${id}/choice`, { step, choice });
    if (data.status === "decision") showStep(data);
    else if (data.status === "report") showReport(data.report);
    else showStopped(data.message);
  } catch (failure) {
    showStopped(failure.message);
  } finally {
    setBusy();
  }
}

element("intent-form").addEventListener("submit", (event) => {
  event.preventDefault();
  const intent = element("intent").value.trim();
  if (!intent) {
    displayError("Boş olmayan bir niyet gir.");
    return;
  }
  startRound({ intent });
});
document.querySelectorAll(".restart").forEach((button) => {
  button.addEventListener("click", () => {
    incident.hidden = true;
    stopped.hidden = true;
    lobby.hidden = false;
    displayError();
    (element("scenarios").firstElementChild ?? element("intent")).focus();
  });
});
loadScenarios();
