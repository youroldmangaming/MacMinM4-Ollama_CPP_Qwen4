# Assistant: build models by chat in the GLB editor

A panel beside the model in the editor's page. You choose who does the work (Qwen or Claude), drop reference pictures in, and say what you want. The model changes on the page as it is built.

**Qwen itself** runs on the Mac mini. Installing it, starting it, the chat in the terminal and what to do when something fails: [QWEN.md](QWEN.md). After a restart of the mini, start Qwen there with `qwen4-run`.

## Start it
From `tools/glb_editor`:

```bash
docker compose up -d --build
```

Open http://127.0.0.1:47800/ and press **Assistant** in the menu bar.

| Setting | Where |
|---|---|
| Qwen's address | `QWEN_URL=http://...:8082` in `tools/glb_editor/.env` |
| Qwen's key | `~/.qwen4-key` on this machine (another file: `QWEN_KEY=` in `.env`) |
| Claude's key | the file `assistant/keys/anthropic`, with only the key in it. Read at every step, so no restart is needed |
| How hard Claude thinks | `CLAUDE_EFFORT=` in `.env`: low, medium, high, xhigh or max |
| Time zone | `TZ=` in `.env` |
| Python version | the `FROM` line in `assistant/Dockerfile`, then `docker compose up -d --build assistant` |

`.env` and the keys are never in git. **Claude is billed by use** to the owner of that API key, apart from a Claude subscription; the chat shows about how much it has cost.

## Use it
1. Choose a model, or leave **A new model** and give it a name.
2. Drop pictures in. The first is the reference to match, the others are examples.
3. **Build it all** goes through every phase to the `.glb`. **Only open the chat** lets you direct each step.

The page moves to an address of its own, for example http://127.0.0.1:47803/, so several models can be open at once. Closing the page does not stop the work: open the address again to see it. Qwen answers one chat at a time.

- **Stop** interrupts; then type a correction. **Undo** takes back the last change to the model.
- The phase buttons change what the assistant works on. The conversation starts fresh; the model stays.
- **Game copy** makes the light `NAME_game.glb` for the kind of model beside it.
- **Save and end** keeps the chat; the panel lists the saved ones. When the container stops, running chats are saved too, but a **Build it all** then needs **Build the rest** to go on.
- You can switch between Qwen and Claude during a chat.
- Every command of the terminal version works in the box too: `/help` lists them.

## How it fits together
| File | What it does |
|---|---|
| `assistant.py` | the service: starts a chat for each page, keeps its log, saves it when the container stops |
| `panel.js` | the panel. The editor loads it only when the service answers |
| `glbqwen.py` | the chat itself, the same program as in the terminal |
| `glbclaude.py` | sends that chat to Claude |
| `glbkit.py`, `glbgame.py` | the phases, the building tools and checks, and the game copy |
| `mini/` | `setup.sh` installs Qwen on the Mac mini, `qwen4-run` starts it, `update.sh` renews it |
| `QWEN.md` | the full guide to Qwen and the terminal chat |
| `samples/` | example reference pictures |
| `lessons/lessons.md` | what `/lesson` taught, for every later model |

The service has no port of its own: the editor's server passes `/assistant/` on, and only to pages of this machine.

## Checks

`python3 assistant/tests/run.py` runs every check side by side, in about a minute and a half; `run.py marks hue` only those. Each
`check_NAME.py` holds one fault that happened once and must not come back. They work on their own data in a temporary folder, never on
the projects in the editor. Run them after every change to the Python, before `docker compose build assistant`.

What the Python does by itself after a build: it measures every view that was matched with the reference and shows the marks before and
after; it takes a build back that costs the side or top view 3 per cent or more (once that view agreed 50 per cent), and lets it stay when
exactly the same is sent again; it names copies that got lost, copies that hang in the air, and parts that lost what they stood on, parts that
lie wholly inside others, and faces of two colours in one plane, which flicker in the game.
