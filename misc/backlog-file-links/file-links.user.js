// ==UserScript==
// @name         Backlog.md: link file paths in Tickets
// @namespace    ticket-view
// @version      1.1.0
// @description  Opens files named under Documentation and in Ticket text in Backlog.md's own file viewer.
// @match        http://*/*
// @grant        none
// @noframes
// ==/UserScript==

// Backlog.md links file paths under References, but not under Documentation or
// in the text. Its viewer opens any project file that the address names as
// #file=<path>, so this only adds the links. Written against Backlog.md 2.1.1;
// if an update changes the page, the paths are plain text again.
(() => {
  "use strict";

  // This machine and the LAN only. A match pattern cannot name an address
  // range, so the browser starts the script on every http page and it stops
  // here. Addresses, not names: Backlog.md refuses data requests by host name.
  if (!/^(127|10|192\.168|172\.(1[6-9]|2\d|3[01]))(\.\d+)+$/.test(location.hostname)) return;

  // An open Ticket, as a page or as a panel. Nothing else has this attribute,
  // so the script does nothing on other pages served from these addresses.
  const TICKET = "[data-task-layer]";
  const CANDIDATES = [
    // Rows of Documentation. Rows that can be edited have a button.
    `${TICKET} li:not(:has(button)) > span > span:last-child`,
    // Inline code in rendered Markdown: description, plan, comments.
    `${TICKET} [data-color-mode] :not(pre) > code`,
  ].join(",");
  const MARK = "data-file-link";

  // What can be a relative path: it has a "/" or a ".", and no "..".
  const isPath = (text) =>
    /^[\w.@+-]+(?:\/[\w.@+-]+)*$/.test(text) && /[/.]/.test(text) && !text.split("/").includes("..");

  // Ticket text also names branches, hosts and files of other repos. Ask the
  // server, once per page load, and link only what it can show.
  const answers = new Map();
  function exists(path) {
    const project =
      /^\/projects\/[^/]+/.exec(location.pathname)?.[0] ??
      (new URLSearchParams(location.search).has("project")
        ? `/projects/${encodeURIComponent(new URLSearchParams(location.search).get("project"))}`
        : "");
    const url = `${project}/api/project-file?path=${encodeURIComponent(path)}`;
    if (!answers.has(url)) answers.set(url, fetch(url).then((answer) => answer.ok, () => false));
    return answers.get(url);
  }

  // The page sets <base href="/">, so "#file=…" alone would leave the Ticket.
  const addressOf = (path) =>
    `${location.pathname}${location.search}#file=${encodeURIComponent(path).replaceAll("%2F", "/")}`;

  function open(event) {
    // Keep the page's own handler for "#" links out of it.
    event.stopPropagation();
    if (event.button || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    // As the built-in links do: replace the entry and keep its state, so that
    // Back still closes the Ticket. The router listens for popstate.
    history.replaceState(history.state, "", addressOf(event.currentTarget.textContent));
    dispatchEvent(new PopStateEvent("popstate", { state: history.state }));
    // The viewer hides the text, and a link in it would lose the focus: Escape
    // closes the file only while the focus is inside the Ticket. That is the
    // first article; comments and questions are articles inside it.
    event.currentTarget.closest(TICKET)?.querySelector("article")?.focus({ preventScroll: true });
  }

  // Only an element that holds nothing but text: React then overwrites the link
  // when the text changes, instead of failing on a node it lost.
  const isPlain = (element) =>
    element.childNodes.length === 1 && element.firstChild.nodeType === Node.TEXT_NODE && !element.closest("a");

  async function link(element) {
    const path = element.textContent;
    if (!isPlain(element) || !isPath(path) || !(await exists(path))) return;
    // The page may have changed while the server answered.
    if (!element.isConnected || !isPlain(element) || element.textContent !== path) return;
    const anchor = document.createElement("a");
    anchor.setAttribute(MARK, "");
    anchor.textContent = path;
    anchor.style.cssText = "color: inherit; text-decoration: underline; cursor: pointer";
    anchor.addEventListener("click", open);
    element.replaceChildren(anchor);
  }

  function update() {
    document.querySelectorAll(CANDIDATES).forEach(link);
    for (const anchor of document.querySelectorAll(`a[${MARK}]`)) {
      const address = addressOf(anchor.textContent);
      if (anchor.getAttribute("href") !== address) anchor.setAttribute("href", address);
    }
  }

  let queued = false;
  new MutationObserver(() => {
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => {
      queued = false;
      update();
    });
  }).observe(document.documentElement, { childList: true, characterData: true, subtree: true });
  update();
})();
