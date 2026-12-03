///|
fn finding_text(finding : JsValue) -> String {
  let rule = js_string(finding, "rule")
  let first = js_int(finding, "a")
  let second = js_int(finding, "b")
  let pair = if second > 0 {
    "实体 #\{first} 与 #\{second}"
  } else {
    "实体 #\{first}"
  }
  match rule {
    "overlap" => "穿插  \{pair}  深度 \{fixed2(js_float(finding, "depth"))}"
    "floating" =>
      "悬空  \{pair}  离支撑面 \{fixed2(js_float(finding, "depth"))}"
    "outOfBounds" =>
      "越界  \{pair}  低于地面 \{fixed2(js_float(finding, "depth"))}"
    "emitterInside" => "发射器埋没  \{pair}"
    _ =>
      "位移突变  实体 #\{first}  轨道 #\{second}  速度 \{fixed2(js_float(finding, "value"))}/s"
  }
}

///|
fn physics_report_text(findings : JsValue) -> String {
  let count = js_array_length(findings)
  let mut text = if count == 0 {
    "未发现物理规则问题"
  } else {
    "\{count} 条发现"
  }
  for index in 0..<count {
    text += "\n\{finding_text(js_array_get(findings, index))}"
  }
  text
}

///|
fn run_physics_check(state : AppState) -> JsValue {
  let findings = call_engine(state, "checkPhysics", [])
  state.physics = findings
  dom_set_text(state.physics_text, physics_report_text(findings))
  findings
}
