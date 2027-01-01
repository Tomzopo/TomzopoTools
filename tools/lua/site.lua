-- The website (site/lists.js) against the addon: both write the same text for the same list, and the addon reads what the site writes.
local checks = {}
core.Faction = function() end -- or items would be shared as the player's side has them

-- Every provided list as the addon shares it: a line each, "gear", class, spec, version, list and the text, with tabs between.
function checks.share()
  local lines = {}
  for class, specs in pairs(gear.Classes) do for s, spec in ipairs(specs) do for v, version in ipairs(spec.versions) do
    for _, set in ipairs(version.sets) do
      lines[#lines + 1] = table.concat({ "gear", class, spec.name, version.name, set.name, gear.ExportList(class, spec.name, set, gear.SetKey(class, spec, version, set)) }, "\t")
    end
    lines[#lines + 1] = table.concat({ "consumes", class, spec.name, version.name, "Default", con.ExportList(class, spec.name, con.Recommended(con.Classes[class][s].versions[v])) }, "\t")
  end end end
  assert(#lines > 50, "hardly any lists")
  -- and one with builds, linked to two lists of consumables: the first build to the second of them, the others to the first
  local spec, cons = core.Named(gear.Classes.HUNTER, "Survival"), core.Named(con.Classes.HUNTER, "Survival")
  local texts = {}
  for i, version in ipairs(spec.versions) do
    local set = version.sets[1]
    texts[i] = gear.ExportList("HUNTER", spec.name, set, gear.SetKey("HUNTER", spec, version, set),
      { name = i == 1 and "Shots" or "Shots: " .. version.name, build = version.name, buildIcon = i == 1 and 1009 or nil, of = i > 1, link = i == 1 and 2 or 1 })
  end
  for i = 1, 2 do texts[#texts + 1] = con.ExportList("HUNTER", spec.name, con.Recommended(cons.versions[i]), { name = "Cons " .. i, build = "Standard" }) end
  lines[#lines + 1] = table.concat({ "builds", "HUNTER", spec.name, "", "", table.concat(texts, "+") }, "\t")
  return table.concat(lines, "\n")
end

-- Lists the site made up, a line each. Reading one and sharing it again has to give the same text, so nothing in it was dropped.
function checks.read(text)
  local n = 0
  for line in text:gmatch("[^\r\n+]+") do -- builds one at a time
    local module = line:find("^TZT") and gear or con
    local read, why = module.ReadList(line)
    assert(read, (why or "") .. " " .. line)
    local list = module.ImportList(read)
    local key = module == gear and gear.SetKey(read.class, { name = read.spec }, {}, list) or nil
    local as = read.build and { build = read.build, buildIcon = read.buildIcon, of = read.of }
    local back = module == gear and gear.ExportList(read.class, read.spec, list, key, as) or module == con and con.ExportList(read.class, read.spec, list, as)
    assert(back == line, "the site wrote\n" .. line .. "\nand the addon made it\n" .. back)
    n = n + 1
  end
  assert(n > 5, "the site made hardly any lists")
end

return checks
