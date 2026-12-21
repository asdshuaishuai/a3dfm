#!/usr/bin/env node
// a3dfm: the plugin's command line. Everything it does is in lib/cli.mjs, whose header lists
// every command and flag; this file is only the entry, run through its shebang where that is
// honoured (mcp.json and hooks.json say "./bin/a3dfm.mjs") and as
// `node plugin/bin/a3dfm.mjs <command>` everywhere else, Windows included.
import { run } from "../lib/cli.mjs";

process.exit(await run(process.argv.slice(2)));
