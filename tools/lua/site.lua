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
  return table.concat(lines, "\n")
end

-- Lists the site made up, a line each. Reading one and sharing it again has to give the same text, so nothing in it was dropped.
function checks.read(text)
  local n = 0
  for line in text:gmatch("[^\r\n]+") do
    local module = line:find("^TZT") and gear or con
    local read, why = module.ReadList(line)
    assert(read, (why or "") .. " " .. line)
    local list = module.ImportList(read)
    local key = module == gear and gear.SetKey(read.class, { name = read.spec }, {}, list) or nil
    local back = module.ExportList(read.class, read.spec, list, key)
    assert(back == line, "the site wrote\n" .. line .. "\nand the addon made it\n" .. back)
    n = n + 1
  end
  assert(n > 5, "the site made hardly any lists")
end

return checks
