const get = (s) => document.querySelector(s);
const isPhone =
  /iPhone|iPad|Android/.test(navigator.userAgent) ||
  (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
get("#phone").hidden = !isPhone;
function showMethod() {
  const requested = location.hash.slice(1);
  const method = ["windows", "mac", "xcode"].includes(requested)
    ? requested
    : document.body.dataset.method ||
      (/Win/.test(navigator.platform) ? "windows" : "mac");
  document.body.dataset.method = method;
  get("#side").hidden = method === "xcode";
  get("#source").hidden = method !== "xcode";
  for (const link of document.querySelectorAll("nav a")) {
    if (link.hash === "#" + method) link.setAttribute("aria-current", "page");
    else link.removeAttribute("aria-current");
  }
  const src = method === "windows" ? "/windows.png" : "/sideload.png";
  get("#screen").href = get("#screen img").src = src;
  if (method === requested && window.scrollY > get("nav").offsetTop)
    get("nav").scrollIntoView();
}
showMethod();
addEventListener("hashchange", showMethod);
function copy(button, text) {
  const label = button.textContent;
  button.onclick = async () => {
    try {
      await navigator.clipboard.writeText(text);
      button.textContent = "Copied ✓";
      setTimeout(() => (button.textContent = label), 2000);
    } catch {
      window.prompt("Copy this text", text);
    }
  };
}
copy(get("#copy"), get("#setup").textContent);
copy(get("#copyLink"), "https://superdream.app/install");

const repo = "achimala/superdream";
async function release() {
  const box = get("#release");
  try {
    const response = await fetch(
      "https://api.github.com/repos/" + repo + "/releases?per_page=100",
      { credentials: "omit", signal: AbortSignal.timeout(8000) },
    );
    if (!response.ok) throw Error();
    for (const row of await response.json()) {
      if (
        row.draft !== false ||
        !row.published_at ||
        !/^app-v\d+\.\d+\.\d+(-beta\.\d+)?$/.test(row.tag_name)
      )
        continue;
      const version = row.tag_name.slice(5);
      const name = "superdream-" + version + ".ipa";
      const base =
        "https://github.com/" +
        repo +
        "/releases/download/" +
        row.tag_name +
        "/";
      if (
        !row.assets.some(
          (a) => a.name === name && a.state === "uploaded" && a.size > 0,
        )
      )
        continue;
      box.innerHTML =
        "<strong>First, save the IPA on your computer.</strong>" +
        "<p>Keep it as a single file in Downloads. You’ll drag it into Sideloadly below.</p>" +
        '<a class="action" href="' +
        base +
        name +
        '">Download ' +
        (row.prerelease ? "beta " : "") +
        version +
        " · IPA ↓</a> " +
        '<a href="https://github.com/' +
        repo +
        "/releases/tag/" +
        row.tag_name +
        '">Release notes ↗</a>';
      return;
    }
    if (!location.hash && document.body.dataset.method === "mac") {
      document.body.dataset.method = "xcode";
      showMethod();
    }
    box.innerHTML =
      "<strong>The IPA download isn’t public yet.</strong>" +
      "<p>Windows users will need to wait. You can install now on an Apple silicon Mac with Xcode.</p>" +
      '<a class="action" href="#xcode">Use the Xcode guide →</a>' +
      "<p>Preview the steps below for when the IPA arrives.</p>";
  } catch {
    box.innerHTML =
      "<strong>Couldn’t check for an iPhone download.</strong>" +
      '<p>Open <a href="https://github.com/achimala/superdream/releases">GitHub Releases ↗</a> on your computer. Look for a superdream release with an <strong>.ipa</strong> under Assets. Skip graphics and ZIP files. If there’s no IPA, use <a href="#xcode">Mac + Xcode</a> or check back later.</p>';
  }
}
release();
