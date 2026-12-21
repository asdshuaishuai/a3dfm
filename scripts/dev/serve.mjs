import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { extname, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(fileURLToPath(new URL("../../", import.meta.url)), "demo/web");
const port = Number(process.env.PORT ?? 4173);
const types = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".wasm": "application/wasm",
  ".json": "application/json; charset=utf-8",
  ".txt": "text/plain; charset=utf-8",
  // a chapter's bundle as it was baked compressed: served as it stands, with no
  // Content-Encoding of this server's own, for the page unpacks it itself
  ".gz": "application/gzip",
  ".br": "application/brotli",
};

const ENGINE = /(<meta name="a3dfm-engine" content=")[^"]*(")/;

// A file without an extension (LICENSE, NOTICE) is text, so that it can be read here.
const typeOf = (file) => {
  const extension = extname(file);
  return types[extension] ?? (extension ? "application/octet-stream" : "text/plain; charset=utf-8");
};

createServer(async (request, response) => {
  try {
    const pathname = decodeURIComponent(new URL(request.url, "http://localhost").pathname);
    const file = resolve(root, `.${pathname === "/" ? "/index.html" : pathname}`);
    if (!file.startsWith(`${root}${sep}`)) {
      response.writeHead(403).end("Forbidden");
      return;
    }
    let body = await readFile(file);
    // the committed page takes the engine from the release's tag on a CDN; this server is a
    // checkout's own, so the page it serves takes it from the build beside it
    if (file === resolve(root, "index.html")) body = Buffer.from(body.toString("utf8").replace(ENGINE, '$1./$2'));
    response.writeHead(200, { "content-type": typeOf(file), "cache-control": "no-store" });
    response.end(body);
  } catch {
    response.writeHead(404).end("Not found");
  }
}).listen(port, "127.0.0.1", () => {
  console.log(`a3dfm showcase demo: http://127.0.0.1:${port}`);
});
