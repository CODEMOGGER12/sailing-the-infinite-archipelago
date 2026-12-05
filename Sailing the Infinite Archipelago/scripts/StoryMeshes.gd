class_name StoryMeshes
extends RefCounted
## Low-poly meshes for the letter's voyage (see Story): the orchard's blossom
## trees, the two people on the quays, the broken pier, the rower's boat, things
## that drift up to the hull, and the seedling in its pot on deck.
##
## Built from ProceduralMeshBuilder's helpers in the same faceted, vertex-coloured
## style, so they take the shared ToonLand material. The island props (blossom,
## keeper, wren, pier_ruin) go through ProceduralMeshBuilder.prop_mesh().

const BLOSSOM_TOP := Color("f7cfd2")
const BLOSSOM_SIDE := Color("e3a0ab")
const SKIN := Color("e3b18c")
const KEEPER_COAT := Color("44516a")
const KEEPER_CAP := Color("2f3647")
const WREN_JUMPER := Color("b65a3a")
const WREN_HAIR := Color("6e3a24")
const TROUSERS := Color("5a4a3e")
const BOOTS := Color("3a2a22")
const ROWER_COAT := Color("6b7a52")
const ROWBOAT_HULL := Color("7f5b3d")
const ROWBOAT_TRIM := Color("caa36c")
const FLOAT_GLASS := Color("74bfa4")
const FLOAT_GLASS_DARK := Color("4f9a83")
const ROPE := Color("a88a5e")
const POD := Color("8c6a43")
const POD_DARK := Color("6d5034")
const TAG := Color("f1e4c8")
const POT := Color("b9603f")
const POT_DARK := Color("94492f")
const SOIL := Color("5a3f2c")
const STEM := Color("6f9a4c")
const LEAF := Color("8dbb5c")
const PETAL := Color("ee7b5e")
const PETAL_LIGHT := Color("f6a78c")
const HEART := Color("f3c45a")

## Length of the broken pier, from the shore out over the water (-Z).
const PIER_LENGTH := 22.0
## Seedling growth stages: 0 a sprout, up to BLOOM, in flower.
const BLOOM := 3



## An orchard tree: a short, forked trunk under a wide, low canopy in blossom.
static func build_blossom_tree_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	ProceduralMeshBuilder._prism(st, Vector3(0.0, -0.3, 0.0), Vector3(0.1, 1.4, 0.0), 0.2, 0.13, 6, ProceduralMeshBuilder.BARK)
	ProceduralMeshBuilder._prism(st, Vector3(0.08, 1.1, 0.0), Vector3(-0.7, 1.9, 0.25), 0.1, 0.06, 5, ProceduralMeshBuilder.BARK)
	ProceduralMeshBuilder._prism(st, Vector3(0.08, 1.2, 0.0), Vector3(0.75, 2.0, -0.3), 0.1, 0.06, 5, ProceduralMeshBuilder.BARK)
	ProceduralMeshBuilder._blob(st, Vector3(0.0, 2.3, 0.0), Vector3(1.7, 0.95, 1.6), BLOSSOM_TOP, BLOSSOM_SIDE, 5)
	ProceduralMeshBuilder._blob(st, Vector3(-0.85, 2.05, 0.4), Vector3(0.95, 0.7, 0.9), BLOSSOM_TOP, BLOSSOM_SIDE, 9)
	ProceduralMeshBuilder._blob(st, Vector3(0.9, 2.15, -0.45), Vector3(0.9, 0.7, 0.95), BLOSSOM_TOP, BLOSSOM_SIDE, 17)
	return st.commit()


## The old man on the harbour quay: long coat, flat cap, hands behind his back.
## Stands on its origin, facing -Z.
static func build_keeper_figure_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	_legs(st, TROUSERS)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.45, 0.0), Vector3(0.0, 1.42, 0.0), 0.3, 0.22, 7, KEEPER_COAT)
	for side: float in [-1.0, 1.0]:
		ProceduralMeshBuilder._prism(st, Vector3(side * 0.24, 1.36, 0.0), Vector3(side * 0.2, 0.92, 0.12), 0.07, 0.06, 5, KEEPER_COAT)
	ProceduralMeshBuilder._blob(st, Vector3(0.0, 1.62, 0.0), Vector3(0.13, 0.15, 0.14), SKIN, SKIN.darkened(0.12), 21, 3, 6, 0.08)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 1.72, 0.0), Vector3(0.0, 1.8, 0.0), 0.16, 0.15, 7, KEEPER_CAP)
	ProceduralMeshBuilder._box(st, Vector3(0.0, 1.73, -0.15), Vector3(0.22, 0.03, 0.12), KEEPER_CAP)
	return st.commit()


## Wren: no coat, sleeves pushed up, hair tied back. Stands on its origin, facing -Z.
static func build_wren_figure_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	_legs(st, TROUSERS)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.84, 0.0), Vector3(0.0, 1.42, 0.0), 0.2, 0.19, 7, WREN_JUMPER)
	for side: float in [-1.0, 1.0]:
		ProceduralMeshBuilder._prism(st, Vector3(side * 0.22, 1.36, 0.0), Vector3(side * 0.27, 1.1, -0.02), 0.065, 0.06, 5, WREN_JUMPER)
		ProceduralMeshBuilder._prism(st, Vector3(side * 0.27, 1.1, -0.02), Vector3(side * 0.24, 0.86, -0.1), 0.05, 0.045, 5, SKIN)
	ProceduralMeshBuilder._blob(st, Vector3(0.0, 1.6, 0.0), Vector3(0.12, 0.14, 0.13), SKIN, SKIN.darkened(0.12), 23, 3, 6, 0.08)
	ProceduralMeshBuilder._blob(st, Vector3(0.0, 1.66, 0.04), Vector3(0.13, 0.11, 0.13), WREN_HAIR, WREN_HAIR, 29, 3, 6, 0.1)
	ProceduralMeshBuilder._blob(st, Vector3(0.0, 1.6, 0.17), Vector3(0.06, 0.07, 0.06), WREN_HAIR, WREN_HAIR, 31, 2, 5, 0.1)
	return st.commit()


static func _legs(st: SurfaceTool, colour: Color) -> void:
	for side: float in [-1.0, 1.0]:
		ProceduralMeshBuilder._prism(st, Vector3(side * 0.1, 0.0, 0.0), Vector3(side * 0.1, 0.86, 0.0), 0.075, 0.09, 5, colour)
		ProceduralMeshBuilder._box(st, Vector3(side * 0.1, 0.04, -0.04), Vector3(0.13, 0.09, 0.24), BOOTS)


## What is left of a pier: crooked piles marching out from the shore, a sagging
## run of deck near the land and one stranded further out. Runs along -Z.
static func build_ruined_pier_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	var z := 0.6
	var k := 0
	while z < PIER_LENGTH:
		for side: float in [-1.0, 1.0]:
			var lean := (ProceduralMeshBuilder._hash01(k, int(side + 2.0), 71) - 0.5) * 0.5
			var top := 0.3 + (ProceduralMeshBuilder._hash01(k, int(side + 2.0), 73) - 0.5) * 1.1
			if ProceduralMeshBuilder._hash01(k, int(side + 2.0), 79) < 0.18:
				continue   # this pile is gone
			ProceduralMeshBuilder._prism(st, Vector3(side * 1.05, -4.0, -z), Vector3(side * 1.05 + lean, top, -z + lean * 0.4),
				0.15, 0.12, 6, ProceduralMeshBuilder.TIMBER)
		z += 3.4
		k += 1
	# Deck that still holds, sagging toward a gap.
	var plank := 0
	var dz := 0.0
	while dz < 7.5:
		if ProceduralMeshBuilder._hash01(plank, 3, 83) > 0.2:
			var sag := -0.04 * dz * dz * 0.12
			ProceduralMeshBuilder._box(st, Vector3(0.0, sag, -dz - 0.24), Vector3(2.2, 0.11, 0.42), ProceduralMeshBuilder.DECK_A if plank % 2 == 0 else ProceduralMeshBuilder.DECK_B,
				Basis(Vector3.FORWARD, (ProceduralMeshBuilder._hash01(plank, 5, 89) - 0.5) * 0.12))
		dz += 0.5
		plank += 1
	# A stranded section further out, tipped toward the water.
	var tilt := Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.FORWARD, 0.1)
	for p in 6:
		ProceduralMeshBuilder._box(st, Vector3(0.1, -0.2 - p * 0.06, -13.5 - p * 0.5), Vector3(2.1, 0.11, 0.42),
			ProceduralMeshBuilder.DECK_A if p % 2 == 0 else ProceduralMeshBuilder.DECK_B, tilt)
	return st.commit()


## A small clinker rowing boat with its rower sitting to the oars (bow toward -Z).
static func build_rowboat_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	var stations := [[-1.9, 0.05, 0.55], [-1.2, 0.42, 0.25], [0.0, 0.62, 0.15], [1.2, 0.55, 0.2], [1.75, 0.4, 0.42]]
	# Hull: a ring per station, stitched into planks.
	var rings: Array[PackedVector3Array] = []
	for s: Array in stations:
		var ring := PackedVector3Array()
		var z: float = s[0]
		var half: float = s[1]
		var rise: float = s[2]
		for t: float in [-1.0, -0.6, 0.0, 0.6, 1.0]:
			var x := half * t
			var y := rise - 0.4 * (1.0 - absf(t)) if absf(t) < 1.0 else rise + 0.1
			ring.append(Vector3(x, y - 0.25, z))
		rings.append(ring)
	for i in rings.size() - 1:
		for j in rings[i].size() - 1:
			var a := rings[i][j]
			var b := rings[i][j + 1]
			var c := rings[i + 1][j + 1]
			var d := rings[i + 1][j]
			var mid := (a + b + c + d) * 0.25
			ProceduralMeshBuilder._quad(st, a, b, c, d, ROWBOAT_HULL if j % 2 == 0 else ROWBOAT_HULL.darkened(0.12), Vector3(mid.x, -0.5, 0.0))
			ProceduralMeshBuilder._quad(st, a, d, c, b, ROWBOAT_HULL.lightened(0.15), Vector3(-mid.x, 0.5, 0.0))
	for side: float in [-1.0, 1.0]:
		ProceduralMeshBuilder._box(st, Vector3(side * 0.6, 0.38, 0.0), Vector3(0.07, 0.07, 3.3), ROWBOAT_TRIM)
	ProceduralMeshBuilder._box(st, Vector3(0.0, 0.12, 0.1), Vector3(1.15, 0.06, 0.3), ROWBOAT_TRIM)
	# The rower, sitting on the thwart, facing the stern.
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.15, 0.1), Vector3(0.0, 0.78, 0.18), 0.21, 0.17, 7, ROWER_COAT)
	ProceduralMeshBuilder._blob(st, Vector3(0.0, 0.98, 0.2), Vector3(0.12, 0.14, 0.13), SKIN, SKIN.darkened(0.12), 41, 3, 6, 0.08)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 1.07, 0.2), Vector3(0.0, 1.18, 0.2), 0.15, 0.05, 6, ROWER_COAT.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		ProceduralMeshBuilder._prism(st, Vector3(side * 0.2, 0.72, 0.16), Vector3(side * 0.35, 0.5, 0.48), 0.06, 0.05, 5, ROWER_COAT)
		# Oars: loom across the gunwale, blade in the water.
		ProceduralMeshBuilder._prism(st, Vector3(side * 0.3, 0.5, 0.5), Vector3(side * 2.1, -0.15, 0.15), 0.035, 0.035, 5, ROWBOAT_TRIM)
		ProceduralMeshBuilder._box(st, Vector3(side * 2.25, -0.2, 0.12), Vector3(0.36, 0.04, 0.16), ROWBOAT_TRIM,
			Basis(Vector3.FORWARD, side * 0.3))
	return st.commit()


## A glass fishing float in a rope net: what the sea leaves at the hull.
static func build_glass_float_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	ProceduralMeshBuilder._blob(st, Vector3.ZERO, Vector3(0.32, 0.3, 0.32), FLOAT_GLASS, FLOAT_GLASS_DARK, 51, 4, 8, 0.05)
	for i in 4:
		var a := TAU * i / 4.0
		ProceduralMeshBuilder._box(st, Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), Vector3(0.025, 0.56, 0.025), ROPE,
			Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.0))
	ProceduralMeshBuilder._prism(st, Vector3(0.0, -0.03, 0.0), Vector3(0.0, 0.03, 0.0), 0.33, 0.33, 10, ROPE, false)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.44, 0.0), 0.04, 0.03, 5, ROPE)
	return st.commit()


## A seed pod with a paper tag tied on by a thread.
static func build_seed_pod_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	ProceduralMeshBuilder._blob(st, Vector3.ZERO, Vector3(0.2, 0.15, 0.27), POD, POD_DARK, 61, 3, 7, 0.1)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.05, -0.25), Vector3(0.0, 0.16, -0.36), 0.03, 0.012, 5, STEM)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.1, 0.22), Vector3(0.12, 0.2, 0.36), 0.008, 0.008, 4, ROPE)
	ProceduralMeshBuilder._box(st, Vector3(0.17, 0.21, 0.4), Vector3(0.16, 0.012, 0.1), TAG, Basis(Vector3.UP, 0.4))
	return st.commit()


## The terracotta pot the seed grows in, soil showing at the top.
static func build_pot_mesh() -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.24, 0.0), 0.14, 0.18, 8, POT)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.22, 0.0), Vector3(0.0, 0.28, 0.0), 0.2, 0.2, 8, POT_DARK)
	ProceduralMeshBuilder._prism(st, Vector3(0.0, 0.25, 0.0), Vector3(0.0, 0.26, 0.0), 0.17, 0.17, 8, SOIL)
	return st.commit()


## The seedling at a growth stage (0 a sprout ... BLOOM in flower), rooted at its origin.
static func build_seedling_mesh(stage: int) -> ArrayMesh:
	var st := ProceduralMeshBuilder._begin()
	var height: float = [0.12, 0.26, 0.42, 0.5][clampi(stage, 0, BLOOM)]
	var top := Vector3(0.02, height, 0.0)
	ProceduralMeshBuilder._prism(st, Vector3.ZERO, top, 0.018, 0.012, 5, STEM)
	var pairs := clampi(stage, 0, BLOOM - 1) + 1
	for p in pairs:
		var y := height * (0.45 + 0.45 * float(p) / maxf(pairs, 1))
		for side: float in [-1.0, 1.0]:
			var turn := Basis(Vector3.UP, p * 1.1) * Basis(Vector3.FORWARD, side * 0.5)
			ProceduralMeshBuilder._box(st, Vector3(0.0, y, 0.0) + Basis(Vector3.UP, p * 1.1) * Vector3(side * 0.07, 0.0, 0.0),
				Vector3(0.13, 0.015, 0.06), LEAF, turn)
	if stage >= BLOOM:
		for i in 5:
			var a := TAU * i / 5.0
			ProceduralMeshBuilder._blob(st, top + Vector3(cos(a), 0.0, sin(a)) * 0.07, Vector3(0.06, 0.025, 0.05),
				PETAL_LIGHT, PETAL, 70 + i, 2, 5, 0.1)
		ProceduralMeshBuilder._blob(st, top + Vector3.UP * 0.015, Vector3(0.035, 0.03, 0.035), HEART, HEART, 79, 2, 5, 0.05)
	return st.commit()
