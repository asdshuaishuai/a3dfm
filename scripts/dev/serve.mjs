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
    const body = await readFile(file);
    response.writeHead(200, { "content-type": typeOf(file) });
    response.end(body);
  } catch {
    response.writeHead(404).end("Not found");
  }
}).listen(port, "127.0.0.1", () => {
  console.log(`a3dfm showcase demo: http://127.0.0.1:${port}`);
});
