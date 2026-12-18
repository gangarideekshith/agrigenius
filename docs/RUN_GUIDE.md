# AgriGenius – Run Guide for Beginners (Windows)

> How to install, start, use, stop and fix AgriGenius on a Windows PC, step by step. No coding knowledge needed.
> Written 2026-12-19 and tested on Windows 11 with the scripts in `scripts\windows\`.
> Plain-text copy: `RUN_AGRIGENIUS.txt` in the project folder. PDF copy: `exports\AgriGenius_Run_Guide.pdf`.

---

## Contents

1. [The 3 buttons you will use every day](#1-the-3-buttons-you-will-use-every-day)
2. [What AgriGenius is made of](#2-what-agrigenius-is-made-of)
3. [Install the tools (one time)](#3-install-the-tools-one-time)
4. [First-time setup (one time)](#4-first-time-setup-one-time)
5. [Turn on the free chat assistant (optional)](#5-turn-on-the-free-chat-assistant-optional)
6. [Daily use: start, check, stop](#6-daily-use-start-check-stop)
   - [Alarms and reminders for farm work](#alarms-and-reminders-for-farm-work)
7. [Doing it by hand: every part step by step](#7-doing-it-by-hand-every-part-step-by-step)
8. [Troubleshooting](#8-troubleshooting)
9. [Words you will see](#9-words-you-will-see)
10. [Run the tests (optional, for developers)](#10-run-the-tests-optional-for-developers)

---

## 1. The 3 buttons you will use every day

Open the project folder `C:\dev\agrigenius` in File Explorer. You will find these files there:

| Double-click this file | What it does | When |
|---|---|---|
| **`Setup AgriGenius (first time).bat`** | Checks your tools, creates the settings, installs everything and loads the farming knowledge | Once, on a new computer (and again after big updates) |
| **`Start AgriGenius.bat`** | Starts all parts of the app and opens the website in your browser | Every time you want to use the app |
| **`Check AgriGenius.bat`** | Shows which parts are running and what is missing. Changes nothing | Whenever something looks wrong |
| **`Stop AgriGenius.bat`** | Stops everything. **Your data is kept** | When you are done |

Each one opens a black window that explains what it is doing, and it stays open at the end so you can read the result. Press any key to close it.

> **First time on this computer?** Do [part 3](#3-install-the-tools-one-time) and [part 4](#4-first-time-setup-one-time) first.

---

## 2. What AgriGenius is made of

AgriGenius is not one program but **four parts that work together**. Think of a shop:

| Part | Shop picture | Technology | Address on your PC |
|---|---|---|---|
| **Database** | The storeroom: keeps accounts, farms, reminders, chat history | PostgreSQL, running inside **Docker Desktop** | port 5432 |
| **ML service** | The crop expert in the back room | Python + FastAPI | http://127.0.0.1:8001 |
| **Backend** | The shop manager: checks logins, applies rules, talks to everyone | Java + Spring Boot | http://localhost:8080 |
| **Website** | The shop counter: what you see and click | Angular | **http://localhost:4200** ← open this one |

The chat assistant also uses **Google Gemini** on the internet (free key, optional) and a set of **farming articles** stored in the database.

All four parts must run at the same time. The **Start** button starts them in the right order. You will see **three extra windows** titled *AgriGenius - ML service*, *AgriGenius - Backend* and *AgriGenius - Website*. **Leave them open** while you use the app; closing one stops that part.

"Port" just means a door number on your own computer. Nothing is reachable from the internet: every part listens only on your PC.

---

## 3. Install the tools (one time)

You need five free programs. Install them in this order, accepting the default options unless a step says otherwise. **Restart the computer after installing all of them.**

### 3.1 Docker Desktop (runs the database)

1. Go to https://www.docker.com/products/docker-desktop/ and click **Download for Windows**.
2. Run the installer. Keep **"Use WSL 2"** ticked.
3. Restart when asked.
4. Open **Docker Desktop** from the Start menu. Accept the terms. You can skip signing in.
5. Wait until the bottom-left corner says **Engine running** (green).

**Check:** open PowerShell (see the tip below) and type `docker --version`. You should see a version number.

> **How to open PowerShell:** press the **Windows key**, type `powershell`, press **Enter**. A blue or black window opens. You type a command and press Enter.
>
> **Open PowerShell in the project folder:** in File Explorer open `C:\dev\agrigenius`, click the address bar, type `powershell`, press Enter.

### 3.2 Java 21 (runs the backend)

1. Go to https://adoptium.net/temurin/releases/?version=21
2. Choose **Windows**, **x64**, **JDK**, version **21**, and download the **.msi** file.
3. In the installer, on the "Custom Setup" page, set **"Set JAVA_HOME variable"** to *"Will be installed on local hard drive"*.
4. Finish the installer.

**Check:** in a **new** PowerShell window type `java -version`. The first line should contain `21`.

(Already have another Java 21, for example from Oracle in `C:\Program Files\Java\jdk-21...`? That works too: the scripts find it.)

### 3.3 Node.js (runs the website)

1. Go to https://nodejs.org and download the **LTS** version (Windows Installer, .msi).
2. Install with the default options. You can leave "Tools for native modules" unticked.

**Check:** `node -v` shows `v22` or higher.

### 3.4 Python 3.12 (runs the ML service)

1. Go to https://www.python.org/downloads/windows/ and download **Python 3.12** (Windows installer, 64-bit).
2. On the first installer screen **tick "Add python.exe to PATH"**, then click **Install Now**.

**Check:** `py -3.12 --version` shows `Python 3.12.x`.

### 3.5 Get the project code (skip if `C:\dev\agrigenius` already exists)

1. Install **Git** from https://git-scm.com/download/win (default options).
2. In PowerShell:
   ```powershell
   New-Item -ItemType Directory -Force C:\dev | Out-Null
   ```
   ```powershell
   git clone https://github.com/gangarideekshith/agrigenius.git C:\dev\agrigenius
   ```

### 3.6 Optional: VS Code

For reading and editing files comfortably: https://code.visualstudio.com. Notepad is enough for this guide.

---

## 4. First-time setup (one time)

1. Make sure **Docker Desktop is open** and says *Engine running*.
2. In `C:\dev\agrigenius`, double-click **`Setup AgriGenius (first time).bat`**.
3. Wait. The first time takes **10–20 minutes** because it downloads packages. Each step prints `[OK]` when done:

| Step | What happens | Time (first run) |
|---|---|---|
| 1 | Checks Java 21, Node.js, Python 3.12 and Docker | seconds |
| 2 | Creates the settings file `.env` with **new random passwords** (never shown) and `ml-service\.env` with the matching key | seconds |
| 3 | Installs the ML service's Python packages and trains the crop model | 2–5 min |
| 4 | Installs the website packages | 2–5 min |
| 5 | Starts the database | under 1 min |
| 6 | Loads the chatbot's 34 farming articles (English and Telugu) and downloads the search model | 5–10 min |

4. When it says **Setup is complete**, press any key to close the window.

Setup is **safe to run again**: finished steps are skipped and your existing settings are kept. If a step fails, it shows `[X]` with what to do; fix that and double-click Setup again.

> **Keep `.env` safe.** It holds your database password. If you delete it and run Setup again, the new password will not match your existing database (see [troubleshooting](#8-troubleshooting), "password authentication failed").

---

## 5. Turn on the free chat assistant (optional)

Without this, everything works except the **Chat** page, which says *"The chat assistant is not configured yet"*.

1. Go to https://aistudio.google.com/apikey and sign in with any Google account.
2. Click **Create API key** and copy the key (it usually starts with `AIza`). **Do not share it.**
3. Open `C:\dev\agrigenius\.env` in Notepad: right-click the file → **Open with** → **Notepad**. (If you cannot see `.env`, in File Explorer choose **View → Show → File name extensions** and **Hidden items**.)
4. Find these lines (or add them at the end) and make them look like this, with your key after `CHAT_API_KEY=`, no spaces and no quotes:
   ```
   CHAT_PROVIDER=openai
   CHAT_BASE_URL=https://generativelanguage.googleapis.com/v1beta/openai
   CHAT_API_KEY=paste-your-key-here
   CHAT_MODEL=gemini-3.5-flash-lite
   CHAT_EFFORT=none
   ```
   If a line starts with `#`, remove the `#` (a `#` turns a line off).
5. Save (**Ctrl + S**) and close Notepad.
6. Restart the app: double-click **Stop AgriGenius.bat**, then **Start AgriGenius.bat**.
7. Double-click **Check AgriGenius.bat**: it should say *Chat assistant: on*.

**About the free tier:**
- There is a daily limit on questions.
- Google may use what is typed to improve its products, so don't type personal details.
- A paid OpenAI key also works; see `docs\engineering\DEVELOPMENT.md`.

The chatbot answers farming questions from the 34 Wikipedia articles loaded in step 6 of Setup, and shows its sources under each answer. It will not invent live prices or weather, and it always suggests confirming with your local **Krishi Vigyan Kendra (KVK)**.

---

## 6. Daily use: start, check, stop

### Start

1. Double-click **`Start AgriGenius.bat`**. (Docker Desktop is opened for you if it is closed.)
2. Three windows open: *AgriGenius - ML service*, *AgriGenius - Backend*, *AgriGenius - Website*. **Leave them open.**
3. The Start window waits until every part answers, then opens **http://localhost:4200** in your browser:
   - usually about 1 minute;
   - up to 5 minutes the very first time.
4. On the website: **Create an account** (mobile number + password), sign in, and use **Home**, **Crop advice**, **My profile**, **Reminders** and **Chat**.

Double-clicking Start again while the app runs is harmless: running parts are left alone.

### Alarms and reminders for farm work

Use reminders to plan farm work: watering, fertilizer, spraying, weeding, inspection, soil testing, sowing and harvest. When the time comes, AgriGenius alerts you.

**Create a reminder:**
1. Sign in and click **Reminders** in the menu (or the *Farm reminders* card on **Home**).
2. Click **New reminder**.
3. Fill in:
   - **What needs to be done?** (for example *Water the paddy field*);
   - **Type of work**;
   - **Priority**;
   - **Crop** (optional);
   - **Date and time** (it cannot be in the past);
   - **Notes** (optional).
4. Click **Save reminder**. You see *Reminder saved.*

**When the time arrives** (within about 2 minutes):
- the **bell** at the top shows a red count; click it to read the alert;
- the reminder appears under **Overdue** until you act on it;
- with **device alerts** on, Windows also shows a pop-up in the corner of the screen.

**Turn on device alerts (once per browser):**
1. Click the **bell** at the top.
2. Click **Turn on device alerts**.
3. When the browser asks, click **Allow**.

If you clicked *Block* by mistake: click the lock icon left of `localhost:4200` in the address bar → **Notifications** → **Allow**, then reload the page.

**Manage reminders:** on the **Reminders** page the tabs show **Overdue**, **Today**, **Upcoming**, **Pending**, **Completed** and **All**. Each reminder has **Mark done**, **Edit**, **Reopen** and **Delete**. Delete asks you to confirm first.

> ⚠️ **Important:** alarms work **only while AgriGenius is open in a browser tab** and the app is running (Start AgriGenius.bat).
> - Nothing rings when the browser or the computer is off.
> - A phone may pause a background tab.
> - Reminders do not repeat on their own (create one per date), and there is no snooze or sound yet.
>
> Phone and SMS alarms are planned for a later version.

### Check

Double-click **`Check AgriGenius.bat`** to see the state of each part:
- tools;
- which settings are present (names only, never the values);
- the chat assistant;
- the number of farming documents loaded;
- for each part: running, starting or stopped.

### Stop

Double-click **`Stop AgriGenius.bat`**. It:
1. closes the three AgriGenius windows;
2. stops anything still using the app's ports (only Java, Node or Python programs; anything else is reported and left alone);
3. stops the database. **Your data is kept.**

You can then quit Docker Desktop from the taskbar (right-click the whale icon → **Quit Docker Desktop**) to free memory.

> ⚠️ **Never** run `docker compose ... down -v` or delete the Docker volume `agrigenius_postgres_data`: that **erases every account and all data**.

---

## 7. Doing it by hand: every part step by step

The buttons above do all of this for you. Use this part to understand what happens, or if a script is blocked on your PC.

You need **four PowerShell windows**, one per part. To open each one in the right folder, use the tip in [3.1](#31-docker-desktop-runs-the-database). In VS Code you can instead use **Terminal → New Terminal** and the **Split** button.

Start them **in this order**: 7.1, 7.2, 7.3, 7.4. Stop them in reverse: 7.4, 7.3, 7.2, 7.1.

> On this PC, PowerShell blocks `npm` and `npx` scripts. Always type **`npm.cmd`** and **`npx.cmd`**. That is not an error you need to fix.

### 7.1 Database (PostgreSQL in Docker)

**Start** (Docker Desktop must say *Engine running*):
```powershell
cd C:\dev\agrigenius
```
```powershell
docker compose --env-file .env -f infra/docker-compose.yml up -d
```
**Check:**
```powershell
docker ps --filter name=agrigenius-postgres
```
Success: the STATUS column says **`(healthy)`** (wait 10–20 seconds after starting). This window is free again afterwards.

**Stop (keeps data):**
```powershell
docker compose --env-file .env -f infra/docker-compose.yml stop
```

### 7.2 ML service (Python FastAPI)

**One-time preparation** (Setup does this for you):
```powershell
cd C:\dev\agrigenius\ml-service
```
```powershell
py -3.12 -m venv .venv
```
```powershell
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```
```powershell
.\.venv\Scripts\python.exe -m training.train_crop_model --csv data/raw/Crop_recommendation.csv --out models/crop_recommendation --version 1.0.0 --data-label DEMO_PUBLIC_DATASET --seed 42
```
It also needs `ml-service\.env` with `ML_INTERNAL_API_KEY=` set to **exactly the same value** as `ML_SERVICE_API_KEY` in the main `.env`.

**Start** (keeps running, leave the window open):
```powershell
cd C:\dev\agrigenius\ml-service
```
```powershell
.\.venv\Scripts\python.exe -m app
```
Success: `Uvicorn running on http://127.0.0.1:8001`.

**Check** (in another window): `Invoke-RestMethod http://127.0.0.1:8001/health/ready` → `status : ready`.

**Stop:** click in its window and press **Ctrl + C**.

### 7.3 Backend (Java Spring Boot)

**Start** (keeps running; the first start downloads packages and can take several minutes):
```powershell
cd C:\dev\agrigenius\backend
```
```powershell
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=local"
```
The quotes around `"-Dspring-boot.run.profiles=local"` are required in PowerShell.

Success: `Started AgriGeniusApplication in ... seconds`.

**Check:** `Invoke-RestMethod http://localhost:8080/actuator/health` → `status : UP`. API documentation: http://localhost:8080/swagger-ui.html

**Stop:** press **Ctrl + C** in its window. If it asks *Terminate batch job (Y/N)?*, type **Y** and press Enter.

**Load the farming knowledge** (once per database; Setup does this for you):
```powershell
cd C:\dev\agrigenius\backend
```
```powershell
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=local,ingest"
```
It needs the database running and finishes on its own with `Knowledge ingestion finished`. Running it again is safe: unchanged articles are skipped.

### 7.4 Website (Angular)

**One-time preparation** (Setup does this for you, and you should repeat it after pulling new code):
```powershell
cd C:\dev\agrigenius\frontend
```
```powershell
npm.cmd ci
```
**Start** (keeps running):
```powershell
cd C:\dev\agrigenius\frontend
```
```powershell
$env:NG_CLI_ANALYTICS = 'false'; npx.cmd ng serve
```
`NG_CLI_ANALYTICS = 'false'` stops Angular from asking a yes/no question that would otherwise pause the start.

Success: `Local: http://localhost:4200/`. Open that address in Chrome or Edge.

**Stop:** press **Ctrl + C** in its window.

---

## 8. Troubleshooting

**First step for any problem:** double-click **`Check AgriGenius.bat`**, and look at the window of the part that has a problem (*AgriGenius - Backend*, and so on). The last red or yellow lines usually name the cause.

### Installing and setup

| What you see | Why | What to do |
|---|---|---|
| `Java 21 was not found` | Java 21 is not installed, or is installed somewhere unusual | Install Temurin JDK 21 ([3.2](#32-java-21-runs-the-backend)). Restart the computer. |
| `Node.js ... is too old` or `Node.js is missing` | Node.js older than 22 or not installed | Install the LTS from https://nodejs.org ([3.3](#33-nodejs-runs-the-website)). |
| `Python 3.12 is missing`, or typing `python` opens the Microsoft Store | Python not installed, or Windows' "app alias" is in the way | Install Python 3.12 with **Add python.exe to PATH** ticked ([3.4](#34-python-312-runs-the-ml-service)). Optionally turn off the alias: Settings → Apps → Advanced app settings → App execution aliases → turn off *python.exe* and *python3.exe*. |
| `Docker Desktop is missing` | Docker not installed | Install it ([3.1](#31-docker-desktop-runs-the-database)). |
| Docker Desktop says **WSL needs updating** or **Virtualization is disabled** | Docker needs Windows' WSL 2 and CPU virtualization | In PowerShell **as administrator**: `wsl --update`, then restart. If it still says virtualization is off, enable "Intel VT-x" or "AMD-V/SVM" in the PC's BIOS/UEFI settings (search your PC model + "enable virtualization"). |
| `.env exists but these settings are missing or still placeholders: ...` | The settings file was copied by hand and not filled in | Open `.env` in Notepad and give each named setting a long random value. Or rename `.env` to `.env.old` and run Setup again — **only if you have no data yet** (see "password authentication failed"). |
| `Installing the Python/website packages failed` | Internet problem, proxy or antivirus | Check your internet and run Setup again. On an office network, ask IT about a proxy. |
| A `.bat` file flashes and closes, or does nothing | Opened from inside a ZIP file, or blocked by antivirus | Extract the project first, so it is a normal folder in `C:\dev\agrigenius`. Allow the file in your antivirus. You can also run it from PowerShell: `powershell -ExecutionPolicy Bypass -File scripts\windows\start.ps1`. |
| Windows says **"Windows protected your PC"** | SmartScreen warning for downloaded files | Click **More info → Run anyway**. Only do this for files from your own project folder. |

### Starting

| What you see | Why | What to do |
|---|---|---|
| `Docker Desktop did not finish starting` | Docker is slow or stuck | Open Docker Desktop, wait for *Engine running*, then Start again. If it never gets there: Docker Desktop → Troubleshoot → **Restart**. |
| `The database did not become healthy` or `ports are not available` | Another PostgreSQL uses port 5432, or the port is still closing | Wait 10 seconds and Start again. If you installed PostgreSQL separately, stop its Windows service (Services app → postgresql → Stop) or change `POSTGRES_PORT` and `DB_PORT` in `.env` to `5433`. |
| Backend window: **`password authentication failed for user`** | `.env` was re-created, so its password no longer matches the existing database | Put back your old `.env` (for example from `.env.old`). If you have **no data to keep**, a developer can reset the database volume — this **erases all data**, so ask first. |
| Backend window: `The JAVA_HOME environment variable is not defined correctly` | Old Java setting | Use **Start AgriGenius.bat** (it sets Java for you), or reinstall JDK 21 with "Set JAVA_HOME". For this window only: `$env:JAVA_HOME = "C:\Program Files\Java\jdk-21.0.12.1"` (use your own folder). |
| Backend window: `Unable to establish loopback connection` / `Connector ... failed to start` | A Windows/Java networking quirk on some PCs | The Start script fixes it. By hand: `$env:JDK_JAVA_OPTIONS = "-Djdk.net.unixdomain.tmpdir=C:\dev\tmp"` after `New-Item -ItemType Directory -Force C:\dev\tmp`. |
| Backend window: `Could not resolve placeholder` or `apiKey ... must not be blank` | A required setting is missing in `.env` | Run **Check AgriGenius.bat** to see which one, then add it (or run Setup). |
| Backend takes very long the first time | It downloads Java packages and the 100+ MB search model once | Wait (up to 10 minutes on slow internet). Later starts take about 30 seconds. |
| ML window: error about `internal_api_key` | `ml-service\.env` is missing, or the key is too short | Run Setup again: it creates or fixes the file. |
| `Port 8080 (or 4200 / 8001) was already in use` | An old copy is still running | Double-click **Stop AgriGenius.bat**, then Start. Still busy? `netstat -ano \| findstr :8080`, then `Stop-Process -Id <last number>`. |
| Website window asks *"Would you like to share pseudonymous usage data?"* | Angular's first-run question | Type **N** and press Enter (the Start script avoids this). |
| `npx.ps1 cannot be loaded because running scripts is disabled` | PowerShell safety setting | Type `npx.cmd` / `npm.cmd` instead of `npx` / `npm`. No setting needs changing. |
| Website shows errors after pulling new code | Packages are outdated | Run Setup with reinstall: `powershell -ExecutionPolicy Bypass -File scripts\windows\setup.ps1 -Reinstall` |

### Using the app

| What you see | Why | What to do |
|---|---|---|
| The browser says *This site can't be reached* at localhost:4200 | The website part is not running | Run **Check**; then **Start**. |
| Sign-in or every page shows an error | The backend is not running or still starting | Wait a minute, or look at the *AgriGenius - Backend* window. |
| **Crop advice**: *service unavailable* | ML service stopped, model not trained, or keys differ | Run **Check**. Run Setup (it trains the model and fixes `ml-service\.env`), then Stop and Start. |
| **Chat**: *The chat assistant is not configured yet* | No chat key in `.env` | Follow [part 5](#5-turn-on-the-free-chat-assistant-optional), then Stop and Start. |
| **Chat**: *temporarily unavailable* | The AI provider refused the request: free daily limit reached, wrong key, or a model name that no longer exists | Wait and try later (limits reset daily). Check the key in `.env`. The Backend window names the reason, for example `RateLimitException` (limit) or `NotFoundException` (model name). If it is the model name, try `CHAT_MODEL=gemini-flash-lite-latest`. |
| **Chat**: always *"no verified information"* | The farming articles are not loaded, or the question is outside them | Run **Check** (it shows the documents count). If it is 0, run Setup. Questions about live prices or weather are refused on purpose. |
| You get logged out after a while | Sign-in expires for safety | Sign in again. |
| Reminders don't ring when the browser is closed | Alarms work only inside the open app | Keep the AgriGenius tab open and the app running. Phone/SMS alarms are not built yet. |
| A reminder time passed but no alert came | Alerts arrive up to about 2 minutes late, only while the backend runs, and only for the signed-in farmer | Wait 2 minutes with the app open. Check that **Backend** is running (Check AgriGenius.bat). Look under **Overdue**. |
| No Windows pop-up, only the bell count | Device alerts are off or blocked, or Windows *Do not disturb / Focus* is on | Bell → **Turn on device alerts** → **Allow**. If it says *blocked in your browser settings*, use the lock icon in the address bar → Notifications → Allow. Turn off Focus in Windows Settings → System → Notifications. |
| *This date and time has already passed* when saving | The date/time is in the past | Pick a later time. |

### Getting help

When asking someone for help, send:
- a screenshot of **Check AgriGenius.bat**;
- the last 20 lines of the failing part's window.

**Never send the contents of `.env`:** it holds your passwords and keys.

---

## 9. Words you will see

| Word | Meaning |
|---|---|
| **Terminal / PowerShell** | A window where you type commands and press Enter |
| **Docker / container** | A tool that runs a ready-made program (here the database) in a sealed box |
| **Port** | A door number on your own computer, e.g. 4200 for the website |
| **localhost** | "This computer" |
| **`.env`** | The settings file with passwords and keys. Private, never shared or uploaded |
| **Backend** | The behind-the-scenes server that holds the rules and talks to the database |
| **Frontend / website** | The pages you see in the browser |
| **ML service / model** | The program that suggests crops from soil and weather numbers |
| **API key** | A secret password that lets the app use an online service such as Gemini |
| **Ingestion** | Loading the farming articles into the database so the chatbot can search them |
| **KVK** | Krishi Vigyan Kendra, the local agricultural science centre |

---

## 10. Run the tests (optional, for developers)

Docker must be running for the backend tests.
```powershell
cd C:\dev\agrigenius\backend; .\mvnw.cmd -B verify
```
```powershell
cd C:\dev\agrigenius\ml-service; .\.venv\Scripts\python.exe -m pytest -q
```
```powershell
cd C:\dev\agrigenius\frontend; npx.cmd ng test --watch=false; npx.cmd ng build
```

**Script reference:** `scripts\windows\setup.ps1` (`-Reinstall`), `start.ps1`, `status.ps1`, `stop.ps1` (`-KeepDatabase` leaves the database running). The `.bat` files in the project folder just run these. The scripts:
- never print secret values;
- never change system-wide settings;
- never delete the database.
