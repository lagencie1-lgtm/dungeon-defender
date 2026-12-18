"""Core loop simulation: how often a run gives the player something that matters (run 1 to run 60).

Mirrors the drop tables in src/server/ItemService.luau, src/shared/Items.luau and src/shared/Loot.luau (named
Legendaries, boss weapon awakening, bad-luck protection). Started from the core-loop blind test's sim.py (2026-12-10).

A run is "meaningful" when at least one of these happens:
  - an item beats what is worn in its slot (the +level moves to the new item, so the raw item compares)
  - a named Legendary drops that is not in the collection book yet
  - a copy of a boss weapon or a named Legendary arrives while the one you have can still awaken (3 steps), or at a
    higher item level than yours (the copy merges in and lifts its stats)
Bad-luck protection: after BADLUCK_RUNS won runs in a row without an upgrade, the Victory Chest is an upgrade.

Run: python scripts/core_loop_sim.py          (prints the per-run table and the check)
Check (the climb ladder, runs 1..60): at least 1 meaningful drop per run on average over every 5 runs in a row, and
no player ever goes more than BADLUCK_RUNS runs in a row without one.
"""
import random
import statistics as st
import sys

R = [(1, 1, 60), (1.25, 2, 25), (1.55, 2, 10), (1.9, 3, 4), (2.4, 3, 0.9), (3, 4, 0.1)]
STATS = {'Power': (4, .6), 'Command': (4, .6), 'Engineering': (2.5, .35), 'Crit': (2, .15), 'GoldFind': (5, .5)}
W = {'Power': 1, 'Command': 1, 'Engineering': 1.5, 'Crit': 3, 'GoldFind': .5}
SLOTW = {'Weapon': 40, 'Helmet': 15, 'Armor': 15, 'Boots': 15, 'Trinket': 15}
MAIN = {'Weapon': 'Power', 'Helmet': 'Command', 'Armor': 'Engineering', 'Boots': 'Crit', 'Trinket': 'GoldFind'}
DL = {'Normal': 3, 'Hard': 9, 'Insane': 16}
LUCK = {'Normal': 1, 'Hard': 1.8, 'Insane': 3.2}
DROPS = {'Normal': 1, 'Hard': 1.2, 'Insane': 1.5}
FILL = {'Normal': 2, 'Hard': 3, 'Insane': 4, 'Mythic': 4}
MAPL = {'Forest': 0, 'Magma': 6, 'Caves': 10, 'Storm': 14, 'Crypt': 18}
BOSS = {'Forest': 'GoblinKing', 'Magma': 'MoltenGolem', 'Caves': 'ShadowQueen', 'Storm': 'StormRoc',
        'Crypt': 'BoneKing'}
MYTHIC_LEVEL, MYTHIC_LUCK = 8, 0.5

# --- the new numbers (keep in step with src/shared/Loot.luau) ---
BADLUCK_RUNS = 2  # Loot.BadLuckRuns
SMART_CHEST = 0.5  # Loot.SmartChest
NAMED_CHANCE = {'Normal': 0.5, 'Hard': 0.5, 'Insane': 0.5, 'Mythic': 0.5}  # Loot.NamedChance
NAMED_SURE = 3  # Loot.NamedSureBy: the named item drops by this win on its map and difficulty at the latest
NAMED_MULT = 1.1  # Loot.NamedStatMult
AWAKEN_STEPS = 3
# the slot of each named Legendary (Loot.Named)
NAMED_SLOT = {('Forest', 'Normal'): 'Boots', ('Forest', 'Hard'): 'Trinket', ('Forest', 'Insane'): 'Weapon',
              ('Magma', 'Normal'): 'Boots', ('Magma', 'Hard'): 'Armor', ('Magma', 'Insane'): 'Weapon',
              ('Caves', 'Normal'): 'Helmet', ('Caves', 'Hard'): 'Armor', ('Caves', 'Insane'): 'Weapon',
              ('Storm', 'Normal'): 'Helmet', ('Storm', 'Hard'): 'Trinket', ('Storm', 'Insane'): 'Weapon',
              ('Crypt', 'Normal'): 'Boots', ('Crypt', 'Hard'): 'Helmet', ('Crypt', 'Insane'): 'Weapon'}
METER, BOSS_LUCK = 8, 0.08  # Config.BossRewards (unchanged)

WAVES = [(1, 8, 0, 0, 1), (2, 14, 0, 0, 0), (3, 16, 0, 1, 0), (4, 15, 2, 0, 0), (5, 24, 0, 0, 0), (6, 20, 4, 1, 0),
         (7, 32, 3, 0, 0), (8, 20, 8, 0, 0), (9, 40, 6, 2, 0), (10, 10, 5, 0, 0)]
SLOTS = list(SLOTW)


def wpick(d):
    t = sum(d.values()); r = random.random() * t
    for k, v in d.items():
        r -= v
        if r <= 0:
            return k
    return k


def value(stats, lvl, mult):
    return sum((STATS[s][0] + lvl * STATS[s][1]) * mult * W[s] for s in stats)


def roll(lvl, luck, minr=1, slot=None):
    slot = slot or wpick(SLOTW)
    ws = {i: (R[i][2] * luck if i >= 2 else R[i][2]) for i in range(6) if i >= minr - 1}
    ri = wpick(ws); mult, n, _ = R[ri]
    others = [s for s in STATS if s != MAIN[slot]]; random.shuffle(others)
    ch = [MAIN[slot]] + others[:n - 1]
    m = sum((STATS[s][0] + lvl * STATS[s][1]) * mult * random.uniform(.8, 1.2) * W[s] for s in ch)
    return slot, m


def named_item(slot, lvl):
    # a Legendary with the slot's main stat + two fixed others, rolled a bit higher (NAMED_MULT). Its effect is
    # not counted in the number: the number alone must not make it a must-have.
    others = [s for s in STATS if s != MAIN[slot]][:2]
    return slot, value([MAIN[slot]] + others, lvl, 2.4 * NAMED_MULT * random.uniform(.95, 1.1))


def run(state, mp, df, tier, day_first):
    key_df = 'Mythic' if tier else df
    bonus = DL[df] + MAPL[mp] + tier * MYTHIC_LEVEL
    luck = LUCK[df] + tier * MYTHIC_LUCK
    got, events = [], 0
    for w, g, b, l, s in WAVES:
        lv = max(1, w * 2 + bonus)
        for c, n in ((0.018, g), (0.09, b), (0.6, l), (0.25, s)):
            for _ in range(n):
                if random.random() < c * DROPS[df]:
                    got.append(roll(lv, luck))
    lvl = 22 + bonus
    gear = state.setdefault('gear', {s: 0 for s in SLOTW})
    # Victory Chest, with bad-luck protection
    # smart chest: SMART_CHEST of the time the chest picks your weakest slot for this level (Loot.SmartChest)
    weakest = min(SLOTS, key=lambda s: gear[s] / max(1, value([MAIN[s]], lvl, 1)))
    chest = roll(lvl, luck * 2, 3, weakest if random.random() < SMART_CHEST else None)
    if state.get('dry', 0) >= BADLUCK_RUNS:
        best = max((roll(lvl, luck * 2, 3, weakest) for _ in range(40)), key=lambda x: x[1])
        if best[1] < gear[weakest] * 1.03:  # Loot.BadLuckMargin: a real upgrade, not +0.01%
            best = (weakest, gear[weakest] * 1.05)
        chest = best
    got.append(chest)
    if day_first:
        got.append(roll(lvl, 2, 3))
    # named Legendary of this map + difficulty (Mythic: any of the map's three, at Mythic level)
    hunt = state.setdefault('hunt', {}); book = state.setdefault('book', set()); awake = state.setdefault('awake', {}); best_lvl = state.setdefault('lvl', {})
    hk = (mp, key_df)
    hunt[hk] = hunt.get(hk, 0) + 1
    if random.random() < NAMED_CHANCE[key_df] or hunt[hk] >= NAMED_SURE:
        hunt[hk] = 0
        pick = df if not tier else random.choice(['Normal', 'Hard', 'Insane'])
        nid = (mp, pick)
        slot = NAMED_SLOT[nid]
        if nid not in book:
            book.add(nid); events += 1
        elif awake.get(nid, 0) < AWAKEN_STEPS or lvl > best_lvl.get(nid, 0):
            # a copy merges into the one you have: one awakening step, and its stats rise to the copy's level
            awake[nid] = min(AWAKEN_STEPS, awake.get(nid, 0) + 1); events += 1
        best_lvl[nid] = max(best_lvl.get(nid, 0), lvl)
        got.append(named_item(slot, lvl))
    # boss weapon: first win, meter, luck; a copy awakens it (3 steps)
    boss = state.setdefault('boss', {})
    b = BOSS[mp]
    copies = 0
    if b not in boss:
        boss[b] = 0; copies = 1
    else:
        boss[b] += FILL[key_df]
        if boss[b] >= METER:
            boss[b] -= METER; copies += 1
        if random.random() < BOSS_LUCK:
            copies += 1
    for _ in range(copies):
        got.append(('Weapon', value(['Power', 'Command', 'Crit'], lvl, 2.4 * 1.02)))
        if state.get('owned_' + b):
            if awake.get(b, 0) < AWAKEN_STEPS or lvl > best_lvl.get(b, 0):
                awake[b] = min(AWAKEN_STEPS, awake.get(b, 0) + 1); events += 1
        state['owned_' + b] = True
        best_lvl[b] = max(best_lvl.get(b, 0), lvl)
    up = 0
    for slot, m in got:
        if m > gear[slot] * 1.0001:
            gear[slot] = m; up += 1
    events += up
    state['dry'] = 0 if up else state.get('dry', 0) + 1
    return events, up


def ladder(steps, trials=500, runs_per_day=4):
    out = []
    for _ in range(trials):
        state, rows = {}, []
        for i, (mp, df, tier) in enumerate(steps):
            rows.append(run(state, mp, df, tier, i % runs_per_day == 0))
        out.append(rows)
    return out


def worst_streak(rows):
    best = cur = 0
    for ev, _ in rows:
        cur = 0 if ev else cur + 1
        best = max(best, cur)
    return best


def summarize(out, steps, label, check=True):
    print('\n==', label)
    means, ps = [], []
    for j in range(len(steps)):
        ev = [o[j][0] for o in out]
        ps.append(sum(e > 0 for e in ev) / len(ev)); means.append(st.mean(ev))
    ok = True
    for j, (mp, df, tier) in enumerate(steps):
        window = means[max(0, j - 4):j + 1]
        roll5 = sum(window) / len(window)
        flag = '' if roll5 >= 1 else '  <-- below'
        ok = ok and not flag
        print(f"run {j + 1:3d} {mp:6s} {('Mythic ' + str(tier)) if tier else df:9s} P(meaningful)={ps[j]:.2f}"
              f" mean={means[j]:.2f} last-5-runs mean={roll5:.2f}{flag}")
    streak = max(worst_streak(o) for o in out)
    print(f"runs 1-{len(steps)}: mean {st.mean(means):.2f} meaningful drops per run, worst single run {min(means):.2f}, "
          f"P(at least one) {st.mean(ps):.2f}, longest run of empty runs {streak}")
    return ok and streak <= BADLUCK_RUNS


if __name__ == '__main__':
    random.seed(1)
    maps = ('Forest', 'Magma', 'Caves', 'Storm', 'Crypt')
    climb = [(m, d, 0) for d in ('Normal', 'Hard', 'Insane') for m in maps for _ in range(4)]
    for t in range(1, 4):
        climb += [(m, 'Insane', t) for m in maps]
    ok = summarize(ladder(climb), climb, 'Climb: 4 runs per map and difficulty on all 5 maps, then Mythic 1-3 (75 runs)')
    stay = [('Forest', 'Normal', 0)] * 30
    summarize(ladder(stay), stay, 'Stays on Forest Normal (30 runs, for comparison: not part of the check)')
    print('\nCHECK', 'PASS' if ok else 'FAIL')
    sys.exit(0 if ok else 1)
