local dev=core.dev; core.dev=nil
for version,want in pairs({["v0.8.0-beta"]="[v0.8.0 Beta]",["v1.12.3-alpha"]="[v1.12.3 Alpha]",["v0.8.0"]=false,["screenshots"]=false,["@project-version@"]=false}) do
  addonVersion=version; assert((ns.BuildTag() or false)==want,version)
end
core.dev=dev; addonVersion="v0.0.0"
