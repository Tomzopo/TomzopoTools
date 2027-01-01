// Checks the website's lists against the addon's. site.rs runs it in Node: it takes the addon's own lists as it shares them (site.lua), and gives
// back some made on the site, for the addon to read.
const assert = require("node:assert");
const Lists = require("../site/lists.js"), DATA = require("../site/data.js");

for (const line of require("node:fs").readFileSync(0, "utf8").split("\n")) {
  const [kind, cls, spec, versionName, setName, text] = line.trim().split("\t");
  const version = Lists.spec(cls, spec).versions.find(v => v.name === versionName);
  const list = kind === "gear" ? Lists.provided(cls, spec, version, version.sets.find(s => s.name === setName)) : Lists.provided(cls, spec, version, { name: "Default" });
  assert.equal(Lists.share(list, kind), text, line);
  assert.equal(Lists.share(Lists.read(text), kind), text, "read and shared again");
}

const made = [];
const find = (cls, slot, want = () => true) => +Object.keys(DATA.items).find(id => Lists.usable(cls, id, slot) && want(DATA.items[id]));

// one with everything there is in every slot, for each class
for (const cls in DATA.classes) {
  const list = Lists.blank(cls, DATA.classes[cls][0].name, "Café! 100% | <b>" + cls);
  list.tags = "PD";
  for (const slot of Lists.SLOTS) {
    const ids = Object.keys(DATA.items).filter(id => Lists.usable(cls, id, slot) && !Lists.twoHanded(id)).map(Number).slice(-8);
    if (!ids.length) continue;
    Lists.equip(list, slot, ids[0]);
    if (list.items[slot] !== ids[0]) continue;
    for (const id of ids.slice(1, 4)) Lists.add(list, slot, id, "situational");
    for (const id of ids.slice(4)) Lists.add(list, slot, id, "alts");
    const enchant = Object.keys(DATA.enchants[slot] || {}).find(e => Lists.enchantFits(cls, slot, e, ids[0]));
    if (enchant) list.enchant[slot] = +enchant;
  }
  for (const slot of Lists.consumeSlots()) {
    const ids = Lists.options(cls, list.spec, slot);
    if (ids.length) list.picks[slot] = [{ id: ids[0], want: 20 }];
  }
  assert(Lists.hasGear(list) && Lists.hasPicks(list));
  assert(list.items[16], "nothing for " + cls + "'s main hand");
  const back = Lists.read(Lists.share(list, "both"));
  assert.equal(Lists.share(back, "both"), Lists.share(list, "both"));
  made.push(Lists.share(list, "gear"), Lists.share(list, "consumes"));
}

// a random suffix, and a slot that only has alternatives
const green = find("MAGE", 9, i => i.z), list = Lists.blank("MAGE", "Fire", "x".repeat(60));
Lists.equip(list, 9, green);
list.suffix[9] = Lists.suffixes(green)[0].name;
assert(Object.values(Lists.suffixes(green)[0].stats).some(n => n > 0));
Lists.add(list, 1, find("MAGE", 1), "alts");
made.push(Lists.share(list, "gear"));
assert.equal(Lists.read(made.at(-1)).name.length, 40);

// swapping from a section, two-handers and off hands, and rings
const war = Lists.blank("WARRIOR", "Arms", "Hands");
const two = find("WARRIOR", 16, i => i.h === 4), shield = find("WARRIOR", 17, i => i.w === 7), axe = find("WARRIOR", 16, i => i.h === 2);
Lists.equip(war, 17, shield);
assert.match(Lists.equip(war, 16, two), /alternatives/);
assert(!war.items[17] && war.alts[17][0] === shield);
Lists.equip(war, 17, shield);
assert(!war.items[16] && war.items[17] === shield && !war.alts[17] && war.alts[16][0] === two);
Lists.equip(war, 16, axe);
Lists.add(war, 16, two, "situational");
assert(!war.alts[16] && war.situational[16][0] === two);
const ring = find("WARRIOR", 11);
Lists.equip(war, 12, ring);
assert.match(Lists.equip(war, 11, ring), /already/);
assert(!Lists.add(war, 11, ring, "alts") && !war.items[11]);
assert(!Lists.usable("MAGE", two, 16) && !Lists.usable("PALADIN", axe, 17) && Lists.usable("ROGUE", find("ROGUE", 17, i => i.h === 2), 16));

// what isn't a list
const good = made[0];
for (const bad of ["", "hello", good.slice(0, -12), good.replace("TZT1", "TZT2"), good.replace("DRUID", "constructor"), good + "+junk", good + "+" + made[2]]) {
  assert.throws(() => Lists.read(bad), /list|specs/, bad.slice(0, 40));
}
console.log(made.join("\n"));
