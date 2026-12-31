# לשחק עם חברים

30 בדצמבר 2026 · לגיא · שתי דקות קריאה. למממשים יש מפרט באנגלית מתחת לקו.

**מה תראה.** באולם הגדול של האקדמיה, אחת הקשתות הסגורות בקיר נפתחת ונדלקת, ומעליה שלט אחד: "לשחק עם חברים". לוחצים E ונמצאים מיד בחצר, מול בובת אימון. אין מסך בדרך ואין הגדרות. אפשר כבר לזרוק את הבובה, והיא חוזרת לעמוד אחרי שתי שניות.

בתחתית המסך יש שורה דקה: **Enter** לשחק, **I** להזמין חברים, **C** להקליד קוד של חבר. מעליה ארבעה מקומות: הכובע שלך ושלושה בוטים קטנים מקש. כשחבר מגיע, הכובע שלו מחליף בוט.

**לבד.** לוחצים Enter ומשחקים מיד מול שלושה בוטים שגם זורקים. היום הבוטים החלשים בכלל לא מכירים טלקינזיס, ולכן אף אחד לא זורק אותך. זה ישתנה רק כאן, לא בדירוג ולא בקמפיין.

**עם חברים.** לוחצים I ומופיע קוד של שישה תווים. שולחים אותו לחבר, הוא מקליד אותו בחצר שלו ורואה את הכובע שלך. מי שפתח את החדר לוחץ Enter וכולם יוצאים לאגם. בסוף, עמוד התוצאות נשאר כמו שביקשת, ואחרי שמונה שניות מתחיל עוד משחק. מי שרוצה לעזוב, עוזב, וזה תמיד גובר. חבר שמאחר מתאמן בחצר ונכנס למשחק הבא.

**איך זה עובד.** המחשב של מי שפתח את החדר מנהל את המשחק וגם משחק בו. זה פשוט יותר לשחקן, אבל אם הוא סוגר את המשחק או שהמחשב שלו נתקע, החדר נעצר לכולם.

**מה לא פתור**

- **עד שתהיה הזמנה ב־Steam, הקוד עובד רק בין מחשבים באותה רשת ביתית.** חבר בבית אחר לא יוכל להצטרף. זה החיסרון הכי גדול, ולכן כדאי להתחיל לבדוק את Steam במקביל ולא בסוף.
- לא מדדתי אם מחשב רגיל מסוגל גם לנהל משחק של ארבעה וגם להציג אותו חלק. זה הדבר הראשון שבודקים. אם לא, יש דרך חלופית במפרט.
- מתחילים עם ארבעה שחקנים לכל היותר. חמישה עד שמונה רק אחרי מדידה.
- חומת האש של Windows עלולה לשאול שאלה בפעם הראשונה שמזמינים. ברשת שמוגדרת "ציבורית" היא עלולה לחסום גם אחרי שמאשרים.
- בזמן ההמתנה כל אחד בחצר שלו. עוד לא מתאמנים יחד.

**שאלה אחת אליך, לא דחופה:** כשנגיע לחמישה עד שמונה שחקנים, האם זה יהיה הקרב הפתוח של שמונה דקות, עם יצורים וחזרה לחיים? זה המצב היחיד של כולם נגד כולם שבנוי היום לכמות כזאת. עד שתענה, החדר נשאר לארבעה.

זה תכנון מקריאת הקוד. לא הרצתי כלום.

---

# Specification

Read at `f84c9135` (`/home/user/work/check`), plus the unmerged branches `join` (`a0093f00`, furnished courtyard) and `fun1` (`9c088c90`, landing beat). **Nothing was run: no engine, no test.** Every number is a starting value, unmeasured, unless marked otherwise. "(calc)" is arithmetic. Names marked NEW do not exist.

## 1. The problem, checked

| Claim | Finding |
|---|---|
| No button opens a friends' room | True. `academy_session.gd` goes online only when `ORDAN_DUEL_ADDRESS` is set |
| Three seats and more only by flags | True. `--duel-server --duel-friends N` in `duel_entry.gd` |
| `LeagueServer` starts only headless | True. `open_server` returns false unless `DisplayServer.get_name() == "headless"` |
| A server that also plays does not exist | **Half true.** `DuelPair` already hosts and plays, two seats, over ENet or Steam |
| No four-seat practice from the academy | True. `_enter_academy_duel` passes no `party`, `players` or `training`. The match itself works: `DuelMatch` `opts.training`, started by `duel_entry._bot_start` |
| Low-tier bots cannot draw Telekinesis | True for tiers 1 to 3. `bot_brain.gd` takes the first `rank.schools` glyphs (`[2,3,5,7,7]`) and Telekinesis is sixth |
| Group maps leave out the courtyard | True. Also, **no** courtyard is furnished at this base; that is only in branch `join` |
| Not in the claim | The room size is fixed when the server opens and `_pair` waits for exactly that many. One guest leaving before the first round cancels the match for all. An in-room `--duel-friends 2` does not exist: two seats means the ranked ledger |
| Not in the claim | `Net.take_launch_lobby()` has no caller, and there is no GodotSteam add-on in the checkout |

## 2. Decision

**A host who plays: NEW `FriendsHost extends LeagueServer`, inside the host's own game.** A lone player starts the existing offline training match with the same button.

Why:

- One process means one firewall question, one window, one thing that can fail to start, and nothing left running after a crash.
- A Steam lobby belongs to the running game. A helper process would need its own Steam session or a relay through the host's game.
- `DuelPair` already proves local seat 0 beside a remote seat. `CupServer` already proves the hooks: seats that are not peers, skipped sends, one-time tickets.
- `LeagueServer` keeps the authority rules, the per-seat pose secrecy and the packet budget. A second server would have to copy them.

Rejected:

- **Headless helper process.** Two physics worlds on the host's machine and at least 1280 MiB more (`docs/tech/full_friends.md`). Its parent watch cannot work either: see section 9.
- **Extend `DuelPair` to N seats.** It has no member list, no seat barrier for N and no group sync.
- **One shared courtyard while waiting.** `DuelMatch.current`, `Combat.current`, `RuneTrap` and `Breakable.all` are per process, so a yard and a match cannot run side by side. A shared yard is a networked match of its own. Later.

**The risk is the host's frame.** Physics runs at 120 Hz on the same thread as drawing. Frame ms = draw / (1 - 0.12 × step ms). At 8 ms of drawing: a 4 ms step gives about 65 fps, 6 ms about 35, 7.8 ms about 8 (calc). Step 0 measures this **before** the network code is written.

**Fallback if step 0 fails:** the same `FriendsHost` with no local seat, run headless; the host joins it over 127.0.0.1 as a guest. Steps A and C do not change. This is why `FriendsHost` must never assume that it has a local seat.

**Seats.** Two to four people, and empty seats are bots up to four. The host can switch the bots off, so two friends can play alone. Messages and arrays are sized for eight from the first day. Five to eight opens only after a measurement and Guy's answer, as the open arena (`open_arena`, no bots in it over the network).

## 3. What the player sees

1. **The arch.** East side arch at y 39.5 in the great hall (`academy_hub.gd`, today a closed `hub_side_arch`). Lit, with a hanging sign. One prompt, `[E] Play with friends`. The other two side arches stay closed. The hub pause menu gets one row with the same words and the same action. Nothing else is added to the lobby.
2. **The yard.** Straight in: no page between. The courtyard (furnished after `join` merges), a dummy, B opens the book, and one large chalk Telekinesis glyph behind the dummy, without words. The dummy gets up in place after about 2 s.
3. **The strip**, bottom of the screen. The mouse is the wand, so every action has a printed key and a pad button.

| Who | Strip |
|---|---|
| Alone | `Play [Enter]` · `Invite friends [I]` · `Enter a code [C]` |
| Host, room open | `Play [Enter]` · code · `Invite friends [I]` |
| Guest | `Waiting for the host to start` · `Leave [Esc]` |

   Above it, four seat marks: a hat for a person (each hat a different **shape**, not only a colour), a small straw figure for a bot. In v1 a friend is a hat and a letter, never a Steam name.
4. **Invite.** A small card over the yard: the code, large; `Copy invitation`; `This code works on your home network`; the bots switch. The code folds after 8 s; I shows it again. Only now does the game open a port, so only now can Windows ask about the firewall.
5. **Enter a code.** One field. It takes a code, a pasted invitation, and later a Steam room number.
6. **Play.** Host only. Reveal, lake, first to two rounds. The next match takes the next map of `GROUP`, lake first.
7. **After the match.** The standings page stays (Guy's decision). `Another round` counts down 8 s; Leave always wins; `Skip one` waits in the yard for the next match. Nobody is pulled back after leaving.
8. **Esc** in the yard or in a room match: a small menu that never pauses. Resume, Settings, Leave the room. For the host it says that leaving closes the room for everyone.

Targets for a stranger, not measured: first throw within 40 s of the arch, code to yard within 30 s, Enter to moving within 15 s.

## 4. Steps

Order matters. Each step is one branch, green on its own.

### Step 0. Measure the host (half a day, one PC)

Works today, without new code: windowed, `--duel-bot 2 --duel-party --duel-friends 4`, log `Net.step_ms`, `Net.rest_ms` and frame time for three full matches on the lake and one in the library. This has the bodies, spells and drawing of a four-seat host, without the packets.

- Pass: 120 × mean step + 60 × mean draw under 800 ms per second, and 95 % of frames under 22 ms. On an ordinary laptop, on mains **and** on battery.
- Fail: profile first. If it still fails, use the fallback in section 2 for step B.
- Repeat at the end of step B with three guests. That is the number that counts.

### Step A. First slice: one machine, no network

| File | Change |
|---|---|
| `scripts/ordan/maps/academy_hub.gd` | Open the east arch at y 39.5: light, `hanging_sign`, `HubSpot.make(..., "use", "Play with friends", ...)`, action `friends`. NEW arrival `arch_friends` in `ARRIVALS` |
| `scripts/ordan/hub/academy_session.gd` | NEW `_enter_friends()` and `_return_from_friends()`, on the pattern of `_enter_league`; state `"friends"`; one pause-menu row |
| NEW `scripts/ordan/hub/friends_room.gd` | The scene. States `yard`, `match`, `result`, later `joining`. Owns the strip and the one live `DuelMatch`. Signal `departed` |
| NEW `scripts/ordan/hub/friends_strip.gd` | The strip, the seat marks and the invite card. Drawn with `HubFonts`, every string through `Loc.t` |
| `scripts/ordan/hub/hub_input.gd` | `_caster()` and `_duel_pad` also accept state `friends`; Enter / I / C and pad A / X / Y go to the scene, Esc and pad Start open its menu, while the book and the field are closed. Pad A, X and Y have no use in a duel today |
| `scripts/duel/duel_match.gd` | NEW option `yard`. Accepted only with `mode "bot"`, `foe "dummy"`, `party`, two seats, not networked (the same gate shape as `school_lab`). No bow wait, no replay object, no party pulses, no round end. Add `yard` and `hosted` to the refusal list in `_exam` and in `rival_lesson.gd` |
| NEW `scripts/duel/yard_rules.gd` | `extends open_arena.gd`, set as `m.open_rules`. `begin`, `tick` and `eliminated` replaced: no creatures, no score, no finish. After `yard.return_s` it calls `restore(slot, at, yaw)` for the dummy, and for the player if he goes down. The court is not rebuilt |
| NEW `scripts/duel/party_book.gd` | `static func symbols(all, seed, tier) -> Array`: Telekinesis first, the rest shuffled by seed, so `BotBrain.attack` always has it. Set on `cs.symbols` for training bots only when `opts.party_book` is true |
| `scripts/ordan/courtyard.gd` | Only if the yard needs a clear lane between the player and the dummy after `join` merges |

Play when alone starts `DuelMatch.start(self, {mode:"bot", foe:"bot", training:true, party:true, players:4, party_book:true, full_magic:true, bot_tier:2, arena:<next>, between_s:<duel.between_live_s>})`. The end uses `queue_view.show_standings`, with NEW lines for the countdown and `Skip one`.

**The yard must be a `DuelMatch`, not `SpellLab`.** `PartyThrow.eligible` needs `DuelMatch.current` and a party authority; in the lab a throw is only a push.

The DuelReplay object is attached today to every offline two-seat match, so the yard must refuse it explicitly. The replay in an ordinary two-seat duel is Guy's open question: do not touch it here.

**Done when:** from a fresh save, a player walks to the arch, throws the dummy, presses Enter, is thrown by a bot, and gets another round, without a page he did not ask for.

### Step B. The playing host, two processes on 127.0.0.1

**B1. Prerequisites**

- **H2 of the fun plan.** In "play", `LeagueServer` calls `_finish` in the same step that `m.phase` becomes `match_over`, so guests never see the last landing. Keep sending frames for `duel.last_landing_s` first. Without this, friends miss the joke.
- **Extract hooks from `league_server.gd`, no change in behaviour:** `_room_ready() -> bool` (today `line.entries.size() >= players`), `_seat_match() -> Array`, `_match_options(base) -> Dictionary`, `_cancel_reason(seat)`. The cup, league and co-op suites must pass unchanged.

**B2. `DuelMatch` option `hosted`**

Accepted only when networked, `party`, `local_slot 0`, and none of ranked, cup, co-op, teams, replica, dedicated. Then:

- 2 to 4 seats in a `GROUP` arena without `dedicated` or `replica`.
- `bots: Array[int]` lists the seats that `DuelBot.drive` controls. They go in `training_bots`, **never in `m.bot`**: `DuelCommands.apply` refuses every packet while `m.bot` is set. NEW `bot_at: Dictionary` (seat to bot), because `open_arena.restore` indexes `training_bots[slot - 1]`.
- `CastRecord` attaches as on a dedicated server, for every seat, since `LeagueServer._phase` needs it.
- No `DuelReplay`, for any seat count. No hitstop and no `Engine.time_scale` (a networked match already avoids both).
- `DuelWard.set_host_rtt_ms` compensates every remote seat, never seat 0. Today a playing host may compensate seat 1 only.
- The room passes `full_magic: true` (the academy's book, `docs/tech/friends_magic.md`). A hosted room with bots in its seats is refused there today (`Friends.accepts`, the `hosted` line): open it together with this room, and give the bots' casts the same rows.
- Ward stays usable to the end of the round (Guy's yes for friends' rooms). `DuelMatch.wards_seal()` is the one rule for it; make it say no for `hosted` and `party_book` too. `_bolt_window` uses `final_test_at_s` for the time left and must use the round's end here. Offline party practice gets the same rule, so practice teaches the real one.

**B3. NEW `scripts/duel/league/friends_host.gd`** (`extends LeagueServer`)

State: `members: Dictionary` id to `{ticket, seat, status, look, wand, skip}`. A member is not a seat. `LOCAL := 1`; bots are negative ids, as in `CupServer`.

| Function | Rule |
|---|---|
| `open_room(options)` | Same as `open_server` without the headless test. Sets `net.duel_room`, `duel_server`, and NEW `net.room_seats` (4), which `room_cap()` reads. Sets `net.my_name = "Wizard A"` so that a Steam name is never sent, and restores it on close |
| `_send(slot, data, reliable)` | Seat 0 emits NEW signal `local_packet(data)` instead of an rpc: `send_to` with id 1 is an error, and a negative id broadcasts. Bots are skipped |
| `_reserve(slot, …)` | False for bots and for the local seat |
| `_room_ready` | True only after the host's `start_match()` |
| `start_match()`, `set_bots(on)`, `remove(id)`, `close_room()` | **Local calls only.** No message on the wire maps to them |
| `_depart(seat)` | Before round 1 starts: drop that seat, continue if two seats are left (bots count), never cancel for all. Later: the seat is out, as today |
| `_check_ready` | Starts when every seat has loaded, or `friends.straggler_s` after the others. The 60 s barrier of `LeagueServer` stays as the last limit |
| `_finish` | Sends the standings once, then phase `result` with the countdown; members with `skip` stay in the yard |

The host's own window shows the `DuelMatch` of `FriendsHost` directly. There is no replica on the host.

**B4. NEW `scripts/duel/league/friends_guest.gd`** (`extends LeagueClient`)

- `open_client` overwrites `opts.password` with an environment variable. Extract `_password()` and return the code's password here.
- It lives beside the guest's yard. On `draft`, `friends_room` frees the yard, waits one frame and builds the replica. On the end, the yard comes back.
- `_fail` shows `Net.leave_reason` when there is one. Clear it before each join.

**B5. Messages.** Existing channel, existing match packets unchanged. New or extended:

| Op | From | Fields and limits |
|---|---|---|
| `room_in` | guest | `v:int`, `build:String` ≤ 40, `ticket:String` 0 or 32 hex, `look`, `wand` through the validators in use today |
| `room` | host | `v`, `phase` (`yard`, `reveal`, `match`, `result`), `joined` 1..8, `cap` 2..8, `seat` -1..7, `bots` 0..7, `arena` in `GROUP`, `next_ms` 0..30000 (time **left**, no clock), `ticket` (own only), `code` 6 (so that members can rejoin after it changes) |
| `room_do` | guest | `what` in `skip`, `back`, `loaded`; nothing else |

One `room_do` per member per 250 ms; extra ones are dropped, more than 20 in 10 s disconnects. An unknown key, wrong type or value outside the limits drops the packet. `room` goes only to the member it describes, on change and once a second during a countdown. The host decides everything; a guest sends only input and these three words.

**Version.** `Net.build_tag()` is protocol and edition only, so two different builds can meet and then fail on the map layout. NEW `scripts/net/build_id.gd` with a value written by `tools/portable_build.py`; `room_in.build` must match. Use the next free `DuelArenas.VERSION` at merge (`join` already took 8).

**Done when:** two processes on one machine play two matches in a row, with one guest, two bots and the host.

### Step C. Inviting on a home network

| File | Change |
|---|---|
| NEW `scripts/net/room_code.gd` | 5 random characters from `Crypto.generate_random_bytes` plus 1 check character; 31-letter alphabet without `0 O 1 I L`. `parse(text)` accepts lower case, spaces and dashes. `password(code)` and `beacon_key(code)`: two different SHA-256 derivations, 32 characters each |
| NEW `scripts/net/room_beacon.gd` | Finds the room. Guest sends UDP to 127.0.0.1, 255.255.255.255 and each local broadcast address, port 27645, every 0.5 s for 5 s: magic, version, 16-byte nonce, HMAC-SHA256. Host answers the sender with a status (`open`, `full`, `other version`), the game port and an HMAC over all of it and the nonce |
| `scripts/net/net.gd` | Wrong password: 5 per source per minute, then silence for a minute. In a friends' room the `duel_gallery` allow-list applies, so that old chat, voice, look and roster messages are refused. Game port: 27643, then up to 7 more |
| `scripts/ordan/hub/friends_strip.gd` | Invite card, code field, bots switch |

**Beacon limits.** A reply is never longer than the query. At most 10 replies per second per source and 40 in total. Constant-time compare. A wrong code gets silence. The right code always gets an honest status. The beacon stops when the room closes. The found address stays in memory and is never written, shown or put in an error.

**Copy invitation.** For networks that block broadcast. Copies one text line with the code, port and local address, encoded, only on a click. **The encoding is not protection**: whoever holds the text can read the address. So the field shows it masked, the card says `Send this only to friends`, and it never goes to a log.

**What the code protects against.** It stops a neighbour on the network from guessing his way in: 28.6 million codes (calc) at the limits above. It does not stop someone who records the network: from one recorded query he can find the code on his own machine. DTLS here encrypts and does not prove who the host is (`client_unsafe`). So this is for a trusted home network, as `phase6_server_he.md` already says. Never tell a player to forward a port.

**Remove a player.** Closes his connection, forgets his ticket and makes a **new code**. `kick()` bans by IP address, which would also lock out a brother behind the same router, so it is not used here.

**Coming back.** A guest who drops keeps his ticket and code in memory. `Back to the room` puts him in the yard and in the next match. In v1 he does not return to the running match.

**Late arrival.** Yard, then the next match. Later: takes a bot's seat at the next round. This needs `_guest_round` to accept a first round other than 1.

**The host was playing alone when a friend arrived:** a knock sound and a new hat, the match goes on, and `Another round` becomes the room's match.

**While a room is open the tree never pauses.** `Net` polls in `_physics_process`; a paused tree would drop every guest. Every place that sets `get_tree().paused` in `academy_session.gd` asks NEW `net.room_open()` first. Turn off yard slow motion for the same reason.

### Step D. Two real computers, then Steam

Section 7. The Steam probe starts beside step B, not after D: it decides whether friends in other homes can play at all.

Steam uses the same Invite button: `net.host_steam(false, password, false, "Ordan")`, then `net.invite_friends()`. Two paths must lead to the friends' yard with `duel_room` set: `join_requested`, which today calls `join_steam` directly, and `take_launch_lobby()`, which today nobody calls. `FriendsHost` and the messages do not change, because they only know peer ids.

### Later, in this order

A late friend takes a bot's seat at the next round; the courtyard joins `GROUP` once `party_spawns` is proven against the fountain, columns and furniture; five to eight seats; a shared yard.

## 5. When something fails

| What happens | What the room does | What the player reads |
|---|---|---|
| Wrong code, or no room found in 5 s | Back to the field, text kept | `No room found with this code`, and `Copy invitation` as the second way |
| Another build | Refused at the door | `Your friend has a different version of the game` |
| Room full | Refused | `The room is full` |
| A guest loads slowly | Others see whose seat is loading. 20 s after the rest are ready he is left behind, in the yard, and a bot takes the seat | `Waiting for Wizard C` |
| A guest leaves, loading or playing | The seat is out; the match goes on | a small mark on his seat |
| Map layout differs | One cancelled match, back to the yard, that guest is not seated again until he rejoins | `Match cancelled` and the version line |
| Nothing received for 3 s | Keep the picture, mark the connection | `Waiting for the host`, then `Connection lost` |
| Host leaves or crashes | Guests keep their own yard and strip. No migration to another host | `The host closed the room` |
| Host's laptop sleeps, or the window is dragged | Same as 3 s of silence | same |
| Ports busy | Eight tries, then the invite card says so; playing alone still works | `Could not open a room` |
| Windows firewall | Cannot be detected safely. If nobody joins 30 s after Invite, one line on the card | `Windows may be blocking the game on this network` |
| Host too slow (step + draw over budget for 5 s) | Line on the host's strip; bots stop first at the next match | `This computer is struggling. Try fewer bots` |

`host_enet` makes an RSA-2048 key in the calling frame. Make it on a `Thread` when the yard opens, so Invite does not freeze the picture.

## 6. Data and text

New keys in `data/tuning.json`, each with `doc` and `impl`:

| Key | Start value |
|---|---|
| `yard.return_s` | 2.0 |
| `friends.seats` | 4 |
| `friends.again_s` | 8 |
| `friends.straggler_s` | 20 |
| `friends.code_shown_s` | 8 |
| `duel.between_live_s` | 4 (NEW in H1 of the fun plan; share it) |
| `duel.last_landing_s` | 1.5, or what H2 settles on |

About 25 new lines in all 16 languages, through `i18n/catalog.json` and `test_loc`. Already there, reuse: Play again, Leave, Start, Waiting for friends, Connection lost, Server busy, Resume, Settings, Loading, Bot, Match cancelled, Back, Cancel, Last wizard standing. Missing today: Play with friends, Invite friends, Another round, The room is full, and the lines in sections 3 and 5. No Hebrew in the game.

## 7. Tests

New suites enter `tests/GATE.txt`, and `tests/GATE.min` rises with them.

| Suite | Proves |
|---|---|
| `test_friends_yard` | No replay object, no pulses, no bow; the dummy returns with the same court instance; the player returns; `throw` works; `yard` refused together with any other mode |
| `test_party_book` | Tiers 1 to 5 own Telekinesis with the book; without the option, the glyph list is the same as before |
| `test_friends_hub` | One new spot and one new menu row; enter and leave by key and by pad; arrival at the arch; every overlay fits in 16 languages |
| `test_friends_host` | Members against seats; bots not in `m.bot`; local seat gets packets by signal; start, bots, remove and close are not reachable from the wire; leaving while loading does not cancel; standings sent once |
| `test_room_messages` | Every field missing, wrong type, too long, out of range, NaN; the rate limit; a guest who sends `room` |
| `test_room_code` | Check character, look-alikes, spaces, two derivations differ, a wrong code never shows an address |
| `test_room_beacon` | Loopback find; silence on a wrong code; reply no longer than the query; rate limits; says `full` and `other version`; stops when closed |
| Existing, unchanged | `test_party_group`, `test_open_arena`, `test_library_friends`, `test_cup_room`, `test_match_queue`, `test_hub_league`, `test_ordan_hub`, `test_queue_view`, `test_duel_ward`, `test_party_throw`, `test_loc` |

**Ranked, cup, exams and campaign:** compare the `round_log` of one seeded match of each before and after steps A and B. They must be equal.

**Probes** (extend `tests/friends_probe.gd` and `tools/league_probe.py`):

- Two and four processes on 127.0.0.1, three matches in a row.
- A guest killed while loading, in round 2, and on the result page.
- The host stopped for 5 s and for 60 s, and killed.
- 80 ms and 2 % loss, with the `NET_LAG` and `NET_LOSS` settings that exist.
- Both logs scanned for any IPv4 or IPv6 address and for the code. One hit fails the run.

## 8. What needs two real computers

One machine cannot show these, and a green run does not claim them:

1. Broadcast through a real router, by cable and by Wi-Fi.
2. The Windows firewall question: does it appear behind a full-screen game, and what happens on a "Public" network.
3. How it feels for the guest: a throw at 5 to 40 ms, the Ward, the last landing.
4. The host's frame with real guests, on a laptop on battery.
5. The host's laptop asleep and awake again.
6. **Steam:** two accounts in two homes, by relay. Include one slow court build and one 20 s pause.
7. Two strangers who were told nothing. Pass: one of them throws the other **on purpose** within ten minutes.

## 9. Found on the way, not part of this work

- **A human in a cup match against a bot probably cannot move or cast.** `CupServer` puts the bot in `m.bot`, and `DuelCommands.apply` refuses every packet while `m.bot` is set. From reading only; play one to check.
- **The server modes of `tools/playtest_win/Ordan_Duel.cmd` probably close at once.** They pass the launcher's process id, and `LeagueServer` quits when `OS.is_process_running(id)` is false. In Godot 4.7.2 that call is false for any process that is not the game's own child, on Windows and on Linux (read in `os_windows.cpp` and `os_unix.cpp`). Check on Windows.

## 10. Left out

Internet play before Steam, port forwarding and UPnP, moving the room to another host, a helper process (fallback only), a shared yard, returning into a running match, spectators, voice and chat, map votes, room names, teams and co-op from this arch, a public room list, any replay or killcam, magic items.
