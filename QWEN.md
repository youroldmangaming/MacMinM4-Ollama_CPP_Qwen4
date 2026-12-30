# Qwen4 on a Mac mini, building 3D models in the GLB editor

Two computers work together:

| Computer | What runs there | Files it needs |
|---|---|---|
| **Mac mini** (Apple Silicon, 16 GB) | Qwen, the AI model | `mini/setup.sh`, `mini/update.sh`, `mini/qwen4-run` |
| **Your Mac** | the chat, and the GLB editor in Docker | `glbqwen.py`, `glbkit.py`, `glbgame.py`, `glbclaude.py` |

Everything is in this folder, `tools/glb_editor/assistant/` of the game project. The editor's Assistant panel uses the same Python (see [README.md](README.md)). The older folder `~/Project/ollama-cpp` holds only links to these files, so commands typed there still work.

**In short:** `mini/setup.sh` installs, `mini/qwen4-run` starts Qwen, `mini/update.sh` renews the model or the starter. All three run on the mini. `setup.sh` and `update.sh` stop a running Qwen, so never use them during a job.

## 1. Install on the Mac mini
You need [Homebrew](https://brew.sh) and about 45 GB of free disk.

1. On your Mac, copy the three files over (use your mini's user name and address):

   ```bash
   cd ~/Project/enligthen/enlighten-godot/tools/glb_editor/assistant/mini
   ssh m41@192.168.188.84 'mkdir -p ~/qwen4-setup'
   scp setup.sh update.sh qwen4-run m41@192.168.188.84:~/qwen4-setup/
   ```
2. On the mini, run:

   ```bash
   bash ~/qwen4-setup/setup.sh
   ```

It installs llama.cpp, creates an API key, downloads the model (about 36 GB), then starts and tests it. It is finished when it prints `Done`. If the download is interrupted, run the same command again: it continues.

**Already have an older version?** Run `bash ~/qwen4-setup/update.sh` instead. It keeps your API key, and deletes the old 2-bit model only after the new one has answered. `KEEP_OLD=1` in front keeps the old one.

## 2. Install on your Mac
1. Start Docker, then the GLB editor's container (`glb-editor-mcp`):

   ```bash
   cd ~/Project/enligthen/enlighten-godot/tools/glb_editor
   docker compose up -d
   ```
2. Install the two Python packages:

   ```bash
   python3 -m pip install --user numpy pillow
   ```
3. Copy the API key from the mini:

   ```bash
   scp m41@192.168.188.84:~/.qwen4-key ~/.qwen4-key
   chmod 600 ~/.qwen4-key
   ```
4. Tell the Assistant panel where Qwen is: put `QWEN_URL=http://192.168.188.84:8082` in `tools/glb_editor/.env`, then run `docker compose up -d` there again. This ends running chats (they are saved first).
5. If the editor is not in `~/Project/enligthen/enlighten-godot/tools/glb_editor`, add this line to `~/.zshrc`: `export GLB_DIR=/path/to/tools/glb_editor`

## 3. Use it
**In the browser:** open http://127.0.0.1:47800/ and press **Assistant**. It is this chat beside the model, with Qwen or Claude, and pictures are dropped in. See [README.md](README.md). The rest of this page is the same chat in the terminal.

**On the mini:** the installer leaves Qwen running. After a restart, start it in a Terminal window with `qwen4-run`. Ctrl+C stops it. If the installer started it, stop it with `pkill -x llama-server`.

**On your Mac:**

```bash
cd ~/Project/enligthen/enlighten-godot/tools/glb_editor/assistant
python3 glbqwen.py
```

The first time, enter Qwen's address, for example `http://192.168.188.84:8082`. Then:

1. `/project insect_tank` chooses the model to work on.
2. `/live` shows it in your browser.
3. Drag the reference picture into the window and press Enter.
4. Type what you want, one area at a time: `Replace the box legs with large arched armoured legs. Do one side and mirror it.`

The chat remembers the address, project, reference picture, phase and live view for next time.

It is slow: 10 to 25 tokens a second reading and 3 to 5 writing. Expect about 4 minutes for the first reply, and about 1 minute for every picture Qwen looks at, including the ones it makes to compare the model.

### A new model by itself
```bash
python3 glbqwen.py auto harvester sheet.png "six wheels, the arm must move"
```

This makes the project and works through every phase, from the shape to the .glb. In the chat it is `/project new harvester`, then the picture, then `/auto six wheels`. It works for any kind of model: walkers, wheeled and tracked vehicles, aircraft, buildings, creatures and objects.

- **After each phase the Python checks the project itself** and sends Qwen the faults: parts that float or are hidden, a reference that was never measured, parts without a surface, parts left out of their joint, joints no clip uses, feet under the ground, parts going through each other, loops that jump, a missing .glb. What Qwen leaves is in the report at the end.
- The shape gets more rounds as long as the outlines keep getting closer, 6 at most.
- The project is saved after each phase as `<project>.after-<phase>.glbproj.json`.
- Expect many hours. Ctrl+C stops it; `/auto` goes on with the phase it was in.
- The export writes the full model and a light copy for the game, `NAME_game.glb`. In the copy, all parts that move together are one mesh, all surfaces share one picture sheet (one material), and the triangles stay within the game's budget for that kind of model (a vehicle has 15,000). Joints and clips stay. The model itself is not changed. `/game vehicle` makes the copy at any time, without Qwen.

### Teach Qwen
`/lesson give feet three toes` is kept for the phase you are in, `/lesson rig: a turret turns about y only` for the phase you name, and with `all:` for every phase. Qwen gets the lessons with every later model. They are in `lessons.md`, which you can edit. `/lesson` lists them.

### Commands
| Command | What it does |
|---|---|
| Ctrl+C | stops Qwen; then type a correction, or press Enter to go on |
| `/auto [wishes]` | does all phases by itself, from the present one to the .glb |
| `/game [kind] [n]` | makes the light copy for the game: vehicle, ship, ship_part, base_structure or creature; at most n triangles |
| `/lesson [text]` | teaches Qwen something for every later model, or lists the lessons |
| `/project new NAME` | makes a new, empty project |
| `/phase [name]` | shows the phases, or changes to one (`/phase next`) |
| `/project [name]` | lists the newest projects, or works on one |
| `/image [file]` | sets the reference picture |
| `/images [clear]` | lists the pictures, or drops the examples |
| `/view [view]` | opens a picture of the model beside the reference: `side`, `front`, `rear`, `top`, `quarter` |
| `/live [off]` | shows the model in your browser, or stops doing so |
| `/undo` | takes back the last change, up to 20 |
| `/steps [number]` | steps Qwen may take before it asks you (normally 20) |
| `/think` | shows or hides its thinking |
| `/pause` | saves the chat; `/quit` then prints how to go on |
| `/resume [id]` | goes on with a paused chat, or lists them |
| `/new` | forgets the conversation; the model stays |
| `/quit` | leaves |

### Phases
Qwen loads only the tools and instructions of the phase you are in.

| Phase | For | Main tools |
|---|---|---|
| `model` | the shape | `build_parts`, `undo_build`, `remove_parts`, `compare_view` |
| `detail` | colours, metal, wear, textures | the editor's surface, bevel and texture tools |
| `rig` | joints for what moves | `make_joints` |
| `animate` | walk and other clips | `make_walk`, `make_clip`, the editor's timeline |
| `export` | check, and write the .glb | the editor's check, fix, reduce and export |

- Qwen says when a phase is finished; you change it with `/phase next`. Going back is fine: a rebuilt part stays in its joint.
- When Qwen stops after changing shapes without looking at them, it is asked to compare all views. This happens only in the `model` phase.
- The separate drawings on your picture (side, front, top and so on) are found and numbered by the Python, so Qwen picks a number instead of measuring. If it does give a box that cuts a drawing off or takes in part of another, the box is moved to the right drawing. Each view is remembered.
- The shape is not accepted as finished until the Python has compared it with your picture: the outlines of the side, front and top views must agree at least 65 % (the finished models here reach 66 to 85 %), stripes must lean the right way, and a gun may not run through the body. Qwen is told which part is wrong, and where. If it leaves the same faults twice, the work goes on and they are listed under LEFT.
- Something longer than 150 m (a large ship, a station) is built at 1:10 or 1:100, and Qwen tells you the scale. A thing as wide as it is long stays round, whatever the drawings do.
- When a printed size does not fit the drawings, the drawn width is used and Qwen tells you. Ask for the printed width if you want that one.
- Changing phase starts a fresh conversation, which keeps Qwen quick. The model stays.
- The phases after `model` cannot work without the live view.
- `export` writes beside the project. Putting the model into the game is up to you.
- To give more editor tools in every phase: `python3 glbqwen.py --only 'editor_video,editor_mirror'`. `python3 glbqwen.py tools` lists them all.

### How Qwen measures and armours
- **Reference sheets:** the first time, Qwen marks each view on your picture and gives its real size. After that it sees the reference and the model at one scale with a metre grid, and a list of where they differ. The marks are kept in `<project>.views.json`; delete that file if Qwen marked a view wrongly.
- **Examples:** Qwen starts from shapes that worked (legs, hulls, turrets, wheel, track, aircraft, building, bunker, creature). They are `EXAMPLES` in `glbkit.py`.
- **Your finished models:** it can also look up the models made by the scripts in the editor's `examples` folder (heavy tank, Harimau, strike fighter and so on): a picture, the script's notes, the size, what moves and the clips. A new script there is found by itself once its project exists.
- **Shapes:** `loft`, `plate` and `tube` for curved things; `block` (flat faces with bright edges), `panel` (armour plates and painted stripes) and `belt` (tracks) for angular ones; `copies` repeats a part: wheels, louvres, bolts, windows, spinning barrels.
- **Surfaces:** `finish_parts` paints many parts at once, the plating over them too, and leaves lamps alone, with a tested recipe in any colour: worn armour, clean paint, bare metal, machinery, rust, rock, concrete, rubber, skin, wood, glass. They are `FINISHES` in `glbkit.py`.
- **Animations** are checked as they are made, and `make_walk` handles legs out to the side as well as legs under the body. It walks forward, back, or turns on the spot, and says how fast the game should move the model.
- **Print real sizes on the sheet** if you can (length and width). If its views disagree, the front view's width is used.
- **Armour:** a rounded body can get rows of overlapping shells by itself. They are separate parts, named like `hull_armour` and `hull_trim`.
- **Warnings:** Qwen is told at once when a build hides another part, makes a part that touches nothing or lies wholly inside another, leaves a part behind when what it stood on moved, or puts two colours in one plane, which flickers.
- **Taken back by itself:** a build that makes the side or top view clearly worse (3 per cent or more) is undone by the Python. The same build sent again stays.
- **Checking itself:** after a build Qwen is told whether the outline matches better or worse than before, and it can take back its own build. It also sees how each part was built, so it can change one number instead of starting again.
- **Say what a shape is** when the picture leaves room for doubt: `each leg is one long arched pod, front to back, on the ground at both ends`.

### Thinking
Qwen may think for 2000 tokens in each step, about 7 minutes at most, and then has to act. `python3 glbqwen.py --think 4000` gives it more, `--think 0` removes the limit. `/think` only shows or hides it.

### Live view
It opens by itself as soon as a project is chosen, in every phase; `/live off` keeps it closed until you type `/live`. The page updates after every change Qwen makes. Use the page that `/live` opens: each chat has its own address, and other editor tabs do not update.

The chat also checks the page every 3 seconds, even while Qwen is thinking. If you reload the page, or something else changes the project file, the page is brought up to date by itself. In that case the file wins over edits in the page that Qwen has not picked up yet.

You can edit in it too. Your changes go into the project before Qwen's next step, and Qwen is told which parts you changed. If you open another project in that page, the chat leaves it alone until you type `/live`.

### Pictures
Drag them into a message: `make the feet like <picture>`. The first is the reference to match, later ones are examples, 5 at most. PNG, JPEG, WebP, GIF, BMP, TIFF and iPhone photos (HEIC) work. Add them at the start if you can: a new one makes Qwen read the conversation again.

### Take a break
Type `/pause`, then `/quit`. It prints the command that brings the chat back, for example:

```bash
python3 glbqwen.py /resume 1230-a3f9
```

The conversation, pictures, project, phase, settings and undo steps come back. If the project was changed meanwhile, Qwen is told and the older undo steps are dropped. The first reply is slow, as Qwen reads the whole chat again.

### One request without the chat
```bash
export QWEN_URL=http://192.168.188.84:8082
python3 glbqwen.py ask "Work on insect_tank/insect_tank.glbproj.json: make the feet larger." samples/sample2.png --steps 80
```

This is for the `model` phase. Use the chat for the others.

## Files
| File | What it does |
|---|---|
| `mini/setup.sh` | first install on the mini; runs `update.sh` at the end |
| `mini/update.sh` | downloads the model, installs `qwen4-run`, starts and tests it |
| `mini/qwen4-run` | starts Qwen; installed as `~/.local/bin/qwen4-run` |
| `glbqwen.py` | the chat |
| `glbkit.py` | the phases, and the modelling, joint and animation tools made for Qwen |
| `glbgame.py` | the light copy for the game |
| `glbclaude.py` | sends the chat to Claude instead of Qwen |
| `tests/` | the checks to run after a change to the Python; see [README.md](README.md) |
| `samples/` | example reference pictures |

Written while you work:

| Where | What |
|---|---|
| `<project>.before-<date>.glbproj.json`, beside the project | the project as it was before the first change of each chat. To go back, copy it over the project file while no chat is open. |
| `<project>.views.json`, beside the project | where each view is on the reference picture |
| `<project>.parts.json`, beside the project | how each part was built, its last six versions |
| `<project>.after-<phase>.glbproj.json`, beside the project | the project after each phase of `/auto` |
| `assistant/lessons/lessons.md` in the editor's folder | what you taught with `/lesson` |
| `~/.glbqwen.json` | what the chat remembers |
| `~/.glbqwen-paused/` | paused chats, a few MB each |

The backups and paused chats are never deleted for you.

## Settings
- One run: `CTX=16384 qwen4-run`, `PORT=8090 qwen4-run`, `HOST=127.0.0.1 qwen4-run`
- Permanent: `PORT=8090 LAN=0 bash ~/qwen4-setup/update.sh` (`LAN=0` allows only the mini itself to connect)
- Changed `mini/qwen4-run`? Copy it over as in step 1, then run `update.sh`.
- New key: `openssl rand -hex 16 > ~/.qwen4-key` on the mini, restart Qwen, then copy the key to your Mac again.

Other apps: base URL `http://<mini-address>:8082/v1`, the key from `~/.qwen4-key`, context limit 49152. The model's name is shown by `/v1/models`.

## Problems
| Problem | Fix |
|---|---|
| `Qwen is not reachable` | Start it with `qwen4-run` on the mini. Check the address there with `ipconfig getifaddr en0`, and the firewall. |
| `Qwen is still loading` | Wait. The chat goes on by itself. |
| `returned 401` | Copy the key again (install step 2.3). |
| The live view stopped updating | The page was closed or shows another project. Type `/live`. |
| `This tool needs the editor page` | Type `/live`, then press Enter to go on. |
| `The editor page did not link up` | Open the address it shows in your browser, then type `/live`. |
| `MCP is not reachable` | Start Docker and the GLB editor's container on your Mac. |
| `Qwen is going round in circles` | The chat stopped it after 3 identical or 5 failed steps in a row. Ask for one smaller part, or say it another way. If it keeps happening, type `/new`: the model stays. |
| `Port 8082 is in use` | Qwen is probably running already. |
| `command not found: qwen4-run` | Open a new Terminal, or use `~/.local/bin/qwen4-run`. |
| Very slow, or out of memory | Quit Docker and other apps on the mini, or try `CTX=16384 qwen4-run`. |
| Installer or Qwen fails | See `~/Library/Logs/qwen4.log` on the mini. |

Traffic is plain HTTP. Use it only on a network you trust, and do not forward the port on your router.
