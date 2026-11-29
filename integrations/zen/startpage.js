"use strict";

const defaults = [
  ["GitHub", "https://github.com/"],
  ["localhost:5173", "http://localhost:5173/"],
  ["localhost:3000", "http://localhost:3000/"],
  ["MDN", "https://developer.mozilla.org/"],
  ["Arch Wiki", "https://wiki.archlinux.org/"],
  ["Local Docs", "http://localhost:8000/"],
];

const storageKey = "chameleon-speed-dial-v1";
const dials = document.querySelector("#dials");
const editor = document.querySelector("#editor");
const nameInput = document.querySelector("#dial-name");
const addressInput = document.querySelector("#dial-url");
const remove = document.querySelector("#remove");
let editing = -1;

function address(value) {
  const text = value.trim();
  if (!text || /\s/.test(text)) return null;
  const explicit = /^https?:\/\//i.test(text);
  const local = /^(?:localhost|\d+\.\d+\.\d+\.\d+|\[[\da-f:]+\])(?:[:/?#]|$)/i.test(text);
  const domain = /^[\p{L}\d-]+(?:\.[\p{L}\d-]+)+(?:[:/?#]|$)/u.test(text);
  if (!explicit && !local && !domain) return null;
  try {
    return new URL(explicit ? text : (local ? "http://" : "https://") + text);
  } catch {
    return null;
  }
}

function loadDials() {
  try {
    const stored = JSON.parse(localStorage.getItem(storageKey));
    if (Array.isArray(stored)) {
      return stored.filter(entry => Array.isArray(entry) && typeof entry[0] === "string" &&
        typeof entry[1] === "string" && address(entry[1]));
    }
  } catch (error) {
    console.warn("Speed dial storage:", error);
  }
  return defaults.map(entry => [...entry]);
}

let shortcuts = loadDials();

function showEditor(index) {
  editing = index;
  const [name, url] = shortcuts[index] ?? ["", ""];
  document.querySelector("#editor-title").textContent = index < 0 ? "Add shortcut" : "Edit shortcut";
  nameInput.value = name;
  addressInput.value = url;
  addressInput.setCustomValidity("");
  remove.hidden = index < 0;
  editor.showModal();
}

function draw() {
  dials.replaceChildren();
  shortcuts.forEach(([name, href], index) => {
    const url = address(href);
    const item = document.createElement("li");
    const link = document.createElement("a");
    const label = document.createElement("strong");
    const host = document.createElement("small");
    link.href = url.href;
    link.title = "Right-click or press Shift+F10 to edit";
    label.textContent = name;
    host.textContent = url.host;
    link.append(label, host);
    link.addEventListener("contextmenu", event => {
      event.preventDefault();
      showEditor(index);
    });
    item.append(link);
    dials.append(item);
  });
}

function save() {
  localStorage.setItem(storageKey, JSON.stringify(shortcuts));
  editor.close();
  draw();
}

document.querySelector("#add").onclick = () => showEditor(-1);
document.querySelector("#cancel").onclick = () => editor.close();
addressInput.oninput = () => addressInput.setCustomValidity("");
remove.onclick = () => {
  shortcuts.splice(editing, 1);
  save();
};
document.querySelector("#edit-form").onsubmit = event => {
  event.preventDefault();
  const url = address(addressInput.value);
  if (!url) {
    addressInput.setCustomValidity("Enter an HTTP or HTTPS address.");
    addressInput.reportValidity();
    return;
  }
  shortcuts[editing < 0 ? shortcuts.length : editing] = [nameInput.value.trim(), url.href];
  save();
};
document.querySelector("#search").onsubmit = event => {
  event.preventDefault();
  const query = document.querySelector("#query").value.trim();
  if (!query) return;
  const url = address(query);
  if (url) location.href = url.href;
  else window.dispatchEvent(new CustomEvent("WebChannelMessageToChrome", {
    detail: JSON.stringify({ id: "chameleon-startpage", message: { query } }),
  }));
};
window.addEventListener("storage", event => {
  if (event.key === storageKey) {
    shortcuts = loadDials();
    draw();
  }
});

const clock = document.querySelector("#clock");
const date = document.querySelector("#date");
const timeFormat = new Intl.DateTimeFormat(undefined, {
  hour: "2-digit", minute: "2-digit", second: "2-digit", hourCycle: "h23",
});
const dateFormat = new Intl.DateTimeFormat(undefined, {
  weekday: "short", month: "short", day: "2-digit", year: "numeric",
});
function tick() {
  const now = new Date();
  const day = 1 + (Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) -
    Date.UTC(now.getFullYear(), 0, 1)) / 86400000;
  clock.textContent = timeFormat.format(now);
  clock.dateTime = now.toISOString();
  date.textContent = dateFormat.format(now) + " / DAY " + String(day).padStart(3, "0");
}
tick();
setInterval(tick, 1000);
draw();
