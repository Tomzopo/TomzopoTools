"""The consumables part of Data.lua: what WowSims recommends for each list, and what else fits each slot.
A slot is a set of consumables that replace one another: WowSims' "exclusive groups", and its one pick of
flask, food, potions and so on. See docs/consumables.md in its repo. Used by build_data.py."""
import json, os, re

POTION, FLASK, FOOD, SCROLL, EXPLOSIVE, IMBUE, OTHER, ELIXIR, CONJURED, WEAPON_IMBUE = 1, 2, 3, 4, 5, 6, 7, 11, 12, 13
STONE, COAT, CHILI, SAPPER = ("mh_imbue", "oh_imbue"), ("mh_weapon_imbue", "oh_weapon_imbue"), 12217, 10646
# Slot, in the order shown: [(section, [(slot, label)])]. The elixir and scroll slots are WowSims' group names.
GROUPS = ["Strength", "Agility", "Critical Strike", "Attack Power", "Physical Damage", "Spell Power", "Fire Spell Power",
          "Frost Spell Power", "Shadow Spell Power", "Holy Spell Power", "Nature Spell Power", "Healing", "Intellect", "Spirit",
          "Mana Regeneration", "Health", "Stamina", "Armor", "Health Regeneration", "Shadow Resistance", "Familiar"]
SECTIONS = [("Flask", [("flask", "Flask")]),
            ("Elixirs and scrolls", [(g, g) for g in GROUPS]),
            ("Food and drink", [("food", "Food"), ("chili", "Extra food"), ("Rum", "Rum")]),
            ("Weapons", [("mh_imbue", "Main hand stone or oil"), ("oh_imbue", "Off hand stone or oil"),
                         ("mh_weapon_imbue", "Main hand imbue"), ("oh_weapon_imbue", "Off hand imbue")]),
            ("Potions (shared cooldown)", [("offensive_pot", "Offensive"), ("defensive_pot", "Defensive"), ("resource_pot", "Resource")]),
            ("Other", [("Zanza", "Blasted Lands"), ("conjured", "Conjured"), ("explosive", "Explosive"), ("sapper", "Sapper charge")])]
SLOTS = [slot for _, slots in SECTIONS for slot, _ in slots]
# Elixirs not typed as such, in the slot of the stat they share with them, as WowSims' settings show them.
WITH_ELIXIRS = {12451: "Strength", 12460: "Attack Power", 5206: "Physical Damage"}
POTION_SLOT = {1: "resource_pot", 2: "defensive_pot", 3: "offensive_pot"}
CLASS = {1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 7: "SHAMAN", 8: "MAGE", 9: "WARLOCK", 11: "DRUID"}
STAT = {0: "Strength", 1: "Agility", 2: "Stamina", 3: "Intellect", 4: "Healing", 5: "Spell Damage", 6: "Arcane Damage", 7: "Fire Damage",
        8: "Frost Damage", 9: "Holy Damage", 10: "Nature Damage", 11: "Shadow Damage", 13: "Spirit", 14: "Attack Power", 15: "Ranged Attack Power",
        17: "Hit Rating", 18: "Crit Rating", 19: "Haste Rating", 21: "Expertise Rating", 22: "Defense", 27: "Armor", 28: "Armor", 29: "Health",
        30: "Mana", 31: "Mana per 5", 32: "Arcane Resistance", 33: "Fire Resistance", 34: "Frost Resistance", 35: "Nature Resistance",
        36: "Shadow Resistance", 37: "Physical Damage", 38: "Armor", 39: "Health per 5"}
MOB = {1: "Beasts", 2: "Demons", 4: "Elementals"}
MANA = re.compile(r"\bMana\b|(Demonic|Dark) Rune$")
MELEE = {CHILI, 12404, 12643}  # and the plain stones, which only add weapon damage
MIN_LEVEL = 35  # weaker ranks are left out, unless a slot has nothing better

def stats_of(unit, where=None):
    """-> [(label, amount, is a percentage, where it counts)]"""
    rows, pseudo = {}, {i: v for i, v in enumerate(unit.get("pseudoStats", [])) if v}
    for i, v in enumerate(unit.get("stats", [])):
        if v: rows[STAT[i]] = rows.get(STAT[i], 0) + v
    if rows.get("Attack Power") == rows.get("Ranged Attack Power"): rows.pop("Ranged Attack Power", None)
    out = [(k, v, False, where) for k, v in rows.items()]
    if 14 in pseudo: out.append(("Crit" if 15 in pseudo else "Melee Crit", pseudo[14], True, where))
    if 12 in pseudo: out.append(("Hit", pseudo[12], True, where))
    if 20 in pseudo: out.append(("Melee Haste", pseudo[20], True, where))
    return out

class Consumables:
    def __init__(self, repo, db, names):
        self.specs, self.names = os.path.join(repo, "ui/specs"), names["items"]
        self.db = {c["id"]: c for c in db["consumables"]}
        ts = open(os.path.join(repo, "ui/features/settings/model/consumables_auto_gen.ts"), encoding="utf-8").read()
        self.ts = {n: int(i) for n, i in re.findall(r"export const (\w+) = \{ id: (\d+) \}", ts)}
        self.sets = []  # recommended sets, shared by the versions that use the same one
        self.picked = set()

    def slots(self, c):
        """The slots a consumable can go in; none for the ones the addon leaves out."""
        i, kind, group = c["id"], c.get("type"), c.get("groupName")
        if i in WITH_ELIXIRS: return [WITH_ELIXIRS[i]]
        if i == CHILI: return ["chili"]
        if i == SAPPER: return ["sapper"]
        if group: return [group] if group in SLOTS else []  # not the holiday foods
        if kind == POTION: return [POTION_SLOT[k] for k in sorted(c.get("potionClasses", []))]
        return {FLASK: ["flask"], FOOD: ["food"], EXPLOSIVE: ["explosive"], CONJURED: ["conjured"], IMBUE: STONE, WEAPON_IMBUE: COAT}.get(kind, [])

    def read(self, path):
        """A preset's consumables -> {field: [itemIDs]}. path is a .siml file, or a presets.ts and one of its names."""
        path, _, const = path.partition("#")
        text = open(os.path.join(self.specs, path), encoding="utf-8").read()
        if path.endswith(".json"):
            spec = json.loads(text)["player"]["consumables"]
            return {re.sub(r"(Id|Ids)$", "", k): v if isinstance(v, list) else [v] for k, v in spec.items()}
        if const:
            body = re.search(r"export const %s = ConsumesSpec\.create\(\{\n(.*?)\n\}\);" % const, text, re.S).group(1)
            res = {}
            for base in re.findall(r"\.\.\.(\w+)", body): res.update(self.read(path + "#" + base))
            for field, value in re.findall(r"(\w+?)Ids?: (\[.*?\]|[^,]+),", body, re.S):
                res[field] = [self.ts[n] for n in re.findall(r"Consumables\.(\w+)\.id", value)]
            return res
        body = re.search(r"^consumables:\n((?:[ \t]+.*\n?)+)", text, re.M).group(1)
        res = {}
        for field, value in re.findall(r"^  (\w+) (.*(?:\n {3,}.*)*)", body, re.M):
            res[re.sub(r"_(\w)", lambda m: m[1].upper(), field)] = [self.names[n] for n in re.split(r"[,\s]+", value.strip())]
        return res

    def recommended(self, path, off_hand):
        """-> the number of the set in ns.ConsumeSets. A slot named twice keeps the first, as the sim does."""
        res, spec = {}, self.read(path)
        for field in ("flask", "food", "conjured", "explosive", "mhImbue", "ohImbue", "mhWeaponImbue", "ohWeaponImbue",
                      "offensivePot", "defensivePot", "resourcePot", "elixir", "extra"):
            named = re.sub(r"([A-Z])", lambda m: "_" + m[1].lower(), field)
            if named.startswith("oh_") and not off_hand: continue
            for i in spec.get(field, []):
                slot = named if named in SLOTS else self.slots(self.db[i])[0]
                assert slot in self.slots(self.db[i]), (path, field, i, slot)
                res.setdefault(slot, i)
        self.picked.update(res.values())
        if res not in self.sets: self.sets.append(res)
        return self.sets.index(res) + 1

    def relevant(self, page):
        """The stats a spec's page weighs consumables by, as labels."""
        text = open(os.path.join(self.specs, page, "spec.ts"), encoding="utf-8").read()
        enum = {"Stat" + n: v for n, v in dict(Strength="Strength", Agility="Agility", Stamina="Stamina", Intellect="Intellect", Spirit="Spirit",
            HealingPower="Healing", SpellDamage="Spell Damage", ArcaneDamage="Arcane Damage", FireDamage="Fire Damage", FrostDamage="Frost Damage",
            HolyDamage="Holy Damage", NatureDamage="Nature Damage", ShadowDamage="Shadow Damage", AttackPower="Attack Power",
            RangedAttackPower="Ranged Attack Power", HitRating="Hit Rating", CritRating="Crit Rating", HasteRating="Haste Rating",
            ExpertiseRating="Expertise Rating", DefenseRating="Defense", Armor="Armor", BonusArmor="Armor", Health="Health", Mana="Mana",
            MP5="Mana per 5", HP5="Health per 5", PhysicalDamage="Physical Damage").items()}
        found = set()
        for block in re.findall(r"^\t(?:epStats|consumableStats): \[(.*?)\]", text, re.M | re.S):
            found |= {enum[s] for s in re.findall(r"Stat\.(Stat\w+)", block) if s in enum}
        assert found, page
        if "Stamina" in found: found.add("Health")
        if "Crit Rating" in found: found.add("Crit")
        if found & {"Attack Power", "Physical Damage"}:
            found |= {"Physical Damage"} | ({"Melee Crit"} if "Crit Rating" in found else set()) | ({"Hit"} if "Hit Rating" in found else set()) | {"Melee Haste"}
        return sorted(found)

    def lua(self, q, prof):
        kept, by_name = {}, {}
        for i, c in sorted(self.db.items()):
            slots = self.slots(c)
            if not slots: continue
            rows = stats_of(c.get("unitStats", {})) + stats_of(c.get("temporaryEnchant", {}).get("unitStats", {}))
            for z in c.get("zoneStats", []): rows += stats_of(z["unitStats"], "in Hyjal")
            versus = {}
            for m in c.get("mobTypeStats", []):
                for label, *rest in stats_of(m["unitStats"], "vs " + ", ".join(MOB[k] for k in m["mobTypes"])):
                    versus[label] = (label, *rest)
            if "Attack Power" in versus: versus.pop("Ranged Attack Power", None)
            rows += versus.values()
            if i == 18262: rows = [("Melee Crit", 2, True, None)]  # its enchant's stats aren't in db.json; docs/consumables.md has them
            if slots == ["food"] and not rows and i not in self.picked: continue  # only restores health or mana
            if i not in self.picked and c["name"] in by_name: # the talented healthstones
                kept[by_name[c["name"]]]["same"].append(i); continue
            kept[i] = dict(c, slots=slots, rows=rows, same=[])
            by_name[c["name"]] = i
        for i in self.picked:  # a recommended one takes over from its twins
            for twin in [k for k, c in kept.items() if k != i and k not in self.picked and c["name"] == kept[i]["name"]]:
                kept[i]["same"] += [twin] + kept.pop(twin)["same"]
        options = {}
        for slot in SLOTS:
            here = [c for c in kept.values() if slot in c["slots"]]
            floor = min(MIN_LEVEL, max(c["lvl"] for c in here))
            here = [c for c in here if c["lvl"] >= floor or c["id"] in self.picked]
            options[slot] = [c["id"] for c in sorted(here, key=lambda c: (-c["lvl"], c["name"]))]
        used = {i for ids in options.values() for i in ids}
        L = ["-- { section, { slot, label }... }: a slot holds one consumable at a time", "ns.ConsumeSections = {"]
        L += ["  { %s, %s }," % (q(name), ", ".join("{ %s, %s }" % (q(s), q(label)) for s, label in slots)) for name, slots in SECTIONS]
        L += ["}", "-- what WowSims uses, by the number on a version: [slot] = itemID", "ns.ConsumeSets = {"]
        L += ["  { %s }," % ", ".join("[%s] = %d" % (q(s), r[s]) for s in SLOTS if s in r) for r in self.sets]
        L += ["}", "-- [slot] = everything that fits it, the highest level first", "ns.ConsumeOptions = {"]
        L += ["  [%s] = { %s }," % (q(s), ", ".join(map(str, options[s]))) for s in SLOTS]
        L += ["}", "-- [itemID] = { name, stats = { { stat, amount, percent, where } }, classes, prof, mana = restores mana, melee,",
              "-- elixir = its stats don't add to other elixirs', same = the same item under other IDs }", "ns.Consumables = {"]
        for i in sorted(used):
            c, extra = kept[i], ""
            if c["rows"]:
                extra += ", stats = { %s }" % ", ".join("{ %s }" % ", ".join([q(n), "%g" % v] + (["true" if p else "false"] if p or w else []) + ([q(w)] if w else []))
                                                       for n, v, p, w in c["rows"])
            if c.get("classAllowlist"): extra += ", classes = { %s }" % ", ".join("%s = true" % CLASS[k] for k in c["classAllowlist"])
            if c.get("requiredProfession"): extra += ", prof = %s" % q(prof[c["requiredProfession"]])
            if i in MELEE: extra += ", melee = true"
            if MANA.search(c["name"]): extra += ", mana = true"
            if (c.get("type") in (ELIXIR, SCROLL) and not c.get("stacksWithElixirs")) or c.get("countsWithElixirs"): extra += ", elixir = true"
            if c["same"]: extra += ", same = { %s }" % ", ".join(map(str, c["same"]))
            L.append("  [%d] = { %s%s }," % (i, q(c["name"]), extra))
        print("consumables", len(used), "recommended sets", len(self.sets))
        return L + ["}"]

def source(cls, spec, version):
    """The preset that goes with a version of a spec."""
    if cls == "WARLOCK":
        return "warlock/dps/builds/%s.build.json" % {"Wrack": "aff_wrack", "Fire Brand": "demo_fire_brand", "Shadow Brand": "demo_shadow_brand"}.get(version, "destro")
    if cls == "HUNTER":
        if spec == "Survival": return "hunter/dps/" + {"Ranged": "builds/sv.siml", "Melee": "builds/sv_melee.siml", "Melee (Lone Wolf)": "builds/sv_melee.siml"}.get(version, "defaults.siml")
        if "weave" in version: return "hunter/dps/defaults.siml"
        return "hunter/dps/builds/%s.siml" % {"Beast Mastery": "bm", "Marksmanship": "mm"}[spec]
    if spec == "Retribution": return "paladin/retribution/builds/%s.siml" % version.lower().replace(" ", "_")
    if cls == "WARRIOR" and spec == "Protection": return "warrior/protection/presets.ts#BiSConsumables"
    return {("DRUID", "Balance"): "druid/balance/defaults.siml", ("DRUID", "Feral Cat"): "druid/feralcat/presets.ts", ("DRUID", "Feral Bear"): "druid/feralbear/presets.ts",
            ("DRUID", "Restoration"): "druid/restoration/presets.ts", ("PALADIN", "Holy"): "paladin/holy/presets.ts", ("PALADIN", "Protection"): "paladin/protection/defaults.siml",
            ("PRIEST", "Shadow"): "priest/dps/defaults.siml", ("SHAMAN", "Elemental"): "shaman/elemental/defaults.siml", ("SHAMAN", "Enhancement"): "shaman/enhancement/defaults.siml",
            ("SHAMAN", "Restoration"): "shaman/restoration/presets.ts"}.get((cls, spec),
            {"PRIEST": "priest/healer/presets.ts", "MAGE": "mage/dps/presets.ts", "ROGUE": "rogue/dps/presets.ts", "WARRIOR": "warrior/dps/presets.ts"}.get(cls))

def preset(cls, spec, version):
    path = source(cls, spec, version)
    return path + "#DefaultConsumables" if path.endswith("presets.ts") else path
