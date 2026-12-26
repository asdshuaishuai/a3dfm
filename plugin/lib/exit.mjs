// How a run of the plugin's command line ends, and why it is not `process.exit` at once.
//
// The entry (bin/a3dfm.mjs) hands the code a command returned to `exit`, once, at its top
// level, and ends no other way: a command reports its own failure and returns 1 (lib/cli.mjs),
// and a failure that escapes a command is caught in the entry and ends the same way. What
// `exit` is responsible for is that what the run wrote to its standard streams has landed
// before the process goes. A pipe is written synchronously on Linux and asynchronously on the
// other POSIX systems, so a process that exits with something still on its way loses it there.
// Read on macOS 27.4 (arm64) with Node 22 on 2026-12-25: of `a3dfm schema`'s 80 524 bytes,
// 65 536 arrived through a pipe, the pipe's own room, and whatever read the answer — a test, a
// tool or another command — was given a shorter document.
//
// What it does not take on: a file and a terminal are written before the write returns
// everywhere, and an answer that fits a pipe (64 KiB) is never at stake, so nothing changes on
// Linux. The MCP server (lib/mcp.mjs) ends itself where its life says so — a signal, a reader
// gone. The repository's own scripts under scripts/ end as they did. Each stream is waited for
// while it still holds something, LINGER ms at most: a reader that has stopped reading gets
// what fit, as it did before, and the process still goes.
//
//   import { exit } from "../lib/exit.mjs";
//   exit(await run(process.argv.slice(2)));        // awaited at the top level of the entry
const LINGER = 10_000;

const landed = (stream) => new Promise((done) => {
  if (stream.destroyed || !stream.writableLength) {
    done();
    return;
  }
  const timer = setTimeout(done, LINGER);
  timer.unref?.();
  // an empty write is queued behind what is there, and its callback comes after that has gone
  stream.write("", () => {
    clearTimeout(timer);
    done();
  });
});

export async function exit(code, streams = [process.stdout, process.stderr]) {
  await Promise.all(streams.map(landed));
  process.exit(code);
}
