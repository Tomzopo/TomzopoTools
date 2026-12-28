local dev=core.dev; core.dev=nil
for version,want in pairs({["v0.8.0-beta1"]="[v0.8.0 Beta 1]",["v1.12.3-alpha10"]="[v1.12.3 Alpha 10]",["v0.8.0"]=false,["@project-version@"]=false}) do
  addonVersion=version; assert((ns.BuildTag() or false)==want,version)
end
core.dev=dev; addonVersion="v0.0.0"
