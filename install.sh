#!/bin/bash
# OpenCode Go -> Claude Desktop proxy installer for any Mac
# Run: bash go-proxy-install.sh
set -e

NODE="$(command -v node || true)"
if [ -z "$NODE" ] && [ -x /opt/homebrew/bin/node ]; then NODE=/opt/homebrew/bin/node; fi
if [ -z "$NODE" ] && [ -x /usr/local/bin/node ]; then NODE=/usr/local/bin/node; fi
if [ -z "$NODE" ]; then
  if command -v brew >/dev/null 2>&1; then
    echo "Installing Node with Homebrew..."
    brew install node
    NODE="$(command -v node)"
  else
    echo "Node is not installed and Homebrew was not found."
    echo "Install Node first from https://nodejs.org then run this again."
    exit 1
  fi
fi
echo "Using Node: $NODE ($($NODE --version))"

cat > "$HOME/go-proxy.js" << 'PROXYEOF'
const http=require("http"),https=require("https"),fs=require("fs");
const LEGACY={"claude-sonnet-5":"deepseek-v4.1-flash","claude-opus-5-5":"glm-5.3","claude-haiku-5-5":"claude-haiku-5-5"};
let MODELS=[];let CODES={};try{CODES=JSON.parse(fs.readFileSync(process.env.HOME+"/go-proxy-codes.json","utf8"));}catch(e){}
function loadModels(){
  https.get("https://opencode.ai/inference/go/v1/models",r=>{let d="";r.on("data",c=>d+=c);r.on("end",()=>{try{const j=JSON.parse(d);MODELS=j.data.filter(m=>m.type==="chat");let n=Object.keys(CODES).length;for(const m of MODELS){if(!CODES[m.id]){n++;CODES[m.id]="model-"+String(n).padStart(2,"0");}}fs.writeFileSync(process.env.HOME+"/go-proxy-codes.json",JSON.stringify(CODES,null,2));fs.appendFileSync(process.env.HOME+"/go-proxy.log","models loaded "+MODELS.length+"\n");}catch(e){}});}).on("error",()=>{});
}
loadModels();setInterval(loadModels,3600000);
function aliasFor(m){return m.id==="claude-haiku-5-5"?m.id:(CODES[m.id]||"model-99")+"/claude-sonnet-5";}
function realFor(id){
  if(!id)return id;
  if(LEGACY[id])return LEGACY[id];
  if(id.endsWith("/claude-sonnet-5")){const p=id.slice(0,-"/claude-sonnet-5".length);const m=MODELS.find(x=>x.id.split(".").join("-")===p||CODES[x.id]===p);return m?m.id:p;}
  return id;
}
http.createServer((req,res)=>{
  const path=req.url.split("?")[0];
  fs.appendFileSync(process.env.HOME+"/go-proxy.log",req.method+" "+path+"\n");
  if(req.method==="GET"&&path==="/"){
    const txt=MODELS.map(m=>aliasFor(m).split("/")[0]+" = "+m.name).join("\n")+"\n";
    res.writeHead(200,{"content-type":"text/plain"});res.end(txt);return;
  }
  if(req.method==="GET"&&(path==="/v1/models"||path==="/models")){
    const data=MODELS.map(m=>({type:"model",id:aliasFor(m),display_name:m.name,created_at:"2026-01-01T00:00:00Z"}));
    const body=JSON.stringify({data:data,has_more:false,first_id:data.length?data[0].id:null,last_id:data.length?data[data.length-1].id:null});
    res.writeHead(200,{"content-type":"application/json"});res.end(body);return;
  }
  let b=[];req.on("data",c=>b.push(c));req.on("end",()=>{
    let body=Buffer.concat(b),alias=null,real=null;
    try{const j=JSON.parse(body);if(j.model){alias=j.model;real=realFor(j.model);if(real!==j.model){j.model=real;body=Buffer.from(JSON.stringify(j));}}}catch(e){}
    if(alias)fs.appendFileSync(process.env.HOME+"/go-proxy.log","model "+alias+" -> "+real+"\n");
    const h={...req.headers,host:"opencode.ai","content-length":body.length};
    delete h["accept-encoding"];
    const r=https.request({hostname:"opencode.ai",path:"/inference/go/anthropic"+req.url,method:req.method,headers:h},u=>{
      const rh={...u.headers};delete rh["content-length"];delete rh["transfer-encoding"];
      res.writeHead(u.statusCode,rh);
      if(alias&&real&&alias!==real){
        let buf="";
        u.setEncoding("utf8");
        u.on("data",chunk=>{buf+=chunk;let i;while((i=buf.indexOf("\n"))>=0){let line=buf.slice(0,i+1);buf=buf.slice(i+1);res.write(line.split(real).join(alias));}});
        u.on("end",()=>{if(buf)res.write(buf.split(real).join(alias));res.end();});
      }else{u.pipe(res);}
    });
    r.on("error",e=>{res.writeHead(502);res.end(String(e));});r.end(body);
  });
}).listen(8787,"127.0.0.1",()=>console.log("proxy on 8787"));
PROXYEOF

mkdir -p "$HOME/Library/LaunchAgents"
cat > "$HOME/Library/LaunchAgents/com.mdreal.go-proxy.plist" << PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.mdreal.go-proxy</string>
  <key>ProgramArguments</key>
  <array>
    <string>$NODE</string>
    <string>$HOME/go-proxy.js</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$HOME/go-proxy.log</string>
  <key>StandardErrorPath</key><string>$HOME/go-proxy.log</string>
</dict>
</plist>
PLISTEOF

pkill -f go-proxy.js 2>/dev/null || true
launchctl bootout "gui/$(id -u)/com.mdreal.go-proxy" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/com.mdreal.go-proxy.plist"
sleep 3

echo ""
echo "Models found by proxy:"
curl -s http://127.0.0.1:8787/v1/models | "$NODE" -e "let d='';process.stdin.on('data',c=>d+=c).on('end',()=>{const j=JSON.parse(d);console.log(j.data.length+' models');for(const m of j.data)console.log(m.id.split('/')[0]+' = '+m.display_name)})"
echo ""
echo "Done. In Claude Desktop > Developer > Gateway set:"
echo "  Gateway base URL: http://127.0.0.1:8787"
echo "  Gateway API key:  your OpenCode Go API key"
echo "  Auth scheme:      bearer"
echo "Then Test model discovery and Apply Changes."
echo "The proxy starts automatically at login."
