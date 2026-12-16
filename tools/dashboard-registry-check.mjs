#!/usr/bin/env node
import assert from "node:assert/strict"
import vm from "node:vm"
import {readFileSync} from "node:fs"
function load(p) {
 const ctx=vm.createContext({})
 vm.runInContext(readFileSync(new URL("../"+p,import.meta.url),"utf8").replace(/^\.(pragma|import).*$/gm,""),ctx)
 return ctx
}
const R=load("modules/dashboard/DashboardRegistry.js")
const B=load("modules/bento/DashboardBoardMath.js")
const W=load("services/widgets/WidgetLayoutMath.js")
const V=load("services/state/StateValidator.js")
const extension={id:"ext-reference",type:"text",title:"Reference",body:"Local text"}
assert.equal(R.validExtension(extension),true)
assert.equal(R.validExtension({...extension,command:"anything"}),false)
assert.equal(R.validExtension({...extension,type:"qml"}),false)
assert.equal(V.checkValue("layout","dashboardExtensions",[extension]),"")
assert.notEqual(V.checkValue("layout","dashboardExtensions",[extension,extension]),"")
assert.notEqual(V.checkValue("layout","dashboardExtensions",[{...extension,command:"x"}]),"")
const specs=R.catalog([extension,extension,{...extension,id:"__proto__"}])
assert.equal(R.keys(specs).length,8)
assert.equal(specs["ext-reference"].extension,true)
assert.equal(specs.notes.retain,true)
const columns=B.sanitizeColumns([["controls","ext-reference"],["media","notes"],["calendar","telemetry","workspaces"]],R.keys(specs))
assert.equal(V.checkValue("layout","dashboardColumns",columns),"")
for (const width of [320,808,1024,1260,1920]) {
 const height=B.minimumHeight(columns,specs,14)+40
 const result=B.computeSlots(columns,specs,width,height,[372,395,325],14)
 for (const [key,s] of Object.entries(result.slots)) if(s.col>=0) {
  assert.ok(s.x>=0&&s.y>=0&&s.w>=0&&s.h>0,key)
  assert.ok(s.x+s.w<=width&&s.y+s.h<=height,key+" outside board")
 }
}
const rect=W.clampRect({x:900,y:900,w:800,h:800},{x:24,y:56,w:80,h:40},W.specFor("clock"))
assert.ok(rect.x>=24&&rect.y>=56&&rect.x+rect.w<=104&&rect.y+rect.h<=96)
console.log("dashboard-registry-check: passed")
