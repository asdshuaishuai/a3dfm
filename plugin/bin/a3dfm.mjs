#!/usr/bin/env node
// a3dfm: the plugin's command line. Everything it does is in lib/cli.mjs, whose header lists
// every command and flag; this file is only the entry, run through its shebang where that is
// honoured (mcp.json and hooks.json say "./bin/a3dfm.mjs") and as
// `node plugin/bin/a3dfm.mjs <command>` everywhere else, Windows included.
//
// What the entry is responsible for: handing the arguments to `run`, and ending the process
// one way only — through `exit` (lib/exit.mjs), which waits for what the run wrote before the
// process goes, with the code the command returned. A command reports its own failure and
// returns 1; a failure that escapes a command is said here the way a command says one, and
// ends the same way.
import { run } from "../lib/cli.mjs";
import { exit } from "../lib/exit.mjs";

let code;
try {
  code = await run(process.argv.slice(2));
} catch (error) {
  console.error(`error: ${error?.message ?? error}`);
  code = 1;
}
await exit(code);
