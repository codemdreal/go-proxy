# go-proxy

Use all OpenCode Go models inside Claude Desktop on Mac.

Claude Desktop's gateway only accepts Anthropic-style model names and filters
out known third-party brand names. This small local proxy sits between Claude
Desktop and OpenCode Go: it lists every Go chat model under a neutral code
name (model-01, model-02, ...) and rewrites each request to the real model.

## Install (one line)

Paste this in Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/codemdreal/go-proxy/main/install.sh | bash
```

It installs Node via Homebrew if needed, writes the proxy, starts it, sets it
to auto-start at login, and prints the model code list.

## Claude Desktop settings

- Gateway base URL: `http://127.0.0.1:8787`
- Gateway API key: your OpenCode Go API key
- Auth scheme: bearer

Then Test model discovery, Apply Changes, and pick a model by its code.
The installer prints which code is which model.
