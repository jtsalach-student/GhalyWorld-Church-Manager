import { config } from "dotenv";
import { createServer, IncomingMessage, ServerResponse } from "node:http";
import app from "./api.js";

config({ path: ".env.local" });
config();

const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.HOST || "127.0.0.1";

async function readBody(req: IncomingMessage): Promise<Buffer | undefined> {
  if (req.method === "GET" || req.method === "HEAD") return undefined;
  const chunks: Buffer[] = [];
  for await (const chunk of req) {
    chunks.push(typeof chunk === "string" ? Buffer.from(chunk) : chunk);
  }
  return chunks.length > 0 ? Buffer.concat(chunks) : undefined;
}

const server = createServer(async (req: IncomingMessage, res: ServerResponse) => {
  try {
    const url = `http://${req.headers.host || `${HOST}:${PORT}`}${req.url || "/"}`;
    const headers = new Headers();
    for (const [key, value] of Object.entries(req.headers)) {
      if (value === undefined) continue;
      if (Array.isArray(value)) {
        for (const v of value) headers.append(key, v);
      } else {
        headers.set(key, value);
      }
    }

    const body = await readBody(req);
    const request = new Request(url, {
      method: req.method || "GET",
      headers,
      body: body ? new Uint8Array(body) : undefined,
    });

    const response = await app.fetch(request);
    res.statusCode = response.status;
    response.headers.forEach((value, key) => {
      res.setHeader(key, value);
    });

    if (response.body) {
      const arrayBuf = await response.arrayBuffer();
      res.end(Buffer.from(arrayBuf));
    } else {
      res.end();
    }
  } catch (err) {
    console.error("[dev-server] Unhandled error:", err);
    if (!res.headersSent) {
      res.statusCode = 500;
      res.setHeader("content-type", "application/json");
      res.end(JSON.stringify({ error: { code: "INTERNAL_ERROR", message: "Internal server error." } }));
    }
  }
});

server.listen(PORT, HOST, () => {
  console.log(`[Neon Local API] Listening on http://${HOST}:${PORT}`);
});
