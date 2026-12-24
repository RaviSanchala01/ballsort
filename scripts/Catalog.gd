extends RefCounted
## Static game data: bead skins (cords & caps), boosters, background themes and the
## shop products. Prices are placeholders until Ravi confirms them (see the Project notes).

## Ten colours per skin: one for each bead colour the hardest level uses.
const SKINS := {
	"classic": {"name": "Classic Crystal", "price": 0, "currency": "coins", "palette": [
		"#e8eef5", "#ffd93d", "#4fbf6a", "#ff9f43", "#ff5b5b",
		"#4d96ff", "#9b6bff", "#ff7ac6", "#2ec4b6", "#a0673a"]},
	"sweet_candy": {"name": "Sweet Candy", "price": 1500, "currency": "coins", "palette": [
		"#ffb3c7", "#fff07a", "#8ee3a1", "#ffc27a", "#ff7a9a",
		"#8ec5ff", "#c9a3ff", "#ffd6f0", "#9ff0e0", "#d9b48f"]},
	"neon_cyber": {"name": "Neon Cyber", "price": 80, "currency": "gems", "palette": [
		"#c8fbff", "#fff44f", "#39ff88", "#ff8c2b", "#ff2e6e",
		"#2b8cff", "#b04bff", "#ff6ad5", "#00f0ff", "#7dff5a"]},
	"galaxy_glow": {"name": "Galaxy Glow", "price": 800, "currency": "coins", "palette": [
		"#1b2a6b", "#5b2d90", "#0e7c86", "#c4348a", "#f4b400",
		"#2e86de", "#7c3aed", "#e0457b", "#20c997", "#f8f9fa"]},
	"natural_jade": {"name": "Natural Jade", "price": 120, "currency": "gems", "palette": [
		"#2e8b57", "#8fbc8f", "#c9d6a3", "#6b8e23", "#e0c58f",
		"#a7d7c5", "#3d6f5a", "#d9a441", "#5f9ea0", "#f2efe6"]},
	"fruit_splash": {"name": "Fruit Splash", "price": 2000, "currency": "coins", "palette": [
		"#ff6b6b", "#ffd166", "#06d6a0", "#118ab2", "#ef476f",
		"#ffa552", "#9b5de5", "#f9f871", "#00bbf9", "#ff8fab"]},
	"steampunk_brass": {"name": "Steampunk Brass", "price": 100, "currency": "gems", "palette": [
		"#b08d57", "#8b5a2b", "#d4a64a", "#5c4033", "#c0c0c0",
		"#a0522d", "#6f7d8c", "#e6c27a", "#3e2f1c", "#9c7b4f"]},
}

## Booster prices in coins, and how many a single purchase gives.
const BOOSTERS := {
	"undo": {"name": "UNDO", "price": 50, "pack": 1},
	"extra_rope": {"name": "EXTRA ROPE", "price": 80, "pack": 1},
	"freeze": {"name": "FREEZE", "price": 60, "pack": 1},
	"shuffle": {"name": "SHUFFLE", "price": 70, "pack": 1},
}

const THEMES := {
	"wood": {"name": "Warm Wood", "price": 0, "colour": "#f3e3c9"},
	"mint": {"name": "Mint Garden", "price": 300, "colour": "#dff3ea"},
	"sky": {"name": "Soft Sky", "price": 300, "colour": "#dbeeff"},
}

## Shop products. Real Play Billing comes later; for now a purchase is simulated.
const PRODUCTS := {
	"remove_ads": {"name": "Remove all ads", "label": "2.99", "gems": 0, "coins": 0, "removes_ads": true},
	"starter_pack": {"name": "Starter pack: 500 coins + 3 of each booster", "label": "1.99",
		"gems": 20, "coins": 500, "removes_ads": false},
}

## Seven-day login calendar rewards (coins). Live Ops can replace these with `login.rewards`.
const LOGIN_REWARDS := [50, 60, 80, 100, 120, 150, 300]


static func palette(skin_id: String) -> Array:
	var raw: Array = SKINS.get(skin_id, SKINS["classic"]).palette
	var out := []
	for hex in raw:
		out.append(Color(hex))
	return out


static func theme_colour(theme_id: String) -> Color:
	return Color(THEMES.get(theme_id, THEMES["wood"]).colour)
