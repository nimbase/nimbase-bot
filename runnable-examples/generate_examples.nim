# NimbaseBot — generate a `./examples` directory in a Nim HTTP client repo
# via an opencode agent (deepseek-v4-flash by default).
#
# Talks to `opencode serve` over HTTP using the generated opencode client
# (github.com/nimbase/opencode-api). Env:
#   OPENCODE_API_KEY    provider API key (also used as the client bearer token)
#   OPENCODE_BASE_URI  opencode server URL (default http://127.0.0.1:4096)
#   OPENCODE_PROVIDER  provider id (default opencode-go)
#   OPENCODE_MODEL     model id (default deepseek-v4-flash)
#
# The agent operates in the current working directory (the client repo) and is
# asked to write runnable examples under ./examples.

import std/[asyncdispatch, os, json, strutils, times]
import pkg/openparser/json
import opencode

proc getEnvOr(key, fallback: string): string =
  getEnv(key, fallback)

proc isProviderConnected(client: OpencodeClient, provider: string): Future[bool] {.async.} =
  ## Optional check against GET /provider — logs whether the provider is
  ## connected but never blocks generation when it is not.
  try:
    let res = await client.httpGet("/provider")
    if res.code != Http200:
      return false
    let node = fromJson(await res.body)
    for p in node["connected"]:
      if p.getStr == provider:
        return true
  except CatchableError:
    discard

proc lastMessageCompleted(msgs: JsonNode): bool =
  ## True when the last message in a session has finished (info.time.completed
  ## set), meaning the agent run is done.
  if msgs.kind != JArray or msgs.len == 0:
    return false
  let info = msgs[^1]["info"]
  if info.hasKey("error") and info["error"].getStr.len > 0:
    return true  # surfaced separately by the caller
  if info.hasKey("time") and info["time"].hasKey("completed"):
    case info["time"]["completed"].kind
    of JInt, JFloat:
      return true
    else:
      return false
  false

proc main() {.async.} =
  let apiKey = getEnvOr("OPENCODE_API_KEY", "")
  let baseUri = getEnvOr("OPENCODE_BASE_URI", "http://127.0.0.1:4096")
  let provider = getEnvOr("OPENCODE_PROVIDER", "opencode-go")
  let model = getEnvOr("OPENCODE_MODEL", "deepseek-v4-flash")
  if apiKey.len == 0:
    echo "OPENCODE_API_KEY is not set"
    quit(1)

  let client = initOpencodeClient(apiKey)
  client.baseUri = baseUri

  if await isProviderConnected(client, provider):
    echo "provider ", provider, " is connected"
  else:
    echo "provider ", provider, " not detected as connected (continuing anyway)"

  let prompt =
    "Inspect this Nim HTTP client package (read src/ and README.md to learn " &
    "its public API) and create a `./examples` directory at the repo root " &
    "containing runnable example scripts (`nim r examples/<name>.nim`), one " &
    "per common use case. Use only the exported client API (init*Client, " &
    "endpoint procs, server constants) and keep each example self-contained."

  let sessionRes = await client.httpPost("/session", %*{
    "title": "runnable examples",
    "model": {"providerID": provider, "id": model}
  })
  if sessionRes.code != Http200:
    echo "failed to create session (", sessionRes.code, "): ", await sessionRes.body
    quit(1)
  let session = fromJson(await sessionRes.body)
  let sessionID = session["id"].getStr
  echo "session created: ", sessionID

  discard await client.httpPost(
    "/session/" & sessionID & "/prompt_async",
    %*{
      "parts": [{"type": "text", "text": prompt}],
      "model": {"providerID": provider, "modelID": model}
    }
  )

  let deadline = epochTime() + 60 * 15
  while true:
    sleep(5000)
    let msgRes = await client.httpGet("/session/" & sessionID & "/message")
    if msgRes.code != Http200:
      continue
    let msgs = fromJson(await msgRes.body)
    if msgs.kind == JArray and msgs.len > 0:
      let info = msgs[^1]["info"]
      if info.hasKey("error") and info["error"].getStr.len > 0:
        echo "agent error: ", info["error"].getStr
        quit(1)
      if lastMessageCompleted(msgs):
        echo "agent finished"
        break
    if epochTime() > deadline:
      echo "timed out waiting for the agent to finish"
      quit(1)

  echo "done — check ./examples"

when isMainModule:
  waitFor main()
