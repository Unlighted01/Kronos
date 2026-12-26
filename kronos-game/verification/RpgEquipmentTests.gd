extends SceneTree

const State = preload("res://rpg/RpgState.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")
const Format = preload("res://core/StateFormat.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
const Gen = preload("res://rpg/ItemGenerator.gd")
const GearPanel = preload("res://rpg/ManagementPanel.gd")
const PAL := "founder_paladin"
const RNG_ID := "founder_ranger"
var total := 0
var failed := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error("FAIL " + label)

func _initialize() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	_builds()
	_swaps()
	_sets()
	_partial_sets()
	_set_readouts()
	_rolls()
	_progression()
	print("RPG_EQUIPMENT_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _swaps() -> void:
	var s := State.new()
	s._apply_completed_building(s.data, "smithy", "plot_1")
	s.data.resources.gold = 5000
	var ring := str(s.buy_equipment("iron_signet_ring").uid)
	s.character(PAL).hp = 45
	for i in 5:
		check("equip", s.equip_item(PAL, ring).ok)
		check("unequip", s.unequip_slot(PAL, "accessory").ok)
	check("no healing from repeat swaps, HP %d" % s.character(PAL).hp, s.character(PAL).hp == 45)
	check("invalid slot preview", s.preview_equip_delta(PAL, "weapon", ring).is_empty())
	check("missing item preview", s.preview_equip_delta(PAL, "armor", "missing").is_empty())
	s.data.phase = "dungeon"
	check("no combat auto-equip from shop", not s.can_buy_equipment("knights_plate_mail", PAL).ok)

func _sets() -> void:
	var s := State.new()
	s._apply_completed_building(s.data, "smithy", "plot_1")
	s.data.resources.gold = 5000
	for tid in ["knights_plate_mail","knights_helm","knights_gauntlets","knights_greaves","knights_banner_cape"]:
		check("buy " + tid, s.buy_equipment(tid, PAL).ok)
	var full := s.character_stats(PAL)
	check("full T2 defense", full.max_hp == 204 and full.armor == 122 and full.mres == 70)
	var fake := s.character(PAL).duplicate(true)
	for slot in Equip.ARMOR_SLOTS:
		fake.equipment[slot] = fake.equipment.armor
	check("same body cannot satisfy five slots", not Equip.active_set_bonus(fake, s.data).active)
	var new_item := "itm_test_armor"
	s.data.inventory.items[new_item] = Equip.make_instance(new_item, "radiant_bastion_plate")
	var delta := s.preview_equip_delta(PAL, "armor", new_item)
	check("upgraded Paladin body preserves defenses", delta.armor >= 0 and delta.max_hp >= 0 and delta.mres >= 0)
	for tid in ["woodland_brigandine","woodland_hood","woodland_bracers","woodland_striders","leaf_cloak_cape"]:
		check("buy " + tid, s.buy_equipment(tid, RNG_ID).ok)
	var mask := "itm_test_mask"
	s.data.inventory.items[mask] = Equip.make_instance(mask, "shadowstalker_mask")
	var panel := GearPanel.new()
	delta = s.preview_equip_delta(RNG_ID, "head", mask)
	var summary := panel._format_delta_summary(delta)
	check("broken set warning " + summary, summary.contains("SET") and summary.contains("-"))
	check("tradeoff inspection", panel._needs_inspection(s.item_instance(mask), delta) and panel._has_losses(delta) and summary.contains("-4%CR"))
	check("wrong class", s.preview_equip_delta(PAL, "head", mask).is_empty())
	panel.free()


func _set_readouts() -> void:
	var panel := GearPanel.new()
	for sid: String in Equip.SET_BONUSES:
		var spec: Dictionary = Equip.SET_BONUSES[sid]
		for count in [3,5]:
			var applied: Dictionary = spec if count == 5 else Equip.PARTIAL_SETS[sid]
			var bonus := {"active":count==5,"spec":spec,"count":count,"applied":applied,
				"synergy":Equip.SYNERGIES.sunder_seal}
			var lines := panel._set_lines("NEW",bonus)
			var fits := lines.size() <= 6
			for line in lines:
				fits = fits and GearPanel.Type.width(line) <= 182
			check("set box " + sid + str(count), fits)
			var readable := true
			for ch in "".join(lines):
				if ch != " ":
					var glyph: String = GearPanel.Type.GLYPHS.get(ch,"")
					readable = readable and glyph.length() == 35 and glyph.contains("1")
			check("set glyphs " + sid + str(count), readable)
			check("accessory " + sid, "ACCESSORY +3ATK" in lines)
			for key in applied.stats:
				check("known effect " + key, GearPanel.SET_LABELS.has(key) and lines[1].contains(GearPanel.SET_LABELS[key]))
			if count == 5 and spec.signature != "":
				check("signature " + sid, Equip.SIGNATURES[spec.signature].summary in lines)
			if sid == "ranger_t3" and count == 5:
				check("ranger effects", lines[1] == "+12%AP +25%CDMG +8%SPD")
				check("ranger caps", lines[2] == "CAP AP50% CDMG250% SPD250%")
	panel.free()

func _partial_sets() -> void:
	var s := State.new()
	for sid: String in Equip.SET_BONUSES:
		var pieces := {}
		for tid: String in Equip.TEMPLATES:
			if Equip.template(tid).get("set_id", "") == sid:
				pieces[Equip.slot_of(tid)] = tid
		var hero := s.character(PAL).duplicate(true)
		hero.class_id = sid.get_slice("_", 0)
		for mask in 32:
			hero.equipment = {}
			for i in 5:
				var slot: String = Equip.ARMOR_SLOTS[i]
				if mask & (1 << i):
					hero.equipment[slot] = pieces[slot]
			var count: int = hero.equipment.size()
			var stats := Stats.compute(hero, s.data)
			for acc: String in Equip.SYNERGIES:
				var linked := hero.duplicate(true)
				linked.equipment.accessory = acc
				var combined := Stats.compute(linked, s.data)
				var eligible := count >= 3 and Equip.can_class_equip(acc, linked.class_id)
				check(sid + acc + str(mask), combined.set_bonus.get("synergy", {}) == (Equip.SYNERGIES[acc] if eligible else {}))
				if eligible:
					var field := "max_hp" if acc == "bulwark_crest" else ("mpow" if acc == "arcane_prism_amulet" else "patk")
					var value := 65 if field == "max_hp" else (8 if field == "mpow" else 7)
					check(sid + acc + " applied", combined[field] == stats[field] + value)
			var base_hero := hero.duplicate(true)
			base_hero.equipment = {}
			var base := Stats.compute(base_hero, s.data)
			var keys := {"dragoon": ["armor", "armor"], "paladin": ["armor", "armor"], "ranger": ["attack_speed_pct", "attack_speed"], "mage": ["magic_power", "mpow"], "assassin": ["phys_atk", "patk"]}
			var key: Array = keys[hero.class_id]
			var expected_total := float(base[key[1]])
			for tid in hero.equipment.values():
				expected_total += float(Equip.template(tid).stats.get(key[0], 0.0))
			if count == 5:
				expected_total += float(Equip.SET_BONUSES[sid].stats[key[0]])
			elif count >= 3:
				expected_total += float(Equip.PARTIAL_SETS[sid].stats[key[0]])
			check("%s total %d" % [sid, mask], is_equal_approx(float(stats[key[1]]), expected_total))
			var bonus: Dictionary = stats.set_bonus
			var label := "%s mask %d" % [sid, mask]
			check(label + " threshold", bonus.count == count and bonus.threshold == (5 if count == 5 else (3 if count >= 3 else 0)))
			var expected: Dictionary = Equip.SET_BONUSES[sid] if count == 5 else (Equip.PARTIAL_SETS[sid] if count >= 3 else {})
			check(label + " single award", bonus.applied == expected and bonus.active == (count == 5))
			check(label + " signatures", stats.signatures == ([] if expected.get("signature", "") == "" else [expected.signature]))
			check(label + " visuals", Equip.paperdoll_layers(hero, s.data).set_fx.is_empty() == (count < 5))
	s._apply_completed_building(s.data, "smithy", "plot_1")
	s.data.resources.gold = 5000
	for tid in ["knights_plate_mail", "knights_helm"]:
		check("setup " + tid, s.buy_equipment(tid, PAL).ok)
	var uid := str(s.buy_equipment("knights_gauntlets").uid)
	var preview := s.preview_equip_delta(PAL, "gloves", uid)
	check("third piece", preview.gained_set and preview.armor == Equip.template("knights_gauntlets").stats.get("armor", 0) + 2)
	check("commit third", s.equip_item(PAL, uid).ok and s.character_stats(PAL) == preview.after)
	var loaded := State.new(JSON.parse_string(JSON.stringify(s.data)))
	check("partial persists", Format.valid_rpg(loaded.data) and loaded.character_stats(PAL).armor == preview.after.armor)
	var remove := loaded.preview_equip_delta(PAL, "gloves", "")
	check("loss preview", remove.lost_set and remove.armor == -preview.armor)
	check("remove partial", loaded.unequip_slot(PAL, "gloves").ok and loaded.character_stats(PAL) == remove.after)
	var store := State.new(s.data.duplicate(true))
	store._apply_completed_building(store.data, "town_hall", "plot_2")
	var purchase := store.buy_equipment("bulwark_crest")
	check("crest available", purchase.ok)
	if purchase.ok:
		var link := store.preview_equip_delta(PAL, "accessory", purchase.uid)
		check("link preview", link.max_hp == 65 and store.equip_item(PAL, purchase.uid).ok and store.character_stats(PAL) == link.after)
		var restored := State.new(JSON.parse_string(JSON.stringify(store.data)))
		check("link reload", restored.character_stats(PAL).max_hp == link.after.max_hp)
		var loss := restored.preview_equip_delta(PAL, "gloves", "")
		check("link loss", loss.max_hp <= -25 and loss.after.set_bonus.synergy.is_empty() and restored.unequip_slot(PAL, "gloves").ok and restored.character_stats(PAL) == loss.after)
	var mixed := s.character(PAL).duplicate(true)
	mixed.equipment.armor = "radiant_bastion_plate"
	check("2+1 cannot combine", Stats.compute(mixed, s.data).set_bonus.threshold == 0)
	for tid: String in Equip.TEMPLATES:
		if Equip.template(tid).get("set_id", "") != "paladin_t3":
			continue
		var slot := Equip.slot_of(tid)
		var item_id := "test_" + slot
		s.data.inventory.items[item_id] = Equip.make_instance(item_id, tid)
		if slot in ["boots", "cape"]:
			s.character(PAL).equipment[slot] = item_id
	var swap := s.preview_equip_delta(PAL, "armor", "test_armor")
	check("3+2 only majority", swap.before.set_bonus.applied.stats == {"armor": 2})
	check("2+3 changes award", swap.lost_set and swap.gained_set and swap.after.set_bonus.applied.stats == {"armor": 10})
	check("preview is read-only", s.character_stats(PAL) == swap.before)


func _rolls() -> void:
	for tid: String in Equip.all_craft_templates():
		for rarity: String in Equip.GENERATABLE_RARITIES:
			for seed_value in range(1, 9):
				var roll := Gen.generate("itm_roll", tid, rarity, seed_value)
				var label := "%s %s %d" % [tid, rarity, seed_value]
				check("legal and repeatable " + label, Equip.valid_instance(roll) and roll == Gen.generate("itm_roll", tid, rarity, seed_value))
				var expected: Dictionary = Equip.template(tid).stats.duplicate()
				for key in expected:
					if key in Equip.FLAT_KEYS:
						expected[key] = roundi(expected[key] * roll.roll_mult)
				for affix in roll.affixes:
					var stat: String = Equip.AFFIXES[affix.id].stat
					expected[stat] = expected.get(stat, 0) + affix.value
				var track := Equip.enhancement_track(tid)
				roll.enhance_level = Equip.ENHANCE_CAP[rarity]
				for key in track:
					expected[key] = expected.get(key, 0) + track[key] * roll.enhance_level
				var actual := Equip.instance_stats(roll)
				var match_stats := actual.size() == expected.size()
				for key in expected:
					match_stats = match_stats and is_equal_approx(actual.get(key, -1), expected[key])
				check("enhanced stats " + label, match_stats)
	var bad := Gen.generate("itm_bad", "knights_helm", "legendary", 1)
	bad.roll_mult = NAN
	check("nonfinite quality", not Equip.valid_instance(bad))
	bad.roll_mult = Gen.generate("itm_bad", "knights_helm", "legendary", 1).roll_mult
	for invalid in [NAN, INF, "3", null]:
		bad.affixes[0].value = invalid
		check("invalid affix", not Equip.valid_instance(bad))

func _progression() -> void:
	var s := State.new()
	s._apply_completed_building(s.data, "smithy", "plot_1")
	s.data.resources.gold = 5000
	var ring := str(s.buy_equipment("iron_signet_ring").uid)
	var body := str(s.buy_equipment("knights_plate_mail").uid)
	var preview := s.preview_equip_delta(PAL, "armor", body)
	check("preview parity", s.equip_item(PAL, body).ok and s.character_stats(PAL) == preview.after)
	var loaded := State.new(JSON.parse_string(JSON.stringify(s.data)))
	check("roundtrip", Format.valid_rpg(loaded.data) and loaded.character_stats(PAL).armor == preview.after.armor)
	loaded.writer = func(_candidate: Dictionary) -> bool: return false
	var snapshot := loaded.data.duplicate(true)
	check("write rollback", not loaded.equip_item(PAL, ring).ok and loaded.data == snapshot)
	s.character(PAL).hp = 1
	check("injured downgrade", s.unequip_slot(PAL, "armor").ok and s.character(PAL).hp == 1)
	s = State.new(JSON.parse_string(JSON.stringify(s.data)))
	var corrupt := s.data.duplicate(true)
	corrupt.characters[PAL].gear_hp_share = INF
	check("bad health share", Format.valid_rpg(s.data) and not Format.valid_rpg(corrupt))
	check("one HP round trip", s.equip_item(PAL, body).ok and s.character(PAL).hp == 1)
	s.character(PAL).hp = 0
	check("no revival", s.equip_item(PAL, ring).ok and s.character(PAL).hp == 0)

func _builds() -> void:
	var s := State.new()
	check("legacy no path", s.build_snapshot(PAL).path == "" and Format.valid_rpg(s.data))
	check("level gate", not s.build_quote(PAL, "path", "guard").ok)
	for cls: String in Stats.PATHS:
		var hero := s.character(PAL).duplicate(true)
		hero.class_id = cls
		hero.equipment = {}
		for level in [4,5,14,15,24,25,99]:
			hero.level = level
			hero.specialization = ""
			var base := Stats.compute(hero, s.data)
			var rank := 0 if level < 5 else (1 if level < 15 else (2 if level < 25 else 3))
			for path: String in ["guard","strike"]:
				hero.specialization = path
				var st := Stats.compute(hero, s.data)
				var rule: Array = Stats.PATHS[cls][path]
				check(cls + path + str(level), is_equal_approx(float(st[rule[1]]) - float(base[rule[1]]), rank * float(rule[2])))
	s._apply_completed_building(s.data, "smithy", "plot_1")
	s.character(RNG_ID).level = 25
	s.data.resources.gold = 10000
	var cid := RNG_ID
	var ring := str(s.buy_equipment("iron_signet_ring").uid)
	check("unknown path", not s.build_quote(cid, "path", "sage").ok)
	check("save A", s.confirm_build(s.build_quote(cid, "save", "A")))
	var a := s.build_snapshot(cid)
	check("wear ring", s.equip_item(cid, ring).ok)
	var guard := s.build_quote(cid, "path", "guard")
	check("path preview", guard.after.max_hp == guard.before.max_hp + 27 and s.confirm_build(guard))
	check("path stale", not s.confirm_build(guard))
	check("save B", s.confirm_build(s.build_quote(cid, "save", "B")))
	var b := s.build_snapshot(cid)
	s = State.new(JSON.parse_string(JSON.stringify(s.data)))
	check("disk roundtrip", s.build_snapshot(cid) == b and s.character(cid).builds.A == a)
	s.character(cid).hp = 1
	for i in 6:
		check("restore empty", s.confirm_build(s.build_quote(cid,"load","A")) and s.build_snapshot(cid)==a and s.item_instance(ring).equipped_by == "")
		check("restore gear", s.confirm_build(s.build_quote(cid,"load","B")) and s.build_snapshot(cid)==b and s.item_instance(ring).equipped_by == cid and s.character(cid).hp == 1)
	var q := s.build_quote(cid, "load", "A")
	var forged := q.duplicate(true)
	forged.target.gear.accessory = "missing"
	check("tampered quote", not s.confirm_build(forged))
	var before := s.data.duplicate(true)
	s.writer = func(_d: Dictionary) -> bool: return false
	check("rollback", not s.confirm_build(q) and s.data == before)
	s.writer = Callable()
	check("other hero wears ring", s.equip_item(PAL, ring).ok)
	check("no stealing", not s.build_quote(cid, "load", "B").ok and s.item_instance(ring).equipped_by == PAL)
	check("return to stash", s.unequip_slot(PAL, "accessory").ok)
	var absent := s.data.duplicate(true)
	absent.inventory.items.erase(ring)
	Format.sync_owned_items_mirror(absent)
	var missing := State.new(absent)
	check("missing item safe", Format.valid_rpg(missing.data) and missing.build_quote(cid, "load", "B").reason == "MISSING ACCESSORY")
	check("replace obsolete preset", missing.confirm_build(missing.build_quote(cid,"save","B")))
	check("reload B", s.confirm_build(s.build_quote(cid,"load","B")))
	var other := s.buy_equipment("hawkeye_charm")
	check("buy spare", other.ok)
	s.data.inventory.capacity = s.stash_used()
	check("no room", s.build_quote(cid, "load", "A").reason == "STASH FULL")
	check("swap full", s.equip_item(cid, other.uid).ok and s.confirm_build(s.build_quote(cid,"load","B")) and s.stash_used()==s.stash_capacity())
	check("locked C", not s.build_quote(cid,"unlock","C").ok and not s.build_quote(cid,"save","C").ok)
	s.data.campaign.hard_wins = 1
	s.data.resources.gold = 4999
	check("insufficient", not s.build_quote(cid,"unlock","C").ok)
	s.data.resources.gold = 5000
	var unlock := s.build_quote(cid,"unlock","C")
	s.writer = func(_d: Dictionary) -> bool: return false
	check("purchase rollback", not s.confirm_build(unlock) and s.data.resources.gold == 5000)
	s.writer = Callable()
	check("one purchase", s.confirm_build(unlock) and not s.confirm_build(unlock) and s.data.resources.gold == 0)
	check("slot private", s.confirm_build(s.build_quote(cid,"save","C")) and not s.build_quote(PAL,"save","C").ok)
	var invalid := s.data.duplicate(true)
	invalid.characters[cid].builds.B.gear.weapon = ring
	check("duplicate uid", not Format.valid_rpg(invalid))
	for key in ["specialization","builds","extra_build"]:
		invalid = s.data.duplicate(true)
		invalid.characters[cid][key] = 42
		check("invalid " + key, not Format.valid_rpg(invalid))
	q = s.build_quote(cid,"path","strike")
	s.data.phase = "dungeon"
	check("combat locked", not s.confirm_build(q) and not s.build_quote(cid,"load","A").ok)
