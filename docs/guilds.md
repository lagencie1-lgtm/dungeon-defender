# Guilds (2026-12-16)

Why: the core-loop test scored social pull 3/10 and first-month depth 4/10. Guilds give friends a reason to play
together and a goal that grows over the week.

## What the player sees
- **Guild button** in the side menu (shield icon), and the **guild board** in the Outpost, left of the Beacon Tower
  (the trophy board's twin). The board lists this week's top 5 guilds; walking up and pressing its prompt opens the
  Guild screen.
- **Not in a guild:** a list of guilds to join (guilds playing on this server first, then this week's busiest, then
  the newest), a box for a friend's 6-letter guild code, and **Make a guild**.
- **Make a guild:** the name is three words picked with arrows ("Brave Wolves of Emberfall", about 9,200 names),
  plus an emblem and a colour for the crest. No typing: safe for kids, nothing to filter, works on a controller.
  Costs 500 gold (earned only) and needs 1 map win. Joining is free and has no win requirement.
- **In a guild**, three tabs:
  - **Goal:** guild points this week, a bar with 5 steps and the next step always written out. Each step is a chest
    every member opens for themself once they have earned 50 guild points this week (stops join-and-grab).
    Steps reached last week stay open in a "Last week" view: a reset never takes a reward away.
  - **Quests:** 3 weekly guild quests (the same for every guild, new each Monday). A done quest pays gold to you and
    puts its points into the guild's goal.
  - **Members:** name, online dot, points this week. The leader can pass the lead or remove a member (two presses).
    The guild code is shown for friends. Leave (two presses). When the leader leaves, the longest member leads;
    when the last member leaves, the guild and its name are freed.

## Numbers (Config.Guild)
| What | Value |
|---|---|
| Members | 20 max |
| Points from play, per player | wave 1, win 5, Hard/Insane win +5, boss 10 |
| Guildmate on the same server | points x1.5 (told on join, shown on the Goal tab) |
| Guild quests | 3 a week, 100-180 points and 500-900 gold each |
| Steps | 400 / 1,500 / 4,000 / 9,000 / 16,000 points |
| Step rewards | 600g+10 gems / 1,200g+20 gems+1 scroll / 2,500g+30 gems+2 scrolls / 4,000g+50 gems+3 scrolls / 6,000g+80 gems+5 scrolls |
| Open a step | 50 own points this week |
| Make a guild | 500 gold, 1 map win |

Rough pace: a won 20-wave run with its boss is about 35 points for each player (x1.5 with a guildmate). A guild of 5 casual
players reaches step 2-3 in a week; 15-20 active players reach step 5. All gems from steps together: 190 a week at
most, about 3 days of daily quests and bonus chests. Nothing here is sold: no Robux, no gem price, no paid boost.

## How it is saved
DataStore `Guilds_v1` (shared by every server and the Trading Plaza): `g_<code>` the guild, `n_<name>` name taken,
`m_<user>` which guild a player is in. Ordered stores `GuildWeek_<week>` and `GuildNew_v1` feed the board and the
join list. Each server adds points locally and writes them once a minute with UpdateAsync (which also reads what
other servers added). The player's save keeps only `profile.Guild` = this week's guild quests and opened steps.
In Studio everything stays in memory (tests never make real guilds).

## Checks
- `bash scripts/autotest.sh`: step "guilds" (make, gold cost once, points from waves, flush, step 1 once, step 2
  locked, guild quest claim, screen opens on the device, leave frees the guild).
- `test/hublayout`: the guild board can be seen from the spawn (15 sight points, at most 1 hidden).
- Still needs the PC: phone and controller pass of the Guild screen, and a two-player test on the live game
  (join by code across servers, the x1.5 bonus, a removed member finding out in another server).
