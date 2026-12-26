const { test } = require("node:test");
const assert = require("node:assert/strict");
const http = require("node:http");
const {createApp} = require("./app");

test("gateway serves UI, reports health, proxies requests and handles upstream failure", async () => {
  const backend = http.createServer((req,res) => {
    res.setHeader("Content-Type","application/json");
    if (req.url === "/api/health") return res.end(JSON.stringify({status:"healthy",service:"flask-backend"}));
    if (req.url === "/api/tasks" && req.method === "POST") {
      let body=""; req.on("data", chunk=>body+=chunk);
      req.on("end",()=>{res.statusCode=201;res.end(body);});return;
    }
    res.statusCode=404;res.end("{}");
  }).listen(0,"127.0.0.1");
  await new Promise(resolve=>backend.once("listening",resolve));
  const server=createApp("http://127.0.0.1:"+backend.address().port).listen(0,"127.0.0.1");
  await new Promise(resolve=>server.once("listening",resolve));
  const base="http://127.0.0.1:"+server.address().port;
  try {
    assert.match(await (await fetch(base)).text(), /Cloud Tasks/);
    assert.equal((await (await fetch(base+"/api/health")).json()).service,"express-frontend");
    assert.equal((await (await fetch(base+"/api/backend-health")).json()).service,"flask-backend");
    const created=await fetch(base+"/api/tasks",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({title:"test"})});
    assert.equal(created.status,201);assert.deepEqual(await created.json(),{title:"test"});
    await new Promise(resolve=>backend.close(resolve));
    assert.equal((await fetch(base+"/api/backend-health")).status,503);
  } finally { server.close(); backend.close(); }
});
