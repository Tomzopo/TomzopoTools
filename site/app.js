// The page: what's on it, and what clicking does. lists.js has the rules, and data.js the data. Names in lists can come from anyone, so
// everything goes through esc() on its way into the page.
(function () {
  "use strict";
  const $ = id => document.getElementById(id);
  const esc = text => String(text ?? "").replace(/[&<>"']/g, c => "&#" + c.charCodeAt(0) + ";");
  const { SLOTS, SLOT_NAMES, PAIRED, SECTIONS, TAGS, CLASSES } = Lists;

  ///////////////////////////////////////////////////////////////// what's kept in the browser
  function load(key, otherwise) {
    try { return JSON.parse(localStorage.getItem("tzt." + key)) ?? otherwise; } catch { return otherwise; }
  }
  function save(key, value) {
    try { localStorage.setItem("tzt." + key, JSON.stringify(value)); } catch { toast("This browser won't keep that. Export the list so you don't lose it."); }
  }
  let side = load("side", "Horde");
  const have = new Set(load("have", []));
  // A list saved for a spec that's part of another now is for that one.
  const loadMine = () => load("lists", []).map(l => ({ ...l, spec: Lists.spec(l.cls, l.spec)?.name ?? l.spec }));
  let mine = loadMine();
  const undo = []; // the open list, as it was before each change

  // The same item under each side's name: lists keep either, and the page shows the player's.
  const toAlliance = DATA.twins, toHorde = {};
  for (const horde in toAlliance) toHorde[toAlliance[horde]] = +horde;
  const sided = id => (side === "Alliance" ? toAlliance : toHorde)[id] || id;
  const base = id => toHorde[id] || +id;
  const source = i => (side === "Alliance" && i.oa) || i.o || "";
  const otherSide = i => i.f === (side === "Alliance" ? 2 : 1);

  ///////////////////////////////////////////////////////////////// pieces
  // WowSims has no icon for many of the newest items yet, so those get a letter.
  const letter = (more, name) => `<span class="icon letter ${more}" aria-hidden="true">${esc((name || "").replace(/[^\p{L}]/gu, "")[0] || "?")}</span>`;
  const icon = (file, more = "", name = "") => (file ? `<img class="icon ${more}" src="https://wow.zamimg.com/images/wow/icons/large/${esc(file.toLowerCase())}.jpg" alt="" data-name="${esc(name)}" loading="lazy">` : letter(more, name));
  document.addEventListener("error", e => {
    if (e.target.matches?.("img.icon")) e.target.outerHTML = letter(e.target.className.replace("icon", ""), e.target.dataset.name);
  }, true);

  const thing = id => DATA.items[id] || { n: "Item " + id, q: 1, unknown: true }; // one the addon knows and WowSims doesn't
  const sum = (all, more) => { for (const s in more) all[s] = (all[s] || 0) + more[s]; return all; };
  const suffixStats = (id, name) => (Lists.suffixes(id).find(s => s.name === name) || {}).stats || {};

  const ARMOR = ["", "Cloth", "Leather", "Mail", "Plate"];
  const WEAPON = ["", "Axe", "Dagger", "Fist Weapon", "Mace", "", "Polearm", "Shield", "Staff", "Sword"];
  const HAND = ["", "Main Hand", "One-Hand", "Off Hand", "Two-Hand"];
  const RANGED = ["", "Bow", "Crossbow", "Gun", "Thrown", "Wand", "Idol", "Libram", "Totem", "Sigil"];
  const TYPE = ["", "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket", "", "Ranged"];
  // WowSims' numbers for the stats. The ratings, with how much of each is 1%.
  const PLAIN = { 0: "Strength", 1: "Agility", 2: "Stamina", 3: "Intellect", 13: "Spirit", 28: "Bonus Armor", 32: "Arcane Resistance", 33: "Fire Resistance", 34: "Frost Resistance", 35: "Nature Resistance", 36: "Shadow Resistance" };
  const PERCENT = { 17: ["Hit", 10], 18: ["Critical Strike", 14], 19: ["Haste", 10], 21: ["Expertise", 10], 25: ["Dodge", 12], 26: ["Parry", 15], 23: ["Block", 5] };
  const OTHER = { 14: "Attack Power", 15: "Ranged Attack Power", 16: "Feral Attack Power", 5: "Spell Damage", 4: "Healing", 6: "Arcane Damage", 7: "Fire Damage", 8: "Frost Damage", 9: "Holy Damage", 10: "Nature Damage", 11: "Shadow Damage", 12: "Spell Piercing", 20: "Armor Penetration", 22: "Defense", 24: "Block Value", 29: "Health", 30: "Mana", 31: "Mana per 5 sec", 39: "Health per 5 sec", 37: "Weapon Damage", 38: "Armor" };
  const percent = (stat, n) => +(n / PERCENT[stat][1]).toFixed(1) + "%";

  function statLines(stats) {
    const lines = [], put = (text, green) => lines.push(`<div${green ? ' class="green"' : ""}>${text}</div>`), signed = n => (n > 0 ? "+" : "") + n;
    if (stats[27]) put(stats[27] + " Armor");
    for (const s in PLAIN) if (stats[s]) put(`${signed(stats[s])} ${PLAIN[s]}`);
    for (const s in PERCENT) if (stats[s]) put(`${signed(stats[s])} ${PERCENT[s][0]} Rating (${percent(s, stats[s])})`, true);
    const both = stats[5] && stats[5] === stats[4];
    if (both) put(`+${stats[5]} Spell Damage and Healing`, true);
    for (const s in OTHER) if (stats[s] && !(both && (s === "5" || s === "4")) && !(s === "15" && stats[15] === stats[14])) put(`${signed(stats[s])} ${OTHER[s]}`, true);
    return lines.join("");
  }

  // An item as the game's tooltip has it. worn: the list's items, for its set.
  function itemCard(id, { suffix, enchant, slot, worn = [] } = {}) {
    const i = thing(id), stats = sum({ ...i.s }, suffix ? suffixStats(id, suffix) : {});
    for (const s in i.x || {}) stats[s] = (stats[s] || 0) - i.x[s]; // its effects say these
    const kind = i.t === 13 ? [i.w === 5 ? "Held In Off-hand" : i.w === 7 ? "Off Hand" : HAND[i.h], WEAPON[i.w]] : i.t === 14 ? [i.r > 5 ? "Relic" : "Ranged", RANGED[i.r]] : [TYPE[i.t], i.t === 4 ? "" : ARMOR[i.a]];
    const e = enchant && DATA.enchants[slot]?.[enchant], set = i.g && DATA.sets[i.g], up = DATA.upgrades[id] || DATA.upgrades[base(id)];
    const count = set ? worn.filter(w => thing(w).g === i.g).length : 0;
    const classes = i.c && Object.values(CLASSES).filter(c => i.c.includes(c.id)).map(c => c.name);
    return `<div class="item q${i.q}">
      <header>${icon(i.i, "q" + i.q, i.n)}<div><div class="name">${esc(i.n)}${suffix ? " " + esc(suffix) : ""}</div>${i.l ? `<div class="gold">Item level ${i.l}</div>` : ""}</div></header>
      ${i.u ? "<div>Unique</div>" : ""}
      <div class="two"><span>${esc(kind[0] || "")}</span><span>${esc(kind[1] || "")}</span></div>
      ${i.d ? `<div class="two"><span>${i.d[0]} - ${i.d[1]} Damage</span><span>Speed ${i.d[2].toFixed(2)}</span></div><div>(${((i.d[0] + i.d[1]) / 2 / i.d[2]).toFixed(1)} damage per second)</div>` : ""}
      ${statLines(stats)}
      ${i.z && !suffix ? '<div class="green">Random enchantment</div>' : ""}
      ${e ? `<div class="green">Enchanted: ${esc(e.n)}</div>` : ""}
      ${classes ? `<div>Classes: ${esc(classes.join(", "))}</div>` : ""}
      ${i.v ? `<div>Requires level ${i.v}</div>` : ""}
      ${(i.e || []).map(line => `<div class="green">${esc(line)}</div>`).join("")}
      ${set ? `<div class="set"><div class="gold">${esc(set.n)} (${count}/${set.p.length})</div>${set.b.map(([n, text]) => `<div class="${count >= n ? "green" : "dim"}">(${n}) ${esc(text)}</div>`).join("")}</div>` : ""}
      ${source(i) ? `<div class="set gold">${esc(source(i))}</div>` : ""}
      ${up ? `<div class="dim">From the quest ${esc(up[0])}, for ${esc(up[1])} (${esc(up[2])})</div>` : ""}
      ${i.p ? '<div class="dim">Not confirmed to be in the game yet</div>' : ""}
      ${i.unknown ? '<div class="dim">This page has no details for it. It still works in the addon.</div>' : ""}
    </div>`;
  }

  function consumableCard(id, cover = {}) {
    const c = DATA.consumables[id], other = Object.entries(cover);
    return `<div class="item q${c.q || 1}"><header>${icon(c.i, "q" + (c.q || 1), c.n)}<div class="name">${esc(c.n)}</div></header>
      ${c.ammo ? `<div>Adds ${c.ammo[1]} damage per second (${esc(c.ammo[0])})</div>` : ""}<div class="green">${esc(c.e)}</div>
      ${c.prof ? `<div>Requires ${esc(c.prof)}</div>` : ""}${source(c) ? `<div class="set gold">${esc(source(c))}</div>` : ""}
      ${other.map(([stat, by]) => `<div class="dim">${esc(stat)} doesn't add to your ${esc(DATA.consumables[by].n)}</div>`).join("")}</div>`;
  }

  ///////////////////////////////////////////////////////////////// where we are
  const slug = text => text.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  const listURL = (cls, spec, version, set, tab) => "#" + ["list", cls.toLowerCase(), slug(spec), slug(version), slug(set), tab].filter(Boolean).join("/");
  const mineURL = (list, tab) => "#" + ["mine", list.id, tab].filter(Boolean).join("/");
  const specURL = (cls, s) => listURL(cls, s.name, s.versions[0].name, s.versions[0].sets[0].name);
  const urlOf = tab => (at.own ? mineURL(at.list, tab) : at.shared ? "#" + at.shared + (tab ? "/" + tab : "") : listURL(at.cls, at.spec.name, at.version.name, at.set.name, tab));

  // What's open: { page } or { cls, spec, list, tab }, with version and set for a provided list, own for one of the player's.
  let at = { page: "home" }, open = null; // open: the slot whose panel is open
  const pick = { q: "", sort: "l", to: "equip", later: false, n: 40 };

  function find() {
    const [page, a, b, c, d, e] = location.hash.slice(1).split("/");
    const known = tab => (["consumables", "talents"].includes(tab) ? tab : "gear");
    if (page === "list") {
      const cls = (a || "").toUpperCase(), spec = Object.hasOwn(CLASSES, cls) && DATA.classes[cls].find(s => [s.name, ...(s.was || [])].some(n => slug(n) === b));
      if (!spec) return { page: "home" };
      const version = spec.versions.find(v => slug(v.name) === c) || spec.versions[0];
      const set = version.sets.find(s => slug(s.name) === d) || version.sets[0];
      return { cls, spec, version, set, tab: known(e), list: Lists.provided(cls, spec.name, version, set) };
    }
    if (page === "mine") {
      const list = mine.find(l => String(l.id) === a);
      return list ? { cls: list.cls, spec: Lists.spec(list.cls, list.spec), list, own: true, tab: known(b) } : { page: "mine" };
    }
    if (page === "share") {
      try {
        const list = Lists.read(atob(a.replace(/-/g, "+").replace(/_/g, "/")));
        return { cls: list.cls, spec: Lists.spec(list.cls, list.spec), list, shared: "share/" + a, tab: known(b) };
      } catch { return { page: "broken" }; }
    }
    return { page: "home" };
  }

  ///////////////////////////////////////////////////////////////// the front page, and the player's lists
  function mineCards(lists) {
    return `<div class="cards">${lists.map(l => {
      const s = Lists.spec(l.cls, l.spec), gear = SLOTS.filter(slot => l.items[slot]).length, picks = Object.keys(l.picks).length;
      return `<a class="card" href="${mineURL(l)}" style="--cls:${CLASSES[l.cls].color}">${icon(s.icon)}<div><b>${esc(l.name)}</b><small>${esc(l.spec)} ${CLASSES[l.cls].name}, ${gear} items, ${picks} consumables</small></div></a>`;
    }).join("")}</div>`;
  }

  function home() {
    return `<div class="intro"><h1>Best-in-slot lists for every spec</h1>
      <p class="note">Look up gear, consumables and talents for World of Warcraft: Forever. Copy a list to make it your own, then export it to the Tomzopo Tools addon.</p></div>
      ${mine.length ? `<h2>My lists</h2>${mineCards(mine)}` : ""}
      <div class="classes">${Object.entries(DATA.classes).map(([cls, specs]) => `<section class="class" style="--cls:${CLASSES[cls].color}">
        <h2>${icon("classicon_" + cls)}${CLASSES[cls].name}</h2>
        <div class="specs">${specs.map(s => `<a href="${specURL(cls, s)}">${icon(s.icon, "tiny")}${esc(s.name)}</a>`).join("")}</div></section>`).join("")}</div>`;
  }
  const minePage = () => `<div class="head"><div><h1>My lists</h1></div><div class="acts"><button data-act="import">Import a list</button></div></div>
    ${mine.length ? mineCards(mine) : '<p class="note">You have no lists yet. Open a spec and choose Copy and edit, or New list. You can also import one that was shared from the addon.</p><p><a class="button" href="#">Choose a spec</a></p>'}`;

  ///////////////////////////////////////////////////////////////// a list
  function listHead() {
    const { cls, spec, version, set, list, own, shared } = at;
    const others = mine.filter(l => l.cls === cls && l.spec === spec.name);
    const pill = (href, text, current) => `<a class="pill" href="${esc(href)}"${current ? ' aria-current="page"' : ""}>${esc(text)}</a>`;
    const first = version || spec.versions[0];
    const title = own || shared ? esc(list.name) : `${esc(spec.name)} ${CLASSES[cls].name}`;
    const tags = TAGS.filter(([id]) => (list.tags || "").includes(id)).map(([, name]) => name);
    const acts = own
      ? `<button class="main" data-act="export">Export to addon</button><button data-act="undo"${undo.length ? "" : " disabled"}>Undo</button><button data-act="rename">Name and tags</button><button data-act="copy">Duplicate</button><button class="quiet" data-act="delete">Delete</button>`
      : shared ? '<button class="main" data-act="copy">Save to my lists</button>'
      : '<button class="main" data-act="copy">Copy and edit</button><button data-act="new">New list</button>';
    return `<div class="head">${icon(spec.icon, "big")}<div><h1>${title}</h1>
      <p class="sub">${own || shared ? `${esc(spec.name)} ${CLASSES[cls].name}${tags.length ? " · " + esc(tags.join(", ")) : ""}${shared ? " · Shared with you" : ""}` : "Recommended list" + (version.credit ? ". " + esc(version.credit) : " from WowSims")}</p></div><div class="acts">${acts}</div></div>
      <div class="picks"><div class="group"><span>Spec</span>${DATA.classes[cls].map(s => pill(specURL(cls, s), s.name, s === spec)).join("")}</div>
      ${spec.versions.length > 1 ? `<div class="group"><span>Version</span>${spec.versions.map(v => pill(listURL(cls, spec.name, v.name, v.sets[0].name, at.tab === "gear" ? "" : at.tab), v.name, v === version)).join("")}</div>` : ""}
      <div class="group"><span>List</span>${first.sets.map(s => pill(listURL(cls, spec.name, first.name, s.name, at.tab === "gear" ? "" : at.tab), Lists.listName(s.name), s === set)).join("")}
      ${others.map(l => pill(mineURL(l), l.name, own && l === list)).join("")}</div></div>
      <div class="tabs">${[["gear", "Gear"], ["consumables", "Consumables"], ...(version ? [["talents", "Talents"]] : [])].map(([id, name]) => `<a href="${esc(urlOf(id === "gear" ? "" : id))}"${id === at.tab ? ' aria-current="page"' : ""}>${name}</a>`).join("")}</div>`;
  }

  const worn = () => SLOTS.map(s => at.list.items[s]).filter(Boolean).map(sided);
  const blankNote = () => (at.version && !Lists.hasGear(at.list) ? '<p class="note" style="margin-bottom:12px">WowSims has no gear for this spec yet. Make your own list: choose New list, then click a slot to fill it.</p>' : "");

  function gearRows() {
    const { list } = at;
    return SLOTS.map(slot => {
      const id = list.items[slot] && sided(list.items[slot]), i = id && thing(id), e = DATA.enchants[slot]?.[list.enchant[slot]];
      const more = SECTIONS.reduce((n, [part]) => n + Lists.section(list, part, slot).length, 0);
      const cls = `row${id && have.has(base(id)) ? " have" : ""}${open === slot ? " open" : ""}`;
      return `<div class="${cls}"><label>${id ? `<input type="checkbox" data-have="${id}" aria-label="I have ${esc(i.n)}"${have.has(base(id)) ? " checked" : ""}>` : ""}</label>
        <button data-act="slot" data-slot="${slot}"${id ? ` data-item="${id}"` : ""}><span class="slot">${SLOT_NAMES[slot]}</span>
        ${id ? `${icon(i.i, "q" + i.q, i.n)}<span class="name q${i.q}">${esc(i.n)}${list.suffix[slot] ? " " + esc(list.suffix[slot]) : ""}</span><span class="src">${esc(source(i))}</span>`
          : `<span class="icon"></span><span class="empty what">${at.own ? "Choose an item" : "Empty"}</span><span class="src">${more ? more + " to choose from" : ""}</span>`}
        <span class="ench">${e ? esc(e.n) : ""}</span></button></div>`;
    }).join("");
  }
  function progress() {
    const ids = worn(), got = ids.filter(id => have.has(base(id))).length;
    return ids.length ? `<div class="bar"><i style="width:${(got / ids.length) * 100}%"></i><span>${got} of ${ids.length} collected</span></div>` : "";
  }

  // What the gear adds up to. Enchants that give a percentage have no stats in the data, so they're listed.
  function statsPanel() {
    const { list } = at, all = {}, sets = {}, extra = [];
    for (const slot of SLOTS) {
      const id = list.items[slot];
      if (!id) continue;
      sum(sum(all, thing(id).s), list.suffix[slot] ? suffixStats(id, list.suffix[slot]) : {});
      const e = DATA.enchants[slot]?.[list.enchant[slot]];
      if (e) e.s ? sum(all, e.s) : extra.push(`${SLOT_NAMES[slot]}: ${e.n}`);
      if (thing(id).g) (sets[thing(id).g] ||= new Set()).add(base(id));
    }
    const row = (name, n) => `<dt>${name}</dt><dd>${n}</dd>`, rows = [];
    if (all[27]) rows.push(row("Armor", all[27]));
    for (const s in PLAIN) if (all[s]) rows.push(row(PLAIN[s], all[s]));
    for (const s in PERCENT) if (all[s]) rows.push(row(PERCENT[s][0] + " Rating", `${all[s]} (${percent(s, all[s])})`));
    for (const s in OTHER) if (all[s]) rows.push(row(OTHER[s], all[s]));
    const bonuses = Object.entries(sets).filter(([g, ids]) => DATA.sets[g]?.b.some(([n]) => n <= ids.size));
    return `<section><h3>From this gear and its enchants</h3>${rows.length ? `<dl class="stats">${rows.join("")}</dl>` : '<p class="note">Nothing yet.</p>'}</section>
      ${extra.length ? `<section><h3>Also from enchants</h3>${extra.map(x => `<div>${esc(x)}</div>`).join("")}</section>` : ""}
      ${bonuses.map(([g, ids]) => `<section><h3>${esc(DATA.sets[g].n)} <small>${ids.size} worn</small></h3>${DATA.sets[g].b.filter(([n]) => n <= ids.size).map(([n, text]) => `<div>(${n}) ${esc(text)}</div>`).join("")}</section>`).join("")}`;
  }

  const closeButton = '<button class="small close" data-act="close">Close</button>';
  function itemLine(id, more, { act, label } = {}) {
    const i = thing(id), inner = `${icon(i.i, "q" + i.q, i.n)}<div><span class="name q${i.q}">${esc(i.n)}</span><small>${[i.l && "Level " + i.l, source(i)].filter(Boolean).map(esc).join(" · ")}</small></div>`;
    return `<div class="line" data-item="${id}">${act ? `<button data-act="${act}" data-id="${id}" aria-label="${esc(label + " " + i.n)}">${inner}</button>` : inner}${more || ""}</div>`;
  }

  function slotPanel() {
    const { list, cls, own } = at, slot = open, raw = list.items[slot], id = raw && sided(raw);
    const e = DATA.enchants[slot]?.[list.enchant[slot]], options = raw ? Lists.suffixes(raw) : [];
    const fits = own && raw ? Object.entries(DATA.enchants[slot] || {}).filter(([n]) => Lists.enchantFits(cls, slot, n, raw)).sort((a, b) => a[1].n.replace(/\d+/g, "").localeCompare(b[1].n.replace(/\d+/g, "")) || parseInt(b[1].n.match(/\d+/) || 0) - parseInt(a[1].n.match(/\d+/) || 0)) : [];
    let html = `<section><h3>${SLOT_NAMES[slot]} ${closeButton}</h3>
      ${id ? itemCard(id, { suffix: list.suffix[slot], enchant: list.enchant[slot], slot, worn: worn() }) : '<p class="empty">Nothing in this slot.</p>'}
      ${own && id ? '<p class="acts" style="margin-top:10px"><button class="small" data-act="clear">Remove</button></p>' : ""}</section>`;
    if (own && options.length) html += `<section><h3><label for="suffix">Random suffix</label></h3><select id="suffix" data-set="suffix"><option value="">None chosen</option>${options.map(o => `<option${o.name === list.suffix[slot] ? " selected" : ""}>${esc(o.name)}</option>`).join("")}</select></section>`;
    if (own && fits.length) html += `<section><h3><label for="enchant">Enchant</label></h3><select id="enchant" data-set="enchant"><option value="">No enchant</option>${fits.map(([n, x]) => `<option value="${n}"${+n === list.enchant[slot] ? " selected" : ""}>${esc(x.n)} (${esc(x.by)})</option>`).join("")}</select></section>`;
    else if (!own && e) html += `<section><h3>Enchant</h3><div class="line">${icon(e.i, "", e.n)}<div>${esc(e.n)}<small>${esc(e.by)}</small></div></div></section>`;
    for (const [part, name] of SECTIONS) {
      const ids = Lists.section(list, part, slot);
      if (!ids.length) continue;
      const to = part === "alts" ? "situational" : "alts";
      html += `<section><h3>${name}</h3>${ids.map(x => itemLine(sided(x), own ? `<button class="small" data-act="move" data-id="${x}" data-to="${to}">${to === "alts" ? "To alternatives" : "To situational"}</button><button class="small" data-act="drop" data-id="${x}" aria-label="Remove ${esc(thing(x).n)}">✕</button>` : "", own ? { act: "equip", label: "Use" } : {})).join("")}</section>`;
    }
    if (own) html += `<section><h3>Add an item</h3><div class="tools">
      <div class="seg wide">${[["equip", "Use in slot"], ["situational", "Situational"], ["alts", "Alternative"]].map(([to, name]) => `<button type="button" data-act="to" data-to="${to}" aria-pressed="${pick.to === to}">${name}</button>`).join("")}</div>
      <input class="wide" id="q" type="search" placeholder="Name, source or effect" aria-label="Search for an item" value="${esc(pick.q)}" autocomplete="off">
      <label>Sort by<select id="sort" data-set="sort">${[["l", "Item level"], ["dps", "Weapon damage"], ...Object.entries({ ...PLAIN, ...Object.fromEntries(Object.entries(PERCENT).map(([s, p]) => [s, p[0]])), ...OTHER, 27: "Armor" }).sort((a, b) => a[1].localeCompare(b[1])).filter(([s]) => !["28", "38"].includes(s))].map(([s, name]) => `<option value="${s}"${pick.sort === s ? " selected" : ""}>${name}</option>`).join("")}</select></label>
      <label class="check"><input type="checkbox" id="later" data-set="later"${pick.later ? " checked" : ""}>Unconfirmed items</label></div><div id="results">${results()}</div></section>`;
    return html;
  }

  const dps = i => (i.d ? (i.d[0] + i.d[1]) / 2 / i.d[2] : 0);
  function results() {
    const { list, cls } = at, words = pick.q.toLowerCase().split(/\s+/).filter(Boolean), slot = open;
    const worth = pick.sort === "l" ? i => i.l : pick.sort === "dps" ? dps : i => i.s?.[pick.sort] || 0;
    const all = [];
    for (const key in DATA.items) {
      const id = +key, i = DATA.items[key];
      if ((i.p && !pick.later) || otherSide(i) || sided(id) !== id || !Lists.usable(cls, id, slot)) continue;
      if (pick.sort !== "l" && !worth(i)) continue;
      if (words.length) {
        const text = `${i.n} ${source(i)} ${(i.e || []).join(" ")}`.toLowerCase();
        if (!words.every(w => text.includes(w))) continue;
      }
      all.push(id);
    }
    all.sort((a, b) => worth(DATA.items[b]) - worth(DATA.items[a]) || DATA.items[b].q - DATA.items[a].q || DATA.items[b].l - DATA.items[a].l);
    if (!all.length) return '<p class="note">Nothing your class can use here matches.</p>';
    const shown = n => (pick.sort === "l" ? "" : `<span class="green">${pick.sort === "dps" ? n.toFixed(1) : n}</span>`);
    const used = new Set([list.items[slot], list.items[PAIRED[slot]]].filter(Boolean).map(base));
    return all.slice(0, pick.n).map(id => itemLine(id, used.has(base(id)) ? '<span class="sub">In use</span>' : shown(worth(DATA.items[id])), { act: "choose", label: pick.to === "equip" ? "Use" : "Add" })).join("")
      + (all.length > pick.n ? `<button class="wide" data-act="more">Show more of the ${all.length}</button>` : "");
  }

  ///////////////////////////////////////////////////////////////// consumables
  const slotLabels = Object.fromEntries(DATA.consumeSections.flatMap(s => s.slice(1)));
  const pickOf = slot => (at.list.picks[slot] || [])[0];
  function effect(id, cover) {
    const c = DATA.consumables[id];
    if (!Object.keys(cover).length) return esc(c.e || (c.ammo ? `Adds ${c.ammo[1]} damage per second` : ""));
    return c.stats.map(([stat, n, pc]) => `<span${cover[stat] ? ' class="over"' : ""}>+${n}${pc ? "%" : ""} ${esc(stat)}</span>`).join(", ");
  }
  function consumeRows() {
    const { own, cls, list } = at;
    return DATA.consumeSections.map(([name, ...slots]) => {
      const rows = slots.filter(([slot]) => pickOf(slot) || (own && Lists.options(cls, list.spec, slot).length)).map(([slot, label]) => {
        const p = pickOf(slot), c = p && DATA.consumables[p.id], want = p && (p.want || Lists.defaultWant(cls, slot));
        return `<div class="row picked ${own && p ? "wants" : "bare"}${open === slot ? " open" : ""}"><button data-act="slot" data-slot="${esc(slot)}"${p ? ` data-consumable="${p.id}"` : ""}>
          <span class="slot">${esc(label)}</span>${p ? `${icon(c.i, "q" + (c.q || 1), c.n)}<span class="name q${c.q || 1}">${esc(c.n)}${!own && want > 1 ? " ×" + want : ""}</span><span class="src">${effect(p.id, Lists.covered(list, slot))}</span>`
          : '<span class="icon"></span><span class="empty what">Choose one</span><span></span>'}</button>
          ${own && p ? `<input class="want" type="number" min="1" max="${Lists.WANT_MAX}" value="${want}" data-want="${esc(slot)}" aria-label="How many ${esc(c.n)}">` : ""}</div>`;
      });
      return rows.length ? `<h3 class="sect">${esc(name)}</h3><div class="rows">${rows.join("")}</div>` : "";
    }).join("") || '<p class="note">Nothing here yet.</p>';
  }
  function shopping() {
    const need = new Map();
    for (const slot of Lists.consumeSlots()) for (const p of at.list.picks[slot] || []) need.set(p.id, (need.get(p.id) || 0) + (p.want || Lists.defaultWant(at.cls, slot)));
    const from = {};
    for (const [id, n] of need) (from[source(DATA.consumables[id]) || "Source unknown"] ||= []).push([id, n]);
    const places = Object.keys(from).sort((a, b) => (a === "Source unknown") - (b === "Source unknown") || a.localeCompare(b));
    return `<section><h2>Shopping list</h2></section>${places.map(place => `<section><h3>${esc(place)}</h3>${from[place].map(([id, n]) => `<div class="line" data-consumable="${id}">${icon(DATA.consumables[id].i, "tiny", DATA.consumables[id].n)}<div>${esc(DATA.consumables[id].n)}</div><b>×${n}</b></div>`).join("")}</section>`).join("") || '<p class="note">Nothing to get.</p>'}`;
  }
  function consumePanel() {
    const { own, cls, list } = at, slot = open, p = pickOf(slot), others = Lists.options(cls, list.spec, slot).filter(id => id !== p?.id);
    const line = id => {
      const c = DATA.consumables[id], inner = `${icon(c.i, "q" + (c.q || 1), c.n)}<div><span class="name q${c.q || 1}">${esc(c.n)}</span><small>${esc(c.e || "")}</small></div>`;
      return `<div class="line" data-consumable="${id}">${own ? `<button data-act="use" data-id="${id}" aria-label="Use ${esc(c.n)}">${inner}</button>` : inner}</div>`;
    };
    return `<section><h3>${esc(slotLabels[slot])} ${closeButton}</h3>${p ? consumableCard(p.id, Lists.covered(list, slot)) : '<p class="empty">Nothing chosen.</p>'}
      ${own && p ? '<p class="acts" style="margin-top:10px"><button class="small" data-act="unuse">Remove</button></p>' : ""}</section>
      ${others.length ? `<section><h3>${own ? "Use instead" : "Others that fit"}</h3>${others.map(line).join("")}</section>` : ""}`;
  }

  ///////////////////////////////////////////////////////////////// talents
  let build = 0;
  function talentsTab() {
    const all = at.version.talents, trees = DATA.trees[at.cls];
    if (!all.length) return '<p class="note">WowSims has no talents for this spec yet.</p>';
    const [, points] = all[build] || all[0], spent = points.split("-");
    return `${all.length > 1 ? `<div class="group" style="margin-bottom:14px"><span>Build</span>${all.map(([name], n) => `<button class="pill" data-act="build" data-n="${n}"${n === build ? ' aria-current="true"' : ""}>${esc(name)}</button>`).join("")}</div>` : ""}
      <div class="trees">${trees.map((tree, t) => {
        const ranks = tree.talents.map((_, n) => +(spent[t] || "")[n] || 0);
        return `<section class="tree"><h2>${esc(tree.name)} <span class="sub">${ranks.reduce((a, b) => a + b, 0)}</span></h2><div class="grid">${tree.talents.map((x, n) => `<button class="talent ${ranks[n] === x.m ? "full" : ranks[n] ? "some" : "none"}" style="grid-area:${x.r + 1}/${x.c + 1}" data-talent="${t},${n},${ranks[n]}" aria-label="${esc(x.n)}, ${ranks[n]} of ${x.m}">${icon(x.i, "", x.n)}${ranks[n] ? `<span>${ranks[n]}/${x.m}</span>` : ""}</button>`).join("")}</div></section>`;
      }).join("")}</div>`;
  }
  function talentCard(key) {
    const [t, n, rank] = key.split(",").map(Number), x = DATA.trees[at.cls][t].talents[n];
    return `<div class="item"><div class="name">${esc(x.n)}</div><div class="dim">Rank ${rank} of ${x.m}</div><div class="gold">${esc(x.d[Math.max(0, Math.min(rank, x.d.length) - 1)])}</div></div>`;
  }

  ///////////////////////////////////////////////////////////////// drawing
  function draw() {
    hideTip();
    $("side").textContent = side;
    const main = $("main"), panel = main.querySelector(".panel"), kept = panel && panel.dataset.open === String(open) ? panel.scrollTop : 0;
    main.style.setProperty("--cls", at.cls ? CLASSES[at.cls].color : "");
    document.title = (at.list ? `${at.own || at.shared ? at.list.name : at.spec.name + " " + CLASSES[at.cls].name} - ` : "") + "Tomzopo Tools";
    if (at.page) {
      main.innerHTML = at.page === "mine" ? minePage() : at.page === "broken" ? '<h1>That link is incomplete</h1><p class="note">Part of the list is missing. Ask for the link again, or for the list as text, and use Import.</p>' : home();
      return;
    }
    const aside = html => `<aside class="panel${open !== null ? " slotted" : ""}" data-open="${esc(open)}">${html}</aside>`;
    const body = at.tab === "talents" ? talentsTab()
      : at.tab === "consumables" ? `<div class="view"><div>${consumeRows()}</div>${aside(open !== null ? consumePanel() : shopping())}</div>`
      : `<div class="view"><div>${blankNote()}${progress()}<div class="rows">${gearRows()}</div></div>${aside(open !== null ? slotPanel() : statsPanel())}</div>`;
    main.innerHTML = listHead() + body;
    const now = main.querySelector(".panel");
    if (now) now.scrollTop = kept;
  }
  function go() {
    const before = at;
    at = find();
    if (at.tab === "talents" && !at.version) at.tab = "gear";
    const same = before.list && at.list && (at.own ? before.list === at.list : before.set === at.set && before.shared === at.shared);
    if (!same || before.tab !== at.tab) open = null;
    if (!same) undo.length = 0;
    if (before.version !== at.version) build = 0;
    draw();
    if (!same) scrollTo(0, 0);
  }
  const visit = url => { if (location.hash === url) go(); else location.hash = url; };

  let toastTimer;
  function toast(text) {
    $("toast").textContent = text;
    $("toast").hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => ($("toast").hidden = true), 4500);
  }

  // A change to the open list: saved at once, and undone by Undo.
  function change(fn) {
    undo.push(JSON.stringify(at.list));
    if (undo.length > 100) undo.shift();
    const said = fn(at.list);
    save("lists", mine);
    draw();
    if (said) toast(said);
  }
  function addMine(list) {
    list = Lists.copy(list);
    const taken = new Set(mine.filter(l => l.cls === list.cls && l.spec === list.spec).map(l => l.name));
    const name = list.name;
    for (let n = 2; taken.has(list.name); n++) list.name = Lists.cleanName(name.slice(0, 34)) + " " + n;
    list.id = Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
    mine.push(list);
    save("lists", mine);
    return list;
  }
  const keep = list => visit(mineURL(addMine(list), at.list && at.tab === "consumables" ? at.tab : ""));
  // What was imported: a list with builds is several here.
  function keepAll(lists) {
    if (lists.length === 1) return keep(lists[0]);
    lists.forEach(addMine);
    visit("#mine");
    toast(lists.length + " lists imported. Each build is a list of its own here.");
  }

  ///////////////////////////////////////////////////////////////// dialogs
  function ask(html, done) {
    const d = $("dialog");
    d.innerHTML = `<form method="dialog">${html}</form>`;
    d.firstChild.onsubmit = e => { if (e.submitter?.value !== "ok") return; if (done(d) === false) e.preventDefault(); };
    d.showModal();
  }
  const end = ok => `<div class="end"><button value="" formnovalidate>Cancel</button><button class="main" value="ok">${ok}</button></div>`;
  const nameForm = (title, list, ok) => `<h2>${title}</h2><label>Name<input type="text" id="name" maxlength="40" required value="${esc(list.name)}" autofocus></label>
    <div class="group"><span>Tags</span>${TAGS.map(([id, name]) => `<label class="check" style="margin-right:10px"><input type="checkbox" name="tag" value="${id}"${(list.tags || "").includes(id) ? " checked" : ""}>${name}</label>`).join("")}</div>${end(ok)}`;
  const readForm = d => ({ name: Lists.cleanName(d.querySelector("#name").value), tags: [...d.querySelectorAll("[name=tag]:checked")].map(x => x.value).join("") });

  async function copyText(text, said) {
    try { await navigator.clipboard.writeText(text); toast(said); } catch {
      const box = $("text");
      if (box) { box.value = text; box.select(); }
      toast("Press Ctrl+C to copy it.");
    }
  }
  function exportDialog() {
    const { list } = at, kinds = [["both", "Gear and consumables"], ["gear", "Gear"], ["consumes", "Consumables"]];
    const can = { gear: Lists.hasGear(list), consumes: Lists.hasPicks(list) };
    can.both = can.gear && can.consumes;
    if (!can.gear && !can.consumes) return toast("There's nothing in the list yet.");
    let what = can.both ? "both" : can.gear ? "gear" : "consumes";
    ask(`<h2>Export to the addon</h2><div class="group">${kinds.filter(([k]) => can[k]).map(([k, name]) => `<label class="check" style="margin-right:12px"><input type="radio" name="what" value="${k}"${k === what ? " checked" : ""}>${name}</label>`).join("")}</div>
      <textarea id="text" readonly aria-label="The list as text"></textarea>
      <ol><li>Copy the text.</li><li>In game, type /tzt and click Manage lists.</li><li>Click the note icon on one of your sections, and paste.</li></ol>
      <div class="end"><button value="">Close</button><button type="button" id="link">Copy a link</button><button type="button" class="main" id="copy">Copy text</button></div>`, () => {});
    const fill = () => ($("text").value = Lists.share(list, what));
    fill();
    $("dialog").onchange = e => { if (e.target.name === "what") { what = e.target.value; fill(); } };
    $("copy").onclick = () => copyText(Lists.share(list, what), "Copied. Paste it into the addon.");
    $("link").onclick = () => copyText(location.href.split("#")[0] + "#share/" + btoa(Lists.share(list, what)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""), "Link copied. Anyone who opens it sees this list.");
  }

  // Every provided list an item is on.
  function listsWith(id) {
    const on = [], want = base(id);
    for (const cls in DATA.classes) for (const s of DATA.classes[cls]) for (const v of s.versions) for (const set of v.sets) {
      const is = other => base(other) === want;
      const part = Object.values(set.items).some(is) ? "In use" : Object.values(set.situational || {}).flat().some(is) ? "Situational" : Object.values(set.alts || {}).flat().some(is) ? "Alternative" : null;
      if (part) on.push(`<a class="card" href="${listURL(cls, s.name, v.name, set.name)}" data-act="away" style="--cls:${CLASSES[cls].color}">${icon(s.icon, "tiny")}<div><b>${esc(s.name)} ${CLASSES[cls].name}</b><small>${s.versions.length > 1 ? esc(v.name) + ", " : ""}${esc(Lists.listName(set.name))}</small></div><span class="sub">${part}</span></a>`);
    }
    return on;
  }

  ///////////////////////////////////////////////////////////////// what clicking does
  const acts = {
    side() { side = side === "Horde" ? "Alliance" : "Horde"; save("side", side); draw(); },
    slot(b) {
      const slot = at.tab === "gear" ? +b.dataset.slot : b.dataset.slot;
      open = open === slot ? null : slot;
      pick.q = ""; pick.n = 40; pick.to = at.list.items[slot] ? pick.to : "equip";
      draw();
      document.querySelector(`[data-act=slot][data-slot="${CSS.escape(b.dataset.slot)}"]`)?.focus({ preventScroll: true });
    },
    close() { open = null; draw(); },
    clear() { change(list => Lists.clear(list, open)); },
    equip(b) { change(list => Lists.equip(list, open, listed(+b.dataset.id))); },
    choose(b) {
      const id = +b.dataset.id;
      change(list => (pick.to === "equip" ? Lists.equip(list, open, id) : Lists.add(list, open, id, pick.to) ? `${thing(id).n} added.` : "That's in use already, or the section is full."));
    },
    move(b) { change(list => void Lists.add(list, open, +b.dataset.id, b.dataset.to)); },
    drop(b) { change(list => Lists.remove(list, open, +b.dataset.id)); },
    to(b) { pick.to = b.dataset.to; draw(); },
    more() { pick.n += 60; $("results").innerHTML = results(); },
    use(b) { change(list => { const before = pickOf(open); list.picks[open] = [{ ...(before?.want ? { want: before.want } : {}), id: +b.dataset.id }]; }); },
    unuse() { change(list => { delete list.picks[open]; }); },
    build(b) { build = +b.dataset.n; draw(); },
    undo() {
      const before = undo.pop();
      if (!before) return;
      const list = JSON.parse(before);
      mine[mine.indexOf(at.list)] = at.list = list;
      save("lists", mine);
      draw();
    },
    copy() {
      const list = Lists.copy(at.list);
      if (at.shared) return keep(list);
      if (!at.own) list.name = Lists.cleanName(`My ${at.spec.versions.length > 1 ? at.version.name + " " : ""}${list.name}`);
      ask(nameForm(at.own ? "Duplicate list" : "Copy this list", list, "Create"), d => { const f = readForm(d); if (!f.name) return false; keep(Object.assign(list, f)); });
    },
    new() {
      const list = Lists.blank(at.cls, at.spec.name, "My list");
      ask(nameForm("New list", list, "Create"), d => { const f = readForm(d); if (!f.name) return false; keep(Object.assign(list, f)); });
    },
    rename() { ask(nameForm("Name and tags", at.list, "Save"), d => { const f = readForm(d); if (!f.name) return false; change(list => void Object.assign(list, f)); }); },
    delete() {
      ask(`<h2>Delete ${esc(at.list.name)}?</h2><p class="note">This can't be undone.</p>${end("Delete")}`, () => { mine = mine.filter(l => l !== at.list); save("lists", mine); visit("#mine"); });
    },
    export: exportDialog,
    import() {
      ask(`<h2>Import a list</h2><p class="note">In the addon, use Share in a list's menu, then paste the text here.</p><textarea id="text" aria-label="The list as text" required autofocus></textarea><p class="wrong" id="wrong" role="alert"></p>${end("Import")}`, d => {
        try { keepAll(Lists.readAll(d.querySelector("#text").value)); } catch (e) { $("wrong").textContent = e.message; return false; }
      });
    },
    item(b) {
      const id = +b.dataset.id, on = listsWith(id);
      $("found").hidden = true;
      ask(`${itemCard(id)}<div><h3>On these lists</h3><div class="cards" style="margin-bottom:0">${on.join("") || '<p class="note">None of the recommended ones.</p>'}</div></div><div class="end"><button value="">Close</button></div>`, () => {});
    },
    away() { $("dialog").close(); },
  };
  // A row shows the player's side's version of an item; the list may have the other.
  const listed = id => SECTIONS.flatMap(([part]) => Lists.section(at.list, part, open)).find(x => sided(x) === id) || id;

  document.addEventListener("click", e => {
    const b = e.target.closest("[data-act]");
    if (b && !b.disabled) acts[b.dataset.act](b);
    if (!e.target.closest(".search")) $("found").hidden = true;
  });
  document.addEventListener("change", e => {
    const t = e.target, set = t.dataset.set;
    if (t.dataset.have) {
      const id = base(+t.dataset.have);
      if (t.checked) have.add(id); else have.delete(id);
      save("have", [...have]);
      draw();
    } else if (t.dataset.want) {
      const slot = t.dataset.want, n = Math.min(Lists.WANT_MAX, Math.floor(+t.value));
      change(list => { const p = list.picks[slot][0]; if (n > 0 && n !== Lists.defaultWant(at.cls, slot)) p.want = n; else delete p.want; });
    } else if (set === "suffix") change(list => { if (t.value) list.suffix[open] = t.value; else delete list.suffix[open]; });
    else if (set === "enchant") change(list => { if (t.value) list.enchant[open] = +t.value; else delete list.enchant[open]; });
    else if (set) { pick[set] = set === "later" ? t.checked : t.value; pick.n = 40; $("results").innerHTML = results(); }
  });
  document.addEventListener("input", e => {
    if (e.target.id === "q") { pick.q = e.target.value; pick.n = 40; $("results").innerHTML = results(); }
    if (e.target.id === "search") search(e.target.value);
  });
  document.addEventListener("keydown", e => {
    if (e.key !== "Escape" || $("dialog").open) return;
    if (!$("found").hidden) $("found").hidden = true; else if (open !== null) acts.close();
  });
  $("search").addEventListener("focus", e => search(e.target.value));
  function search(text) {
    const words = text.toLowerCase().split(/\s+/).filter(Boolean);
    $("found").hidden = text.trim().length < 2;
    if ($("found").hidden) return;
    const all = Object.keys(DATA.items).filter(id => { const i = DATA.items[id], n = i.n.toLowerCase(); return !otherSide(i) && sided(+id) === +id && words.every(w => n.includes(w)); });
    all.sort((a, b) => DATA.items[b].l - DATA.items[a].l);
    $("found").innerHTML = all.slice(0, 25).map(id => itemLine(+id, "", { act: "item", label: "Show" })).join("") || '<p class="note" style="padding:8px">No item has that name.</p>';
  }

  ///////////////////////////////////////////////////////////////// tooltips, for a mouse or the keyboard
  const hideTip = () => ($("tip").hidden = true);
  function showTip(target) {
    const d = target.dataset, slot = d.slot && at.tab === "gear" ? +d.slot : null;
    $("tip").innerHTML = d.talent ? talentCard(d.talent) : d.consumable ? consumableCard(+d.consumable) : itemCard(+d.item, slot ? { suffix: at.list.suffix[slot], enchant: at.list.enchant[slot], slot, worn: worn() } : { worn: at.list ? worn() : [] });
    $("tip").hidden = false;
    const r = target.getBoundingClientRect(), t = $("tip").getBoundingClientRect();
    const left = r.width > 420 ? r.left + 340 : r.right + 10; // over the end of a wide row
    $("tip").style.left = Math.max(8, left + t.width > innerWidth - 8 ? r.left - t.width - 10 : left) + "px";
    $("tip").style.top = Math.max(8, Math.min(r.width > 420 && r.bottom + t.height + 8 < innerHeight ? r.bottom + 4 : r.top, innerHeight - t.height - 8)) + "px";
  }
  const tipped = "[data-item], [data-consumable], [data-talent]";
  document.addEventListener("pointerover", e => {
    const target = e.target.closest?.(tipped);
    if (e.pointerType === "mouse" && target && !target.closest("dialog")) showTip(target); else if (!target) hideTip();
  });
  document.addEventListener("focusin", e => { const t = e.target.closest?.("[data-talent]"); if (t) showTip(t); });
  document.addEventListener("focusout", hideTip);
  document.addEventListener("scroll", hideTip, true);

  // another tab of this page may have changed them
  addEventListener("storage", e => { if (e.key === "tzt.lists") { mine = loadMine(); go(); } });
  addEventListener("hashchange", go);
  $("version").textContent = `Data from ${DATA.version}.`;
  go();
})();
