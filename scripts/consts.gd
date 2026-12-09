extends RefCounted

const ARMORY_HALF := 12.0
const ARMORY_PAD_SIZE := 3.7
const CRYSTAL_SPEND_INTERVAL := 0.16
const CRYSTAL_COLORS := [Color("85ed8c"), Color("74cfff")]
const WEAPONS := [
	{"name": "Zap", "description": "Single-target shot", "color": Color("f9de85"), "cost": 0, "currency": 0, "damage": 54.0, "interval": 0.56, "range": 23.0, "speed": 48.0, "blast": 0.0, "bounces": 0, "freeze": 0.0},
	{"name": "Fireball", "description": "Explodes on impact", "color": Color("ff9364"), "cost": 12, "currency": 0, "damage": 56.0, "interval": 0.72, "range": 24.0, "speed": 37.0, "blast": 3.2, "bounces": 0, "freeze": 0.0},
	{"name": "Arcane Bolt", "description": "Bounces to two more enemies", "color": Color("cfadff"), "cost": 24, "currency": 0, "damage": 62.0, "interval": 0.64, "range": 25.0, "speed": 46.0, "blast": 0.0, "bounces": 2, "freeze": 0.0},
	{"name": "Frost Shard", "description": "Bursts and freezes nearby enemies", "color": Color("87e9ff"), "cost": 20, "currency": 1, "damage": 68.0, "interval": 0.63, "range": 26.0, "speed": 43.0, "blast": 2.6, "bounces": 0, "freeze": 1.25},
]
const ARENAS := [
	{"name": "Verdant Ruins", "boss": "Moss Sentinel", "currency": 0, "kills": 24, "health": 52.0, "boss_health": 840.0, "wave": 4, "interval": 4.0, "cap": 18, "ground": Color("425c48"), "stone": Color("788981"), "accent": Color("8de8a0")},
	{"name": "Azure Basin", "boss": "Basin Keeper", "currency": 1, "kills": 32, "health": 105.0, "boss_health": 1450.0, "wave": 5, "interval": 3.7, "cap": 24, "ground": Color("344f69"), "stone": Color("65889d"), "accent": Color("83d9ff")},
	{"name": "Amethyst Court", "boss": "Amethyst Regent", "currency": 1, "kills": 40, "health": 155.0, "boss_health": 2180.0, "wave": 6, "interval": 3.5, "cap": 30, "ground": Color("4c425f"), "stone": Color("8e759e"), "accent": Color("d2aaff")},
	{"name": "Cinder Vault", "boss": "Cinder Sovereign", "currency": 1, "kills": 48, "health": 200.0, "boss_health": 3000.0, "wave": 7, "interval": 3.3, "cap": 36, "ground": Color("64494b"), "stone": Color("a88175"), "accent": Color("ffb975")},
]
const CAMPAIGN_ARENA_HALF := 34.0
const CAMPAIGN_XP_FOR_LEVEL := 36
const CAMPAIGN_XP_LEVEL_STEP := 15
const CAMPAIGN_XP_PER_KILL := 12
const CAMPAIGN_BOSS_CRYSTALS := 8
const CAMPAIGN_POWER_UPGRADE := 0.24
const CAMPAIGN_HASTE_UPGRADE := 0.18
const CAMPAIGN_REACH_UPGRADE := 0.75
const CAMPAIGN_LEVEL_HEAL := 18.0
const ARCANE_BOUNCE_RANGE := 12.0

# Game design settings. Distances in world units, times in seconds.
const ARENA_HALF := 48.0
const RUN_DURATION := 600.0
# Maximum spawn-credit income at each minute boundary, when the crowd is thin.
# The director slows replenishment as the living population approaches its target.
const ENEMY_SPAWN_RATES := [0.4, 0.5, 0.65, 1.0, 1.5, 3.0, 12.0, 30.0, 60.0, 20.0, 20.0]
const ENEMY_POPULATION_TARGETS := [12, 18, 26, 40, 60, 90, 130, 180, 230, 280, 320]
const ENEMY_POPULATION_CAP := 400
const ENEMY_SPAWN_TICK := 0.25
const ENEMY_SPAWN_MAX_TICKS := 8
const ENEMY_SPAWN_MAX_PER_FRAME := 32
const ENEMY_SPAWN_CREDIT_CAP := 32.0
const ENEMY_REFILL_MIN_FACTOR := 0.15
const ENEMY_SWARM_TIMES := [150.0, 300.0, 450.0]
const ENEMY_SWARM_DURATION := 30.0
const ENEMY_SWARM_TARGET_MULTIPLIER := 1.5
const ENEMY_SWARM_RATE_MULTIPLIER := 2.0
const ENEMY_FINAL_SWARM_TIME := 540.0
const INITIAL_ENEMY_COUNT := 7
const ENEMY_HEALTH := [100.0, 100.0, 180.0, 260.0, 350.0, 450.0, 550.0, 650.0, 800.0, 10000.0]
const ENEMY_PREVIOUS_TYPE_CHANCE := 0.15
const ENEMY_NEXT_TYPE_CHANCE := 0.10
const ENEMY_SPEED := 3.2
const ENEMY_SPAWN_DISTANCE_MIN := 18.0
const ENEMY_SPAWN_DISTANCE_MAX := 28.0
# Keep even the largest enemy inside the walls (inner face at 47.5).
const ENEMY_SPAWN_EDGE := ARENA_HALF - 2.0
const ENEMY_CLUMP_MIN_SIZE := 3
const ENEMY_CLUMP_MAX_SIZE := 6
const ENEMY_CLUMP_RADIUS := 2.6
const ENEMY_SPAWN_FORWARD_CHANCE := 0.8
const ENEMY_SPAWN_FORWARD_HALF_ANGLE := PI / 3.0
const ENEMY_SPAWN_MOVEMENT_THRESHOLD := 0.5
const ENEMY_EMERGENCE_DURATION := 0.8
const ENEMY_EMERGENCE_DEPTH := 1.5
const ENEMY_EMERGENCE_STAGGER := 0.07
const ENEMY_CONTACT_DAMAGE := 7.0
const ENEMY_CONTACT_COOLDOWN := 0.8

const PLAYER_MAX_HEALTH := 100.0
const PLAYER_HIT_GRACE := 0.45
const HEALTH_REGEN_START := 2.0
const HEALTH_REGEN_END := 0.5
const HEALTH_REGEN_RAMP_START := 120.0
const BASE_ATTACK_INTERVAL := 0.65
const BASE_DAMAGE := 100.0
const BASE_PROJECTILES := 1
const BASE_BOUNCES := 0
const BASE_EXPLOSION_RADIUS := 1.5
const BASE_CRIT_CHANCE := 0.05
const BASE_ATTACK_SPEED := 1.0
const PLAYER_WALK_SPEED := 9.0
const PLAYER_MAX_HOP_SPEED := 18.0
const PLAYER_JUMP_VELOCITY := 7.6
const PLAYER_MEGA_JUMP_VELOCITY := 15.5
const PLAYER_LONG_JUMP_SPEED := 27.0
const FIREBALL_SPEED := 28.0
const FIREBALL_LIFETIME := 5.0
const FIREBALL_SPREAD_DEGREES := 4.0
const CRIT_DAMAGE_MULTIPLIER := 2.0
const CRIT_CHANCE_CAP := 0.75

const XP_BASE_REQUIREMENT := 100.0
const XP_REQUIREMENT_LINEAR := 42.0
const XP_REQUIREMENT_QUADRATIC := 10.0
const XP_DROPS_PER_ENEMY := 1
const XP_PER_DROP := 12.0
const INITIAL_COLLECTION_RADIUS := 2.2
const INITIAL_RELIC_COUNT := 4
const RELIC_SPAWN_INTERVAL := 13.0
const RELIC_FIRST_SPAWN_TIME := 10.0
const MAGNET_FIRST_SPAWN_TIME := 120.0
const OPENING_GRACE_DURATION := 120.0
const RELIC_LEVEL_XP_FRACTION := 0.25
const RELIC_COLLECTION_RADIUS_BONUS := 0.55
const STAR_SPAWN_INTERVAL := 120.0
const STAR_DURATION := 5.0
const STAR_SPEED_MULTIPLIER := 3.0
const MAGNET_SPAWN_INTERVAL := 120.0
const SKILL_COOLDOWN := 60.0
const FROST_DURATION := 4.0
const FORCE_PUSH_STRENGTH := 31.0
const UPGRADE_DAMAGE := 20.0
const UPGRADE_RADIUS := 0.30
const UPGRADE_CRIT_PERCENT := 3.0
const UPGRADE_ATTACK_SPEED_PERCENT := 12.0
const RARITIES := [
	{"name": "Common", "color": Color("f4f4f4"), "mult": 1.0, "weight": 50.0},
	{"name": "Uncommon", "color": Color("59e66b"), "mult": 1.45, "weight": 27.0},
	{"name": "Rare", "color": Color("55a6ff"), "mult": 2.0, "weight": 14.0},
	{"name": "Epic", "color": Color("bd6bff"), "mult": 2.8, "weight": 7.0},
	{"name": "Legendary", "color": Color("ff9d32"), "mult": 4.0, "weight": 2.0}
]
const DASH_DISTANCE := 24
const DASH_DURATION := 0.5
const DASH_COOLDOWN := 3.0
const DASH_CONTACT_RADIUS := 1.15
const DASH_KNOCKBACK_FORCE := 24.0

# Dormant boss prototype settings. The survival run does not spawn a boss.
const BOSS_FIGHT_DURATION := 60.0
const BOSS_SPAWN_TIME := RUN_DURATION - BOSS_FIGHT_DURATION
const BOSS_HEALTH := 500000.0
const BOSS_SPEED := 10.5
const BOSS_SCALE := 3.0
const BOSS_SPAWN_DISTANCE := 25.0
const BOSS_CONTACT_DAMAGE := 22.0
const BOSS_SPECIAL_HIT_DAMAGE := 1500.0
const BOSS_SPECIAL_HIT_COOLDOWN := 1.5

const EXPLOSION_DEATH_PARTICLES := 24
const VORTEX_START_RADIUS := 1.35
const VORTEX_FINAL_SCALE := 0.25
const VORTEX_SHRINK_TIME := 0.65
const VORTEX_OUTER_RADIUS := 1.78
const VORTEX_GROUND_CLEARANCE := 0.12
const VORTEX_ORBIT_RADIUS_MIN := 3.2
const VORTEX_ORBIT_RADIUS_MAX := 4.2
const VORTEX_ORBIT_SPEED_MIN := 2.0
const VORTEX_ORBIT_SPEED_MAX := 4.5
