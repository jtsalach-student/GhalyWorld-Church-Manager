import { Hono } from "hono";
import apiApp from "../src/api.js";

const root = new Hono();
root.route("/api", apiApp);
root.route("/", apiApp);

async function handleRequest(request: Request): Promise<Response> {
  try {
    return await root.fetch(request);
  } catch (error) {
    console.error("[vercel-api] Unhandled request error:", error);
    return Response.json(
      { error: { code: "INTERNAL_ERROR", message: "Internal server error." } },
      { status: 500 }
    );
  }
}

export const GET = handleRequest;
export const POST = handleRequest;
export const PUT = handleRequest;
export const PATCH = handleRequest;
export const DELETE = handleRequest;
export const OPTIONS = handleRequest;
export const HEAD = handleRequest;
