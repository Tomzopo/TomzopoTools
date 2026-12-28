"""Builds the addons' data from a checkout of github.com/wowsims/forever: the specs for the core, and a Data.lua for each module.
usage: python3 build_data.py <wowsims checkout> <folder the addons are in>"""
import json, os, re, subprocess, sys
import consumables

repo, out = sys.argv[1:]
SPECS = os.path.join(repo, "ui/specs")
names = json.load(open(os.path.join(repo, "sim/siml/names.json"), encoding="utf-8"))
db = json.load(open(os.path.join(repo, "assets/database/db.json"), encoding="utf-8"))
ITEMS = {i["id"]: i for i in db["items"]}
NPC = {n["id"]: n["name"] for n in db["npcs"]}
ZONE = {z["id"]: z["name"] for z in db["zones"]}
FACTION = {f["id"]: f["name"] for f in db["factions"]}
SUFFIX = {s["id"]: s["name"] for s in db["randomSuffixes"]}
CONSUMES = consumables.Consumables(repo, db, names)
PROF = {1: "Alchemy", 2: "Blacksmithing", 3: "Enchanting", 4: "Engineering", 5: "Herbalism",
        6: "Inscription", 8: "Leatherworking", 9: "Mining", 10: "Skinning", 11: "Tailoring"}
REP = {4: "Neutral", 5: "Friendly", 6: "Honored", 7: "Revered", 8: "Exalted"}
SLOT = dict(head=1, neck=2, shoulder=3, back=15, chest=5, wrist=9, hands=10, waist=6, legs=7, feet=8,
            finger1=11, finger2=12, trinket1=13, trinket2=14, main_hand=16, off_hand=17, ranged=18)
ORDER = list(SLOT)  # the JSON files list items in this order

def load(path):
    """-> {slotID: (itemID, suffixID or None, enchantID or None)}"""
    p = os.path.join(SPECS, path)
    res = {}
    if p.endswith(".json"):
        for slot, it in zip(ORDER, json.load(open(p, encoding="utf-8"))["items"]):
            if it.get("id"):
                res[SLOT[slot]] = (it["id"], it.get("randomSuffix"), it.get("enchant"))
        return res
    text = open(p, encoding="utf-8").read()
    if path.endswith("defaults.siml"):
        text = re.search(r"^gear:\n((?:[ \t]+.*\n)+)", text, re.M).group(1)
    for line in text.splitlines():
        item, _, enchant = line.split("//")[0].partition("+")
        t, enchant = item.split(), enchant.strip()
        if not t or t[0] not in SLOT:
            continue
        iid = names["items"][t[1]]
        assert isinstance(iid, int), (path, t, iid)
        res[SLOT[t[0]]] = (iid, names["suffixes"][t[2]] if len(t) > 2 else None,
                           names["enchants"][enchant]["effectId"] if enchant else None)
    return res

def source(i):
    parts = []
    for s in i.get("sources", []):
        if "drop" in s:
            d = s["drop"]
            who = NPC.get(d.get("npcId")) or d.get("otherName")
            bits = [b for b in (who, ZONE.get(d.get("zoneId"))) if b]
            parts.append(", ".join(bits) or "Drop")
        elif "crafted" in s:
            parts.append("Crafted: " + PROF.get(s["crafted"].get("profession"), "profession"))
        elif "quest" in s:
            parts.append("Quest: " + s["quest"].get("name", "unknown"))
        elif "soldBy" in s:
            v = s["soldBy"]
            parts.append("Vendor: " + ", ".join(b for b in (v.get("npcName") or NPC.get(v.get("npcId")), ZONE.get(v.get("zoneId"))) if b))
        elif "rep" in s:
            r = s["rep"]
            parts.append("%s (%s)" % (FACTION.get(r.get("repFactionId"), "Reputation"), REP.get(r.get("repLevel"), "reputation")))
        elif "pvp" in s:
            parts.append("PvP reward")
    parts = list(dict.fromkeys(parts))
    return "; ".join(parts[:2]) + (" (+%d more)" % (len(parts) - 2) if len(parts) > 2 else "")

R, W, M, H, WR = "rogue/dps/gear_sets/", "warlock/dps/gear_sets/", "mage/dps/gear_sets/", "hunter/dps/gear_sets/", "warrior/dps/gear_sets/"
WP, PR, PP = "warrior/protection/gear_sets/", "paladin/retribution/gear_sets/", "paladin/protection/gear_sets/"
HEAL = [("BiS", None), ("PreBiS", None)]
def two(b, p): return [("BiS", b), ("PreBiS", p)]
def one(sets): return [("Standard", sets)]
def hunter(k): return two(H + "bis_%s.gear.siml" % k, H + "prebis_%s.gear.siml" % k) + [("PreBiS (Cheap)", H + "prebis_%s_cheap.gear.siml" % k)]
D = "druid/"

TWINS = {19120: 270275}  # Horde item: the Alliance's version of it, the same trinket from another quest
# class: [(spec, icon, [(version, [(list, file)], credit if not WowSims)])]
CLASSES = {
 "DRUID": [("Balance", "Spell_Nature_StarFall", one(two(D + "balance/defaults.siml", D + "balance/gear_sets/pre_raid.gear.siml"))),
           ("Feral Cat", "Ability_Druid_CatForm", [("Cat", [("Default", D + "feralcat/gear_sets/cat.gear.siml")]), ("Hybrid", [("Default", D + "feralcat/gear_sets/hybrid.gear.siml")])]),
           ("Feral Bear", "Ability_Racial_BearForm", [("Bear", [("Default", D + "feralbear/gear_sets/bear.gear.siml")]), ("Hybrid", [("Default", D + "feralbear/gear_sets/hybrid.gear.siml")])]),
           ("Restoration", "Spell_Nature_HealingTouch", one(HEAL))],
 "HUNTER": [("Beast Mastery", "Ability_Druid_FerociousBite", one(hunter("turret"))),
            ("Marksmanship", "Ability_Marksmanship", one(hunter("turret"))),
            ("Survival", "Ability_Hunter_SwiftStrike", [("Melee weave", hunter("weave")), ("Melee", hunter("melee")), ("Ranged", hunter("turret"))])],
 "MAGE": [("Arcane", "Spell_Holy_MagicalSentry", one(two(M + "raidArcane.gear.json", M + "preraid.gear.json"))),
          ("Fire", "Spell_Fire_FlameBolt", one(two(M + "raidFire.gear.json", M + "preraidFire.gear.json"))),
          ("Frost", "Spell_Frost_FrostBolt02", one(two(M + "raidFrost.gear.json", M + "preraidFrost.gear.json")))],
 "PALADIN": [("Holy", "Spell_Holy_HolyBolt", one(HEAL)),
             ("Protection", "Spell_Holy_DevotionAura", [("Balanced", [("BiS", PP + "balanced_bis.gear.siml")]), ("Offensive", [("BiS", PP + "offensive_bis.gear.siml")])]),
             ("Retribution", "Spell_Holy_AuraOfLight", [("Unsealed Wrath", two(PR + "p1_unsealed_wrath.gear.siml", PR + "default.gear.siml")), ("Holy Shock", two(PR + "p1_holy_shock.gear.siml", PR + "holy_shock.gear.siml"))])],
 "PRIEST": [("Discipline", "Spell_Holy_WordFortitude", one(HEAL)), ("Holy", "Spell_Holy_GreaterHeal", one(HEAL)),
            ("Shadow", "Spell_Shadow_ShadowWordPain", one(two("priest/dps/defaults.siml", "priest/dps/gear_sets/pre_raid.gear.siml")))],
 "ROGUE": [("Assassination", "Ability_Rogue_Eviscerate", [("Mutilate", two(R + "muti/muti.gear.json", R + "muti/muti_preraid.gear.json"))]),
           ("Combat", "Ability_BackStab", [("Sinister Strike", two(R + "sinister/sinister_ar.gear.json", R + "sinister/sinister_preraid.gear.json")),
                                           ("Backstab", two(R + "backstab/backstab.gear.json", R + "backstab/backstab_preraid.gear.json"))]),
           ("Subtlety", "Ability_Stealth", [("Hemorrhage", two(R + "hemo/hemo.gear.json", R + "hemo/hemo_preraid.gear.json"))])],
 "SHAMAN": [("Elemental", "Spell_Nature_Lightning", one(two("shaman/elemental/defaults.siml", "shaman/elemental/gear_sets/pre_raid.gear.siml") + [("PreBiS (Budget)", "shaman/elemental/gear_sets/pre_raid_budget.gear.siml")])),
            ("Enhancement", "Spell_Nature_LightningShield", one(two("shaman/enhancement/defaults.siml", "shaman/enhancement/gear_sets/pre_raid.gear.siml"))),
            ("Restoration", "Spell_Nature_MagicImmunity", one(HEAL))],
 "WARLOCK": [("Affliction", "Spell_Shadow_DeathCoil", [("Wrack", two(W + "aff_wrack.gear.json", W + "aff_wrack_preraid.gear.json"))]),
             ("Demonology", "Spell_Shadow_Metamorphosis", [("Fire Brand", two(W + "demo_fire_brand.gear.json", W + "demo_fire_brand_preraid.gear.json")), ("Shadow Brand", two(W + "demo_shadow_brand.gear.json", W + "demo_shadow_brand_preraid.gear.json"))]),
             ("Destruction", "Spell_Shadow_RainOfFire", one(two(W + "destro.gear.json", W + "destro_preraid.gear.json")))],
 "WARRIOR": [("Arms", "Ability_Warrior_SavageBlow", one(two(WR + "bis_arms.gear.json", WR + "prebis_arms.gear.json"))),
             ("Fury", "Ability_Warrior_InnerRage", [("Dual wield", two(WR + "bis_fury.gear.json", WR + "prebis_fury.gear.json")), ("Two-handed", two(WR + "bis_fury_2h.gear.json", WR + "prebis_fury_2h.gear.json"))]),
             ("Protection", "Ability_Warrior_DefensiveStance", [("Balanced", two(WP + "bis_balanced.gear.json", WP + "prebis_balanced.gear.json")), ("Offensive", two(WP + "bis_offensive.gear.json", WP + "prebis_offensive.gear.json"))])],
}
# The sim's page for each spec: its own where there is one, otherwise the class's.
def sim_page(cls, spec):
    own = spec.lower().replace(" ", "")
    shared = "healer" if cls == "PRIEST" and spec != "Shadow" else "dps"
    for page in (own, shared):
        path = "%s/%s" % (cls.lower(), page)
        if os.path.exists(os.path.join(SPECS, path, "spec.ts")): return path
    raise SystemExit("no sim page for %s %s" % (cls, spec))
q = lambda s: json.dumps(s, ensure_ascii=False)
rev = subprocess.check_output(["git", "-C", repo, "log", "-1", "--format=%h %cs"], text=True).strip()
HEAD = ["-- Generated by build_data.py from github.com/wowsims/forever (MIT, (c) wowsims team). Do not edit.",
        "local _, ns = ..."]
# The core has the specs and their versions; each module has its own part of them, by the same names.
CORE = HEAD + ["ns.DataVersion = " + q(rev), "ns.Classes = {"]
L = HEAD + ["ns.Classes = {"]
CONS = HEAD + ["ns.Classes = {"]
BETTER = {911: 8737}  # Boots - Minor Speed, which many lists still use, to Boots - Speed
ENCHANT = {}  # {slotID: {enchantIDs the lists use}}
used, missing, files, nosrc, nsets, blank = set(), set(), set(), 0, 0, 0
SETTINGS = []  # sim settings, shared by the lists that use the same ones
def lua_list(label, path):
    global nsets, blank
    alts, url, tier, settings = {}, None, None, None
    if isinstance(path, tuple): g, alts, url, tier, settings = (*path, None, None)[:5]
    else:
        g = load(path) if path else {}
        files.add(path)
    nsets += 1; blank += not path
    for ids in alts.values():
        used.update(ids); missing.update(i for i in ids if i not in ITEMS)
    assert not path or len(g) >= 15, (path, g)
    for iid, *_ in g.values():
        used.add(iid)
        if iid not in ITEMS: missing.add(iid)
    g = {s: (i, suffix, BETTER.get(e, e)) for s, (i, suffix, e) in g.items()}
    for s in g:
        if g[s][2]: ENCHANT.setdefault(s, set()).add(g[s][2])
    items = ", ".join("[%d] = %d" % (s, g[s][0]) for s in sorted(g))
    suf = ", ".join("[%d] = %s" % (s, q(SUFFIX.get(g[s][1], "random suffix"))) for s in sorted(g) if g[s][1])
    for field, at in (("suffixID", 1), ("enchant", 2)):
        ids = ", ".join("[%d] = %d" % (s, g[s][at]) for s in sorted(g) if g[s][at])
        if ids: items += " }, %s = { %s" % (field, ids)
    if settings:
        if settings not in SETTINGS: SETTINGS.append(settings)
        settings = SETTINGS.index(settings) + 1
    return "{ name = %s, %sitems = { %s }%s%s }" % (q(label), ("url = %s, " % q(url) if url else "") + ("settings = %d, " % settings if settings else ""), items, (", suffix = { %s }" % suf if suf else "") + (", alts = { %s }" % ", ".join("[%d] = { %s }" % (s, ", ".join(map(str, alts[s]))) for s in sorted(alts) if alts[s]) if alts else ""),
        ",\n        tier = " + lua_list(label + " (tier)", tier) if tier else "")
for cls, specs in CLASSES.items():
    for part in (CORE, L, CONS): part.append("  %s = {" % cls)
    for spec, icon, versions in specs:
      CORE.append("    { name = %s, icon = %s, sim = %s, versions = { %s } }," % (q(spec), q(icon), q(sim_page(cls, spec)), ", ".join("{ name = %s }" % q(v[0]) for v in versions)))
      L.append("    { name = %s, versions = {" % q(spec))
      picks = []
      for version, sets, *credit in versions:
        # the same consumables for all its lists; no off hand if the lists have none
        best = sets[0][1]
        off_hand = not best or 17 in (best[0] if isinstance(best, tuple) else load(best))
        consumes = CONSUMES.recommended(consumables.preset(cls, spec, version), off_hand)
        picks.append("{ name = %s, consumes = %d }" % (q(version), consumes))
        L.append("     { name = %s, %ssets = {" % (q(version), "credit = %s, " % q(credit[0]) if credit else ""))
        for label, path in sets:
            L.append("      %s," % lua_list(label, path))
        L.append("     } },")
      L.append("    } },")
      CONS.append("    { name = %s, stats = { %s }, versions = { %s } }," % (q(spec), ", ".join("[%s] = true" % q(s) for s in CONSUMES.relevant(sim_page(cls, spec))), ", ".join(picks)))
    for part in (CORE, L, CONS): part.append("  },")
TWINS = {h: a for h, a in sorted(TWINS.items()) if h in used or a in used}
used.update(TWINS, TWINS.values())
L += ["}", "-- [Horde item] = the Alliance's version of it", "ns.FactionTwins = {"]
L += ["  [%d] = %d," % t for t in TWINS.items()]
L += ["}", "-- { start of a sim link, its checksum }: see TomzopoTools_Export/Export.lua", "ns.SimSettings = {"]
L += ["  { %s, %d, %d }," % (q(s), a, b) for s, a, b in SETTINGS]
L += ["}", "-- [itemID] = { name, quality, source }", "ns.Items = {"]
for iid in sorted(used):
    i = ITEMS[iid]
    s = source(i)
    if not s: print("no source:", iid, i["name"])
    s = s; nosrc += not s
    L.append("  [%d] = { %s, %d, %s }," % (iid, q(i["name"]), i.get("quality", 1), q(s)))
L.append("}")
# One enchant ID can be several enchants, told apart by the type of item they go on.
EFFECT = json.load(open(os.path.join(repo, "assets/enchants/descriptions.json"), encoding="utf-8"))
ITEM_TYPE = {1: 1, 2: 2, 3: 3, 15: 4, 5: 5, 9: 6, 10: 7, 7: 9, 8: 10, 16: 13, 17: 13, 18: 14}
def enchant_info(eid, slot):
    """-> its effect, always written "+7 Agility", its name, and the item or spell that puts it on"""
    rows = [e for e in db["enchants"] if e["effectId"] == eid and ITEM_TYPE[slot] in [e["type"], *e.get("extraTypes", [])]]
    assert rows, (eid, slot)
    effect = EFFECT[str(eid)]
    if not effect.startswith("+"): effect = re.sub(r"([A-Z][A-Za-z ]*?) (\+\d+%?)", r"\2 \1", effect)
    row = max(rows, key=lambda e: e.get("quality", 0))
    by = "item = %d" % row["itemId"] if row.get("itemId") else "spell = %d" % row["applySpellIds"][0]
    return "{ %s, %s, %s }" % (q(effect), q(row["name"]), by)
L += ["-- [slotID] = { [enchantID] = { effect, name, item or spell that puts it on } }", "ns.Enchants = {"]
for s in sorted(ENCHANT):
    L.append("  [%d] = { %s }," % (s, ", ".join("[%d] = %s" % (i, enchant_info(i, s)) for i in sorted(ENCHANT[s]))))
L.append("}")
# Anything called a shirt or tabard; the addon asks the game which slot each really fits.
left = json.load(open(os.path.join(repo, "assets/database/leftover_db.json"), encoding="utf-8"))
cosmetic = {i["id"]: i["name"] for d in (left, db) for i in d["items"] if re.search(r"shirt|tabard", i["name"], re.I)}
L += ["ns.CosmeticNames = {"] + ["  [%d] = %s," % (i, q(cosmetic[i])) for i in sorted(cosmetic)] + ["}"]
print("shirt and tabard candidates", len(cosmetic))
# The sim writes talents as a digit each, in the order of its own trees. definitionId is the game's ID for a talent.
TALENTS = HEAD + ["-- class = { its three trees, each the game's IDs of its talents in the sim's order }", "ns.Talents = {"]
for cls in CLASSES:
    trees = json.load(open(os.path.join(repo, "ui/sim/talents/trees/%s.json" % cls.lower()), encoding="utf-8"))
    assert len(trees) == 3 and all(t["maxPoints"] < 10 for tree in trees for t in tree["talents"]), cls
    TALENTS.append("  %s = {" % cls)
    TALENTS += ["    { %s }, -- %s" % (", ".join(str(t["definitionId"]) for t in tree["talents"]), tree["name"]) for tree in trees]
    TALENTS.append("  },")
for path, part in (("TomzopoTools/Specs.lua", CORE + ["}"]), ("TomzopoTools_Gear/Data.lua", L), ("TomzopoTools_Export/Data.lua", TALENTS + ["}"]),
                   ("TomzopoTools_Consumables/Data.lua", CONS + ["}"] + CONSUMES.lua(q, PROF))):
    open(os.path.join(out, path), "w", encoding="utf-8").write("\n".join(part) + "\n")
print("sets", nsets, "gear files", len(files - {None}), "blank", blank, "items", len(used), "missing from db", sorted(missing), "without source", nosrc)
