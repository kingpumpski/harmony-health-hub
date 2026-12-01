import assert from "node:assert/strict";
import { oauthReturnPath } from "../src/lib/oauth-return-path.ts";

assert.equal(oauthReturnPath("/dashboard"), "/dashboard");
assert.equal(oauthReturnPath("/dashboard?tab=results#latest"), "/dashboard?tab=results#latest");
assert.equal(oauthReturnPath("/"), "/");

for (const unsafe of [
  null,
  undefined,
  42,
  "https://external.example/path",
  "//external.example/path",
  "/\\\\external.example/path",
  "/path\\\\segment",
  "/nul\\u0000byte",
  "/unit\\u001fseparator",
  "/delete\\u007f",
]) {
  assert.equal(oauthReturnPath(unsafe), "/", `unsafe return path must fall back to root: ${String(unsafe)}`);
}

console.log("OAuth return-path contract passed: relative paths are preserved and external/control-character paths are rejected.");
