// Lists of gear and consumables: what goes where, and the text that the addon shares them as. Nothing about the page in here, so that
// tools/site_check.js can run it against the addon. The rules are the addon's: see Gear.lua, and Lists.lua in each of its modules.
var Lists = (function () {
  const DATA = typeof window === "undefined" ? require("./data.js") : window.DATA;

  const SLOTS = [1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18]; // in the order shown and shared
  const SLOT_NAMES = { 1: "Head", 2: "Neck", 3: "Shoulders", 15: "Back", 5: "Chest", 9: "Wrists", 10: "Hands", 6: "Waist", 7: "Legs", 8: "Feet", 11: "Ring 1", 12: "Ring 2", 13: "Trinket 1", 14: "Trinket 2", 16: "Main Hand", 17: "Off Hand", 18: "Ranged / Relic" };
  const PAIRED = { 11: 12, 12: 11, 13: 14, 14: 13 };
  const home = slot => (slot === 12 || slot === 14 ? slot - 1 : slot); // two rings or trinkets share their sections, kept under the first
  const SECTIONS = [["situational", "Situational"], ["alts", "Alternatives"]];
  const TAGS = [["T", "Tank"], ["H", "Healer"], ["D", "Damage"], ["E", "PvE"], ["P", "PvP"]];
  const SLOT_MAX = 40, PRESET_MAX = 30, PICKS_MAX = 10, WANT_MAX = 9999, NAME_MAX = 40, BUILDS_MAX = 30;

  // WowSims' types of armor and weapon. armor: the heaviest they wear. one and two: weapons for one hand and two.
  const AXE = 1, DAGGER = 2, FIST = 3, MACE = 4, HELD = 5, POLEARM = 6, SHIELD = 7, STAFF = 8, SWORD = 9;
  const ONE_HAND = 2, MAIN_HAND = 1, OFF_HAND = 3, TWO_HAND = 4;
  const THROWN = 4, WAND = 5; // and the relics are above
  const CLASSES = {
    DRUID: { id: 11, name: "Druid", color: "#ff7c0a", armor: 2, one: [DAGGER, FIST, MACE, HELD], two: [MACE, POLEARM, STAFF], ranged: [6] },
    HUNTER: { id: 3, name: "Hunter", color: "#aad372", armor: 3, one: [AXE, DAGGER, FIST, SWORD], two: [AXE, POLEARM, STAFF, SWORD], ranged: [1, 2, 3], dual: true },
    MAGE: { id: 8, name: "Mage", color: "#3fc7eb", armor: 1, one: [DAGGER, HELD, SWORD], two: [STAFF], ranged: [5] },
    PALADIN: { id: 2, name: "Paladin", color: "#f48cba", armor: 4, one: [AXE, MACE, HELD, SHIELD, SWORD], two: [AXE, MACE, POLEARM, SWORD], ranged: [7] },
    PRIEST: { id: 5, name: "Priest", color: "#ffffff", armor: 1, one: [DAGGER, MACE, HELD], two: [STAFF], ranged: [5] },
    ROGUE: { id: 4, name: "Rogue", color: "#fff468", armor: 2, one: [AXE, DAGGER, FIST, MACE, HELD, SWORD], two: [], ranged: [1, 2, 3, 4], dual: true },
    SHAMAN: { id: 7, name: "Shaman", color: "#4a8fee", armor: 3, one: [AXE, DAGGER, FIST, MACE, HELD, SHIELD], two: [AXE, MACE, STAFF], ranged: [8] },
    WARLOCK: { id: 9, name: "Warlock", color: "#9b91f2", armor: 1, one: [DAGGER, HELD, SWORD], two: [STAFF], ranged: [5] },
    WARRIOR: { id: 1, name: "Warrior", color: "#c69b6d", armor: 4, one: [AXE, DAGGER, FIST, MACE, HELD, SHIELD, SWORD], two: [AXE, MACE, POLEARM, STAFF, SWORD], ranged: [1, 2, 3, 4], dual: true },
  };
  const TYPE_SLOTS = { 1: [1], 2: [2], 3: [3], 4: [15], 5: [5], 6: [9], 7: [10], 8: [6], 9: [7], 10: [8], 11: [11, 12], 12: [13, 14], 14: [18] };

  const item = id => DATA.items[id];
  const twoHanded = id => !!item(id) && item(id).t === 13 && item(id).h === TWO_HAND;

  // The slots an item goes in.
  function slotsOf(id) {
    const i = item(id);
    if (!i) return [];
    if (i.t !== 13) return TYPE_SLOTS[i.t] || [];
    if (i.w === HELD || i.w === SHIELD || i.h === OFF_HAND) return [17];
    return i.h === ONE_HAND ? [16, 17] : [16];
  }

  // Whether a class can wear an item in a slot.
  function usable(cls, id, slot) {
    const c = CLASSES[cls], i = item(id);
    if (!i || !slotsOf(id).includes(slot)) return false;
    if (i.c && !i.c.includes(c.id)) return false;
    if (i.t === 13) {
      if (slot === 17 && i.w !== HELD && i.w !== SHIELD && !c.dual) return false;
      return (i.h === TWO_HAND ? c.two : c.one).includes(i.w);
    }
    if (i.t === 14) return !i.r || c.ranged.includes(i.r);
    return i.t === 4 || !i.a || i.a <= c.armor;
  }

  // Whether an enchant goes on an item in a slot.
  function enchantFits(cls, slot, enchant, id) {
    const e = (DATA.enchants[slot] || {})[enchant], i = item(id);
    if (!e || (e.class && e.class !== cls)) return false;
    if (slot === 16) return !e.on || twoHanded(id);
    if (slot === 17) return (e.on || null) === (i && i.w === SHIELD ? "Shield" : i && i.w === HELD ? "Off-hand" : null);
    if (slot === 18) return !i || !(i.r >= THROWN);
    return true;
  }

  // The names of the random suffixes an item can have, with the stats each gives it.
  function suffixes(id) {
    const i = item(id);
    if (!i || !i.z) return [];
    return DATA.suffixOptions[i.z[0]].filter(s => DATA.suffixes[s]).map(s => {
      const [name, shares] = DATA.suffixes[s], stats = {};
      for (const stat in shares) stats[stat] = Math.round(shares[stat] * i.z[1] / 10000);
      return { name, stats };
    });
  }

  // By its name, or one it had when it was several specs: cat and bear are both Feral now.
  const spec = (cls, name) => (DATA.classes[cls] || []).find(s => s.name === name || (s.was || []).includes(name));

  ///////////////////////////////////////////////////////////////// making lists
  const blank = (cls, specName, name) => ({ cls, spec: specName, name, tags: "", items: {}, enchant: {}, suffix: {}, situational: {}, alts: {}, presets: [], picks: {} });
  const copy = list => JSON.parse(JSON.stringify(list));
  const listName = name => name.replace(/^PreBiS/, "Pre-Raid").replace(/^BiS/, "Tier 1");

  // A provided list, with the version's consumables, as one like the player's own. Alternatives two rings or trinkets share are put together.
  function provided(cls, specName, version, set) {
    const list = blank(cls, specName, listName(set.name));
    for (const part of ["items", "enchant", "suffix"]) Object.assign(list[part], set[part]);
    for (const [part] of SECTIONS) {
      for (const slot of SLOTS) for (const id of (set[part] || {})[slot] || []) {
        const ids = list[part][home(slot)] || (list[part][home(slot)] = []);
        if (!ids.includes(id) && list.items[slot] !== id && list.items[PAIRED[slot]] !== id) ids.push(id);
      }
    }
    list.presets = copy(set.presets || []);
    const picks = DATA.consumeSets[version.consumes - 1];
    for (const slot in picks) list.picks[slot] = [{ id: picks[slot] }];
    return list;
  }

  const hasGear = list => SLOTS.some(s => list.items[s] || SECTIONS.some(([part]) => (list[part][s] || []).length));
  const hasPicks = list => Object.keys(list.picks).some(slot => list.picks[slot].length);

  ///////////////////////////////////////////////////////////////// changing one
  const section = (list, part, slot) => list[part][home(slot)] || [];
  function remove(list, slot, id) {
    for (const [part] of SECTIONS) {
      const ids = section(list, part, slot).filter(other => other !== id);
      if (ids.length) list[part][home(slot)] = ids; else delete list[part][home(slot)];
    }
  }
  function clear(list, slot) {
    delete list.items[slot];
    delete list.enchant[slot];
    delete list.suffix[slot];
  }

  // Puts an item in a section, or moves it there. False if it's in use in the slot, or there's no room.
  function add(list, slot, id, part) {
    if (list.items[slot] === id || list.items[PAIRED[slot]] === id) return false;
    if (section(list, part, slot).filter(other => other !== id).length >= SLOT_MAX) return false;
    remove(list, slot, id);
    (list[part][home(slot)] || (list[part][home(slot)] = [])).push(id);
    return true;
  }

  // Puts an item in use. From one of the slot's sections, the one before takes its place there. Keeps the enchant if it still fits. Returns what
  // the player should know, if anything: a two-handed weapon and an off hand can't be used together, so one makes way.
  function equip(list, slot, id) {
    const before = list.items[slot];
    if (before === id) return;
    if (list.items[PAIRED[slot]] === id) return item(id).n + " is already in the other slot.";
    const other = slot === 16 ? 17 : slot === 17 ? 16 : 0;
    if (other && list.items[other] === id && item(id).u) return item(id).n + " is unique, and already in the other hand.";
    for (const [part] of SECTIONS) {
      const ids = section(list, part, slot), at = ids.indexOf(id);
      if (at >= 0) before ? ids.splice(at, 1, before) : remove(list, slot, id);
    }
    list.items[slot] = id;
    delete list.suffix[slot];
    if (list.enchant[slot] && !enchantFits(list.cls, slot, list.enchant[slot], id)) delete list.enchant[slot];
    const clash = slot === 16 && twoHanded(id) ? 17 : slot === 17 && twoHanded(list.items[16]) ? 16 : 0;
    const out = clash && list.items[clash];
    if (out) {
      clear(list, clash);
      add(list, clash, out, "alts");
      return item(out).n + " moved to the " + SLOT_NAMES[clash].toLowerCase() + "'s alternatives, to make room.";
    }
  }

  ///////////////////////////////////////////////////////////////// sharing
  const bytes = text => Array.from(new TextEncoder().encode(text));
  const hex = (n, width) => n.toString(16).toUpperCase().padStart(width, "0");
  const encode = text => bytes(text).map(b => (/[0-9A-Za-z]/.test(String.fromCharCode(b)) && b < 128 ? String.fromCharCode(b) : "%" + hex(b, 2))).join("");
  function decode(text) {
    const out = [];
    for (let i = 0; i < text.length; i++) {
      const code = text[i] === "%" && text.slice(i + 1, i + 3).match(/^[0-9A-Fa-f]{2}$/);
      if (code) { out.push(parseInt(code[0], 16)); i += 2; } else out.push(...bytes(text[i]));
    }
    return new TextDecoder().decode(new Uint8Array(out));
  }
  function checksum(text) { // Adler-32
    let a = 1, b = 0;
    for (const byte of bytes(text)) { a = (a + byte) % 65521; b = (b + a) % 65521; }
    return hex(b, 4) + hex(a, 4);
  }
  const readID = text => (/^\d{1,9}$/.test(text || "") && +text > 0 ? +text : null);

  // One line, without control characters or the game's colour codes, and no longer than the addon keeps.
  function cleanName(name) {
    name = (name || "").replace(/[\u0000-\u001f\u007f|]/g, " ").replace(/\s+/g, " ").trim();
    let out = "";
    for (const letter of name) { if (bytes(out + letter).length > NAME_MAX) break; out += letter; }
    return out.trim();
  }

  // list.build: { name, icon, of }, for one that's a build of a list, as the addon's Lists.lua has it. of: another build of the list before it in the
  // text, and not the first. Texts of several have a + between them.
  function pack(format, list, body, build) {
    const tags = TAGS.map(([id]) => id).filter(id => (list.tags || "").includes(id)).join("");
    const parts = [format, list.cls, encode(list.spec), encode(cleanName(list.name) || "My list")];
    if (list.icon) parts.push("i:" + list.icon); // the game's number for it, kept from the addon
    if (tags) parts.push("t:" + tags);
    if (build) parts.push((build.of ? "o:" : "b:") + encode(build.name) + (build.icon && !build.of ? ":" + build.icon : ""));
    const text = [...parts, body].join("!");
    return text + "!" + checksum(text);
  }

  function packGear(list) {
    const parts = [];
    for (const slot of SLOTS) {
      if (list.items[slot]) parts.push([slot, list.items[slot], list.enchant[slot] || 0, encode(list.suffix[slot] || "")].join(":"));
      for (const [part] of SECTIONS) {
        const ids = list[part][slot];
        if (ids && ids.length) parts.push(part[0] + slot + ":" + ids.join(","));
      }
    }
    for (const p of list.presets || []) {
      parts.push("p:" + encode(p.name) + ":" + SLOTS.filter(s => s in p.items).map(s => s + ":" + p.items[s]).join(","));
    }
    return pack("TZT1", list, parts.join("!"), list.build);
  }

  const consumeSlots = () => DATA.consumeSections.flatMap(s => s.slice(1).map(([slot]) => slot));
  function packPicks(list) {
    const parts = [];
    for (const slot of consumeSlots()) {
      const picks = list.picks[slot] || [];
      if (picks.length) parts.push("c" + encode(slot) + ":" + picks.map(p => p.id + ":" + (p.want || 0)).join(","));
    }
    return pack("TZC1", list, parts.join("!"), hasGear(list) ? null : list.build);
  }
  // what: "gear", "consumes" or "both", which the addon links to each other
  const share = (list, what) => (what === "gear" ? packGear(list) : what === "consumes" ? packPicks(list) : packGear(list) + "+" + packPicks(list));

  function readGear(list, part) {
    const preset = part.match(/^p:([^:]+):(.*)$/);
    if (preset) {
      const name = cleanName(decode(preset[1]));
      if (!name || list.presets.length >= PRESET_MAX || list.presets.some(p => p.name === name)) return;
      const items = {};
      for (const [, slot, id] of preset[2].matchAll(/(\d+):(\d+)/g)) if (SLOT_NAMES[+slot] && (id === "0" || readID(id))) items[+slot] = +id;
      return list.presets.push({ name, items });
    }
    const found = part.match(/^([sa]?)(\d+):(.+)$/);
    if (!found || !SLOT_NAMES[+found[2]]) return;
    const slot = +found[2];
    if (found[1]) {
      const ids = [...new Set(found[3].split(",").map(readID).filter(Boolean))].slice(0, SLOT_MAX);
      if (ids.length) list[found[1] === "s" ? "situational" : "alts"][slot] = ids;
      return;
    }
    const [, id, enchant, suffix] = found[3].match(/^(\d+):(\d+):([^:]*)$/) || [];
    if (!readID(id)) return;
    list.items[slot] = +id;
    if (readID(enchant) && (DATA.enchants[slot] || {})[+enchant]) list.enchant[slot] = +enchant;
    if (suffix && /^of [A-Za-z ']{1,37}$/.test(decode(suffix))) list.suffix[slot] = decode(suffix);
  }

  function readPicks(list, part) {
    const found = part.match(/^c([^:]+):(.+)$/), slot = found && decode(found[1]);
    if (!found || !Object.hasOwn(DATA.consumeOptions, slot)) return;
    const picks = [];
    for (const [, id, want] of found[2].matchAll(/(\d+):(\d+)/g)) {
      const c = DATA.consumables[+id];
      if (!DATA.consumeOptions[slot].includes(+id) || (c.classes && !c.classes[list.cls]) || picks.length >= PICKS_MAX || picks.some(p => p.id === +id)) continue;
      picks.push(readID(want) ? { id: +id, want: Math.min(+want, WANT_MAX) } : { id: +id });
    }
    if (picks.length) list.picks[slot] = picks;
  }

  // One text, without a + in it: { gear, list, of, link }, the last two as in the addon's Lists.lua.
  function readOne(text) {
    const found = text.match(/^(TZT|TZC)(\d+)!/);
    if (!found) throw new Error("That isn't a list from Tomzopo Tools.");
    if (found[2] !== "1") throw new Error("That list is from a newer version of Tomzopo Tools than this page can read.");
    const whole = text.match(/^(.*)!([0-9A-Fa-f]+)$/);
    if (!whole || whole[2] !== checksum(whole[1])) throw new Error("Part of the list is missing or changed. Copy all of it and try again.");
    const [, cls, specName, name, ...parts] = whole[1].split("!");
    if (!Object.hasOwn(DATA.classes, cls || "") || !spec(cls, decode(specName || ""))) throw new Error("That list is for a spec this page doesn't have.");
    const gear = found[1] === "TZT", list = blank(cls, spec(cls, decode(specName)).name, cleanName(decode(name || "")) || "Imported list");
    let of = false, link = null;
    for (const part of parts) {
      if (/^i:\d{1,9}$/.test(part) && !list.icon) list.icon = +part.slice(2);
      if (/^t:[A-Z]+$/.test(part) && !list.tags) list.tags = TAGS.map(([id]) => id).filter(id => part.slice(2).includes(id)).join("");
      const build = part.match(/^([bo]):([^:]+)(?::(\d{1,9}))?$/);
      if (build && !list.build) {
        of = build[1] === "o";
        list.build = { name: cleanName(decode(build[2])) || "Standard" };
        if (!of && readID(build[3])) list.build.icon = +build[3];
      }
      if (/^l:\d{1,9}$/.test(part)) link = +part.slice(2);
      (gear ? readGear : readPicks)(list, part);
    }
    return { gear, list, of, link };
  }

  // Reads the lists in a text. It can come from anyone, so nothing in it is trusted. Throws what's wrong, for the player. There are no builds
  // here, so each build of a list is one of its own, named like "Shots: Melee". Consumables go into the gear lists linked to them.
  function readAll(text) {
    const all = (text || "").replace(/\s/g, "").split("+").map(readOne);
    const same = (a, b) => a.list.cls === b.list.cls && a.list.spec === b.list.spec;
    let first = null;
    for (const one of all) {
      if (!one.of) { first = one; one.builds = [one]; } else if (first && first.gear === one.gear && same(first, one)) {
        one.first = first;
        if (first.builds.push(one) > BUILDS_MAX) throw new Error("That list has more than " + BUILDS_MAX + " builds, which is too many to import.");
      }
    }
    for (const { builds } of all) {
      if (!builds || builds.length < 2) continue;
      const name = builds[0].list.name;
      for (const { list } of builds) list.name = cleanName(name + (list.build ? ": " + list.build.name : ""));
    }
    for (const one of all) if (one.of || one.builds.length > 1) delete one.list.build; // a list with just the one keeps its name, for the addon
    const gear = all.filter(one => one.gear), consumes = all.filter(one => !one.gear && !one.first), used = new Set();
    const links = gear.some(one => one.link !== null);
    gear.forEach((one, i) => {
      const linked = links ? consumes[one.link - 1] : i === 0 && consumes.at(-1); // without links in it, it's just the two
      if (!linked || !same(one, linked)) return;
      one.list.picks = copy(linked.list.picks);
      used.add(linked);
    });
    return all.filter(one => !used.has(one)).map(one => one.list);
  }

  // The same for a text with just one list, or a gear list and its consumables.
  function read(text) {
    const lists = readAll(text);
    if (lists.length > 1) throw new Error("There's more than one list in that.");
    return lists[0];
  }

  ///////////////////////////////////////////////////////////////// consumables
  const defaultWant = (cls, slot) => (slot !== "ammo" ? 1 : cls === "HUNTER" ? 1000 : 200);

  // What fits a slot, for the class and something the spec wants.
  function options(cls, specName, slot) {
    const wanted = spec(cls, specName).stats;
    return DATA.consumeOptions[slot].filter(id => {
      const c = DATA.consumables[id];
      if (c.classes && !c.classes[cls]) return false;
      if (c.mana && (cls === "WARRIOR" || cls === "ROGUE")) return false;
      if (c.melee && !wanted.includes("Attack Power")) return false;
      return !c.stats || c.stats.some(s => wanted.includes(s[0]));
    });
  }

  // The stats of a slot's pick that another elixir or scroll gives already: { stat: that one's ID }. Of two the same, the first counts.
  function covered(list, slot) {
    const slots = consumeSlots(), pick = s => DATA.consumables[((list.picks[s] || [])[0] || {}).id];
    const c = pick(slot), out = {};
    if (!c || !c.elixir) return out;
    for (const [stat, amount] of c.stats || []) {
      let most = amount, by = null;
      slots.forEach((other, i) => {
        const o = other !== slot && pick(other);
        if (!o || !o.elixir) return;
        for (const [name, n] of o.stats || []) {
          if (name === stat && (n > most || (n === most && !by && i < slots.indexOf(slot)))) { most = n; by = list.picks[other][0].id; }
        }
      });
      if (by) out[stat] = by;
    }
    return out;
  }

  return {
    SLOTS, SLOT_NAMES, PAIRED, SECTIONS, TAGS, CLASSES, WANT_MAX, slotsOf, usable, twoHanded, enchantFits, suffixes, spec, blank, copy, listName, provided,
    hasGear, hasPicks, section, remove, clear, add, equip, cleanName, share, read, readAll, defaultWant, options, covered, consumeSlots,
  };
})();
if (typeof module !== "undefined") module.exports = Lists;
