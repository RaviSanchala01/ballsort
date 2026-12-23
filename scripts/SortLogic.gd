extends RefCounted
## Pure puzzle rules: no nodes, no drawing, so the self-test can check them headless.
##
## A state is an Array of strings. Each string is an Array of colour ids (ints),
## index 0 = bottom bead, last index = top bead. A move carries ONE bead from the
## top of one string to the top of another.

const CAPACITY := 4


## Solved board: `colours` full strings (one colour each) plus one empty string.
static func make_solved(colours: int) -> Array:
	var state := []
	for c in colours:
		var s := []
		for i in CAPACITY:
			s.append(c)
		state.append(s)
	state.append([])
	return state


static func copy(state: Array) -> Array:
	var out := []
	for s in state:
		out.append(s.duplicate())
	return out


static func can_move(state: Array, from: int, to: int) -> bool:
	if from == to:
		return false
	if from < 0 or to < 0 or from >= state.size() or to >= state.size():
		return false
	var src: Array = state[from]
	var dst: Array = state[to]
	if src.is_empty() or dst.size() >= CAPACITY:
		return false
	return dst.is_empty() or dst.back() == src.back()


static func move(state: Array, from: int, to: int) -> bool:
	if not can_move(state, from, to):
		return false
	state[to].append(state[from].pop_back())
	return true


static func is_solved(state: Array) -> bool:
	var seen := {}
	for s in state:
		if s.is_empty():
			continue
		if s.size() != CAPACITY:
			return false
		var colour = s[0]
		for bead in s:
			if bead != colour:
				return false
		if seen.has(colour):
			return false
		seen[colour] = true
	return true


## True when the move `from -> to` can be undone by a legal move `to -> from`.
## After the top bead leaves `from`, that string must be empty or show the same colour.
static func _reversible(state: Array, from: int, to: int) -> bool:
	var src: Array = state[from]
	if src.size() == 1:
		return true
	return src[src.size() - 2] == src.back()


## Builds a level by random moves from the solved board. Only reversible moves are used,
## so reversing the sequence always solves the board.
## Returns {"state": Array, "moves": int, "solution": Array of [from, to]}.
static func scramble(colours: int, wanted_moves: int, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state := make_solved(colours)
	var applied := []
	var tries := 0
	while (applied.size() < wanted_moves or is_solved(state)) and tries < wanted_moves * 400:
		tries += 1
		var from := rng.randi_range(0, state.size() - 1)
		var to := rng.randi_range(0, state.size() - 1)
		if can_move(state, from, to) and _reversible(state, from, to):
			move(state, from, to)
			if is_solved(state):
				# This step would finish the level early: take it back and try another.
				move(state, to, from)
			else:
				applied.append([from, to])
	var solution := []
	for i in range(applied.size() - 1, -1, -1):
		solution.append([applied[i][1], applied[i][0]])
	return {"state": state, "moves": applied.size(), "solution": solution}


## Breadth-first search for the fewest moves to solve. Returns -1 if none is found
## within `node_limit` distinct boards (use only for small levels).
static func solve_min_moves(start: Array, node_limit: int) -> int:
	if is_solved(start):
		return 0
	var frontier := [start]
	var seen := {str(start): true}
	var depth := 0
	while not frontier.is_empty() and seen.size() < node_limit:
		depth += 1
		var next := []
		for st in frontier:
			for from in st.size():
				for to in st.size():
					if not can_move(st, from, to):
						continue
					var ns := copy(st)
					move(ns, from, to)
					var key := str(ns)
					if seen.has(key):
						continue
					if is_solved(ns):
						return depth
					seen[key] = true
					next.append(ns)
		frontier = next
	return -1
