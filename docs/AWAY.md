# Working while away

> **Using Infinitary?** Skip this page. Its
> [iPhone and iPad app](https://apps.apple.com/app/infinitary/id6838484382)
> reaches your machines over your own private network with nothing to set up.
> This guide is for the terminal route (FirstMate in Herdr).

Running the fleet from a phone, from anywhere - a hotel, a plane, a queue for a
ride. Three pieces, each solving a different half of the problem:

| | |
|---|---|
| **ntfy** | the machine tells you when it needs you |
| **Tailscale + Termius** | you reach the machine from anywhere |
| **`/afk`** | the fleet stops interrupting you over routine things |

Set all three up **before** you leave, and test the connection on cellular with
wifi off. A tunnel that works on your home network proves nothing about a hotel.

---

## 1. ntfy - getting told

Without this, nothing tells you anything. FirstMate records that it is waiting
on you perfectly well; it simply has no way to say so. That is how a fleet ends
up with twenty open decisions, nothing running, and a captain who has no idea.

### On the laptop

`config/wedge-alarm` in your FirstMate home lists alert channels, one per line.
It is local and gitignored, so your topic never gets committed.

```
herdr
command: curl -fsS -H "Title: firstmate @ $(hostname)" -H "Priority: high" -d "$1" https://ntfy.sh/YOUR-TOPIC
```

`herdr` shows an in-app notification for when the terminal is open but you are
not looking at that pane. The `command:` line is the one that reaches a phone.

Pick a **long random topic**: `kunfig-` plus some hex is fine.

```bash
echo "kunfig-$(openssl rand -hex 6)"
```

> **The topic is a secret, not a password.** ntfy.sh topics are public URLs -
> anyone who knows the string can read your alerts *and* post to them. Random is
> enough for this. Never paste it into a public repo or an issue.

Include `$(hostname)` in the title. With more than one machine publishing to one
topic, that is the only way to know which one is asking.

### On the phone

Install **ntfy** ([iOS](https://apps.apple.com/us/app/ntfy/id1625396347) ·
[Android](https://play.google.com/store/apps/details?id=io.heckel.ntfy)),
tap **+**, enter your topic, leave the server as the default.

### Test it

Run exactly what the daemon runs, so `$1` substitution is proven rather than
assumed:

```bash
sh -c 'curl -fsS -H "Title: test" -d "$1" https://ntfy.sh/YOUR-TOPIC' x "test push"
```

A JSON blob comes back and the phone buzzes.

### What it currently covers

**Only wedges** - the away-mode supervisor stalling past its defer window. It
does **not** yet fire when a decision opens or a PR is ready. That gap is the
single most valuable thing left to build here; until it exists, `/bearings` on a
schedule is the workaround.

### Multiple machines

Topics are channels, not device pairings. Any machine that knows the topic can
publish; any device subscribed receives. Put the same topic on every machine and
subscribe once.

Each machine still runs **its own FirstMate with its own decision queue**. ntfy
unifies the notifications; it does not sync the state. Decisions raised on the
desktop are answered on the desktop.

---

## 2. Tailscale + Termius - reaching the machine

### Why not plain SSH

Plain SSH needs an **inbound** connection: your phone has to reach into the
laptop. NAT, Windows Firewall, the Hyper-V layer, and - the one that actually
killed it here - consumer mesh routers with client isolation each get a veto.
Eero's guest isolation blocks two devices on the same network from talking, and
no amount of correct sshd config fixes that.

Tailscale is **outbound from both ends**. Each device dials out to Tailscale's
coordination servers, which stitch an encrypted tunnel between them. Nothing
ever accepts an inbound connection, so isolation, NAT, and hotel wifi are all
irrelevant. Same trick that makes ntfy work.

### Setup

```powershell
& "C:\Program Files\Tailscale\tailscale.exe" up
```

Open the URL it prints and sign in (a free personal account is enough). Install
Tailscale on the phone and sign in with the same account.

Then get the address to connect to:

```powershell
& "C:\Program Files\Tailscale\tailscale.exe" ip -4
```

It looks like `100.x.y.z` and, unlike a LAN address, it does not change.

### sshd inside WSL

kunfig does not install this; set it up once:

```bash
sudo apt install -y openssh-server
```

Harden it - key-only, one user - in `/etc/ssh/sshd_config.d/99-kunfig.conf`:

```
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
AllowUsers YOUR-LINUX-USER
ClientAliveInterval 300
```

```bash
sudo sshd -t && sudo systemctl enable --now ssh
```

Add your phone's public key to `~/.ssh/authorized_keys` (mode `600`, `~/.ssh`
mode `700`).

### Termius

Generate a key **on the phone** (Ed25519), export the **public** key, paste it
into `authorized_keys`. Then create a host:

| | |
|---|---|
| Address | the `100.x.y.z` Tailscale address |
| Port | 22 |
| Username | your Linux username |
| Key | the one you generated |

**Test with wifi off, on cellular.** That is the only test that resembles being
away.

### Keeping the machine reachable

- **Power:** on AC the laptop must never sleep and the lid must do nothing.
  Check `powercfg /query` for `STANDBYIDLE` and `LIDACTION` on AC - both `0`.
- **WSL:** it shuts down when idle, which closes port 22 with it. Keeping
  WezTerm open with a live session is enough, and is what you do anyway.

---

## 3. `/afk` - not being interrupted

Type `/afk` in FirstMate before you go.

Away mode makes the token tradeoff explicit and consented: the supervisor
handles routine wakes itself instead of waking FirstMate's model for each one,
and escalations arrive as one pre-read batched digest rather than a stream of
interruptions. It still reaches you immediately for a decision, a failure, a
credential, or work ready for review.

The flag survives a restart. There is no `/back` - **the first ordinary message
you send is the return signal**, so simply answering something exits away mode.
Re-send `/afk` when you are done.

---

## The daily rhythm

**Morning, on hotel wifi:**

```
/bearings          # what landed overnight, what needs you
<answer decisions, dispatch the day's work>
/afk
```

**In a queue:** phone buzzes → open Termius → answer → `/afk` again.

**Typing long instructions on a phone:** use dictation rather than thumbs. Both
phone keyboards have a microphone key, and it works fine inside Termius.

---

## Before you leave

- [ ] `config/wedge-alarm` written, topic random, hostname in the title
- [ ] ntfy installed on the phone and subscribed
- [ ] Test push received on the phone
- [ ] Tailscale signed in on laptop **and** phone
- [ ] Termius connects over **cellular with wifi off**
- [ ] Sleep and lid settings confirmed on AC
- [ ] **Decisions cleared and the week's work dispatched.** The most common
      failure is not connectivity - it is leaving with the fleet blocked. Work
      that is waiting on you does not start itself while you are gone, no matter
      how good the remote access is. Run `/bearings`, clear Captain's Call, then
      `/afk`.

---

## When something does not work

**Termius times out.** Almost always the transport, not sshd. Confirm
`tailscale status` shows both devices on both ends, and that you are using the
`100.x` address rather than a LAN one.

**Connects from the laptop but not the phone.** If you are using a LAN address,
that is the client-isolation problem - switch to Tailscale.

**Nothing has notified you in days.** Check whether anything is actually
running. `in_flight: 0` with open decisions means the fleet is not stuck, it is
waiting, and nothing currently pushes that fact. See
[the workflow section](../README.md#how-the-workflow-actually-works), knob 2.
