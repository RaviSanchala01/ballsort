extends RefCounted
## Pure puzzle rules: no nodes, no drawing, so the self-test can check them headless.
##
## A state is an Array of cords. Each cord is an Array of colour ids (ints),
## index 0 = bottom bead, last index = top bead. A move carries ONE bead from the
## top of one cord to the top of another.
##
## Levels are DEALT AT RANDOM and then checked with a solver. They are not built by
## playing moves backwards from a solved board: the placing rule (a bead may only land
## on an empty cord or on its own colour) means any board reached that way keeps every
## cord single-coloured, which produced levels that were already almost finished.

const CAPACITY := 4


## Solved board: `colours` full cords (one colour each) plus `empty_tubes` empty ones.
static func make_solved(colours: int, empty_tubes: int = 1) -> Array:
	var state := []
	for c in colours:
		var s := []
		for i in CAPACITY:
			s.append(c)
		state.append(s)
	for e in empty_tubes:
		state.append([])
	return state


static func copy(state: Array) -> Array:
	var out := []
	for cord in state:
		out.append(cord.duplicate())
	return out


## A bead may move onto an empty cord, or onto a bead of its own colour, if there is room.
static func can_move(state: Array, from: int, to: int) -> bool:
	if from == to or from < 0 or to < 0 or from >= state.size() or to >= state.size():
		return false
	var src: Array = state[from]
	var dst: Array = state[to]
	if src.is_empty() or dst.size() >= CAPACITY:
		return false
	return dst.is_empty() or dst[dst.size() - 1] == src[src.size() - 1]


static func move(state: Array, from: int, to: int) -> bool:
	if not can_move(state, from, to):
		return false
	state[to].append(state[from].pop_back())
	return true


## Solved when every cord is empty or holds CAPACITY beads of one colour.
static func is_solved(state: Array) -> bool:
	for cord in state:
		if cord.is_empty():
			continue
		if cord.size() != CAPACITY:
			return false
		for c in cord:
			if c != cord[0]:
				return false
	return true


# --- Dealing ------------------------------------------------------------------

## Shuffles every bead and deals them into `colours` full cords, plus empty ones.
## The result is a genuinely mixed board, which is what makes the puzzle a puzzle.
static func deal(colours: int, empty_tubes: int, rng: RandomNumberGenerator) -> Array:
	var beads := []
	for c in colours:
		for i in CAPACITY:
			beads.append(c)
	for i in range(beads.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = beads[i]
		beads[i] = beads[j]
		beads[j] = swap
	var state := []
	for c in colours:
		state.append(beads.slice(c * CAPACITY, (c + 1) * CAPACITY))
	for e in empty_tubes:
		state.append([])
	return state


## How mixed a board is: the number of runs of equal colour, counted over all cords.
## A solved board scores one per used cord, so a higher number means more work to do.
static func mixedness(state: Array) -> int:
	var runs := 0
	for cord in state:
		for i in cord.size():
			if i == 0 or cord[i] != cord[i - 1]:
				runs += 1
	return runs


## True when a deal is too close to finished to be worth playing.
static func too_easy(state: Array, colours: int) -> bool:
	for cord in state:
		if cord.size() == CAPACITY:
			var uniform := true
			for c in cord:
				if c != cord[0]:
					uniform = false
					break
			if uniform:
				return true
	# A proper deal breaks the colours into plenty of separate runs.
	return mixedness(state) < colours * 2 + 2


# --- Solving ------------------------------------------------------------------

## Cord order does not matter, so sorting the cords lets the search spot boards it
## has already tried in a different arrangement.
static func _key(state: Array) -> String:
	var parts := PackedStringArray()
	for cord in state:
		var s := ""
		for c in cord:
			s += char(48 + int(c))
		parts.append(s)
	parts.sort()
	return "|".join(parts)


## Legal moves, best first: finishing a cord, then stacking on the same colour,
## then using an empty cord.
static func _ordered_moves(state: Array) -> Array:
	var scored := []
	for from in state.size():
		var src: Array = state[from]
		if src.is_empty():
			continue
		var colour: int = src[src.size() - 1]
		# A cord holding only one colour gains nothing by shedding a bead onto an
		# empty cord, so those moves are left out entirely.
		var src_uniform := true
		for c in src:
			if c != colour:
				src_uniform = false
				break
		for to in state.size():
			if not can_move(state, from, to):
				continue
			var dst: Array = state[to]
			if dst.is_empty() and src_uniform:
				continue
			var score := 0
			if not dst.is_empty():
				score = 2
				if dst.size() == CAPACITY - 1:
					score = 3          # this move completes the cord
			scored.append([score, from, to])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for item in scored:
		out.append([item[1], item[2]])
	return out


## Depth-first search for a solution. Returns the moves as [[from, to], ...],
## or an empty array if none was found inside the budget.
static func solve(state: Array, node_limit: int = 60000, depth_limit: int = 220) -> Array:
	var path := []
	var visited := {_key(state): true}
	var budget := [node_limit]
	if _search(copy(state), visited, path, budget, depth_limit):
		return path
	return []


static func _search(state: Array, visited: Dictionary, path: Array, budget: Array, depth_limit: int) -> bool:
	if is_solved(state):
		return true
	if path.size() >= depth_limit:
		return false
	budget[0] -= 1
	if budget[0] <= 0:
		return false
	for m in _ordered_moves(state):
		var next := copy(state)
		move(next, m[0], m[1])
		var k := _key(next)
		if visited.has(k):
			continue
		visited[k] = true
		path.append(m)
		if _search(next, visited, path, budget, depth_limit):
			return true
		path.remove_at(path.size() - 1)
	return false


# --- Level generation ---------------------------------------------------------

## Builds a level: deals at random until a deal is mixed enough AND solvable.
## The same `seed_value` always gives the same level.
## Returns {"state": Array, "moves": int (par), "solution": Array of [from, to]}.
static func generate(colours: int, empty_tubes: int, seed_value: int, attempts: int = 40) -> Dictionary:
	var fallback := {}
	for a in attempts:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + a * 7919
		var state := deal(colours, empty_tubes, rng)
		if too_easy(state, colours):
			continue
		var solution := solve(state)
		if solution.is_empty():
			continue
		var built := {"state": state, "moves": solution.size(), "solution": solution}
		# Prefer a level that takes a decent number of moves.
		if solution.size() >= colours * 4:
			return built
		if fallback.is_empty():
			fallback = built
	if not fallback.is_empty():
		return fallback
	# Nothing solvable turned up: fall back to a solved board with one bead moved,
	# so the game always has something playable rather than an impossible level.
	var safe := make_solved(colours, empty_tubes)
	move(safe, 0, safe.size() - 1)
	return {"state": safe, "moves": 1, "solution": [[safe.size() - 1, 0]]}


## Breadth-first search for the fewest moves to solve. Returns -1 if none is found
## within `node_limit` distinct boards (use only for small levels, in tests).
static func solve_min_moves(start: Array, node_limit: int) -> int:
	var queue := [[copy(start), 0]]
	var seen := {_key(start): true}
	var examined := 0
	while not queue.is_empty() and examined < node_limit:
		var item = queue.pop_front()
		var state: Array = item[0]
		var depth: int = item[1]
		examined += 1
		if is_solved(state):
			return depth
		for from in state.size():
			for to in state.size():
				if not can_move(state, from, to):
					continue
				var next := copy(state)
				move(next, from, to)
				var k := _key(next)
				if seen.has(k):
					continue
				seen[k] = true
				queue.append([next, depth + 1])
	return -1
