extends CharacterBody2D

signal broom_toggled(flying: bool)

enum State {
	IDLE,
	RUN,
	SKID,
	TURNAROUND,
	CROUCH,
	CRAWL_ENTER,
	CRAWL_IDLE,
	CRAWL_MOVE,
	BELLY_CRAWL,
	BELLY_CRAWL_RISE,
	CRAWL_CAST,
	CRAWL_EXIT,
	LOOK_UP,
	JUMP_TAKEOFF,
	JUMP_RISE,
	JUMP_APEX,
	FALL,
	LAND,
	CAST_GROUND,
	CAST_AIR,
	HURT,
	VICTORY,
	RESPAWN_DESCEND,
	WALL_SLIDE,
	WALL_JUMP,
	STARLIGHT_DASH,
	LOW_SLIDE,
	FLUTTER_HOVER,
	BROOM_MOUNT,
	BROOM_FLY,
	BROOM_DISMOUNT,
}

const SPEED := 120.0
const CRAWL_SPEED := 60.0
const BELLY_CRAWL_SPEED := 42.0
const GROUND_ACCEL := 980.0
const GROUND_FRICTION := 1150.0
const SKID_FRICTION := 1550.0
const SKID_MIN_SPEED := 70.0
const AIR_ACCEL := 760.0
const AIR_FRICTION := 280.0

const JUMP_VELOCITY := -400.0
const RISE_GRAVITY := 1150.0
const FALL_GRAVITY := 1580.0
const MAX_FALL_SPEED := 420.0
const FALL_OUT_Y := 290.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.12

const FLY_SPEED := 142.0
const FLY_ACCEL := 640.0
const FLY_FRICTION := 480.0
const MAGIC_DRAIN_RATE := 18.0
const MAGIC_RECHARGE_RATE := 35.0
const MIN_MAGIC_TO_FLY := 12.0
const ATTACK_COOLDOWN := 0.22

const CHARGE_START_DELAY := 0.15
const CHARGE_TIME_NORMAL := 0.55
const CHARGE_TIME_COMET := 0.35
const CHARGE_BASE_SCALE := 0.11

const RESPAWN_DROP_HEIGHT := 120.0
const RESPAWN_DESCEND_DURATION := 1.25
const RESPAWN_STEER_SPEED := 52.0
const RESPAWN_MAX_STEER_X := 36.0
const RESPAWN_POST_INVULN := 2.2

const WALL_SLIDE_MAX_SPEED := 52.0
const WALL_COYOTE_TIME := 0.12
const WALL_JUMP_X := 185.0
const WALL_JUMP_Y := JUMP_VELOCITY * 0.96
const WALL_JUMP_LOCK_TIME := 0.12
const WALL_CAST_TIME := 0.14

const DASH_SPEED := 310.0
const DASH_DURATION := 0.18
const DASH_COOLDOWN := 0.55
const DASH_INVULN_TIME := 0.16
const DOUBLE_TAP_WINDOW := 0.24

const LOW_SLIDE_SPEED := 245.0
const LOW_SLIDE_DURATION := 0.30

const FLUTTER_MAX_FALL_SPEED := 48.0
const MAX_FLUTTER_TIME := 0.85

const ACTION_SHEET_PATH := "res://art/characters/Emily_Action_Moves_Normalized.png"
const POWERUPS_SHEET_PATH := "res://art/items/Emily_Powerups_Spritesheet.png"
const DOUBLE_JUMP_VELOCITY := JUMP_VELOCITY * 0.92
const RUSH_SPEED_MULT := 1.30
const BUBBLE_HIT_COOLDOWN := 0.35

const STICKY_SPEED_MULT := 0.28
const STICKY_AIR_SPEED_MULT := 0.48
const STICKY_JUMP_VEL_MULT := 0.74
const STICKY_WIGGLE_REDUCTION := 2.0
const STICKY_WIGGLE_COOLDOWN := 0.14
const SLEEPY_WAKE_REDUCTION := 2.0
const SLEEPY_WAKE_COOLDOWN := 0.12
const ICE_ACCEL := 340.0
const ICE_FRICTION := 155.0
const ICE_SKID_FRICTION := 420.0

const DEFAULT_SCALE := Vector2(0.16, 0.16)
const TRANSITION_SCALE := Vector2(0.184, 0.184)
const ANIM_LAYOUT := {
	"idle": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"run": { "scale": DEFAULT_SCALE, "offset_y": -39.0 },
	"skid": { "scale": DEFAULT_SCALE, "offset_y": -37.0 },
	"turnaround": { "scale": DEFAULT_SCALE, "offset_y": -36.0 },
	"crouch": { "scale": DEFAULT_SCALE, "offset_y": -37.0 },
	"crawl_enter": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"crawl_idle": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"crawl_move": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"belly_crawl_idle": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"belly_crawl_move": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"belly_crawl_rise": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"crawl_cast": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"crawl_exit": { "scale": DEFAULT_SCALE, "offset_y": -50.0 },
	"look_up": { "scale": DEFAULT_SCALE, "offset_y": -37.0 },
	"jump_takeoff": { "scale": DEFAULT_SCALE, "offset_y": -51.0 },
	"jump_rise": { "scale": DEFAULT_SCALE, "offset_y": -51.0 },
	"jump_apex": { "scale": DEFAULT_SCALE, "offset_y": -34.0 },
	"fall": { "scale": DEFAULT_SCALE, "offset_y": -51.0 },
	"land": { "scale": DEFAULT_SCALE, "offset_y": -45.0 },
	"cast_air": { "scale": DEFAULT_SCALE, "offset_y": -45.0 },
	"hurt": { "scale": DEFAULT_SCALE, "offset_y": -34.0 },
	"victory": { "scale": DEFAULT_SCALE, "offset_y": -36.0 },
	"cast_ground": { "scale": DEFAULT_SCALE, "offset_y": -36.0 },
	"broom_mount": { "scale": TRANSITION_SCALE, "offset_y": -29.0 },
	"broom_climb": { "scale": TRANSITION_SCALE, "offset_y": -33.0 },
	"broom_dive": { "scale": TRANSITION_SCALE, "offset_y": -22.0 },
	"broom_dismount": { "scale": TRANSITION_SCALE, "offset_y": -28.0 },
	"broom_fly": { "scale": DEFAULT_SCALE, "offset_y": -34.0 },
	"broom_boost": { "scale": DEFAULT_SCALE, "offset_y": -42.0 },
	"dash_start": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"dash_burst": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"dash_recover": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"wall_grab": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"wall_slide": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"wall_jump": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"wall_cast": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"slide_start": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"slide_loop": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"slide_recover": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"double_jump": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"flutter_start": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"flutter_hover": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
	"flutter_land": { "scale": DEFAULT_SCALE, "offset_y": -32.0 },
}

const PROJECTILE_SCENE := preload("res://scenes/items/star_projectile.tscn")
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")
const RESPAWN_MAGIC_SCRIPT := preload("res://scripts/respawn_magic_fx.gd")

@export var demo_mode: bool = false

var state: State = State.IDLE
var facing: int = 1
var controls_locked: bool = false
var _is_defeated: bool = false
var _defeated_in_hazard: bool = false
var _demo_time: float = 0.0
var _demo_jump_cd: float = 0.0
var _demo_attack_cd: float = 0.0
var _demo_charge_left: float = 0.0
var _demo_arc_jumped: bool = false
var _demo_ledge_jumped: bool = false
var _demo_broom_started: bool = false
var _demo_broom_ended: bool = false
var _demo_dir: float = 1.0
var _demo_want_jump: bool = false
var _demo_want_tap: bool = false
var _demo_hold_attack: bool = false
var _demo_fly_vec: Vector2 = Vector2.ZERO
var _demo_want_broom: bool = false

var is_flying: bool:
	get:
		return state in [State.BROOM_MOUNT, State.BROOM_FLY, State.BROOM_DISMOUNT]

var hp: int:
	get:
		return GameState.health

var _attack_timer: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _state_timer: float = 0.0
var _sparkle_timer: float = 0.0
var _crawl_dust_timer: float = 0.0
var _belly_slide_timer: float = 0.0
var _last_air_vy: float = 0.0
var _fly_time: float = 0.0
var _invuln_timer: float = 0.0
var _hazard_cooldown: float = 0.0
var _was_on_floor: bool = false
var _safe_ground_timer: float = 0.0
var _pending_facing: int = 1
var _hitbox_mode: String = "stand"
var _is_holding_attack: bool = false
var _attack_held_time: float = 0.0
var _charge_ready: bool = false
var _was_charge_ready: bool = false
var _charge_lock_flash: float = 0.0
var _charge_sparkle_timer: float = 0.0
var _charge_fade_tween: Tween
var _spawn_position: Vector2
var _is_respawning: bool = false
var _respawn_target: Vector2 = Vector2.ZERO
var _respawn_start: Vector2 = Vector2.ZERO
var _respawn_progress: float = 0.0
var _respawn_sparkle_timer: float = 0.0
var _post_respawn_sparkle_timer: float = 0.0
var _respawn_magic: Node2D = null

var _wall_normal: Vector2 = Vector2.ZERO
var _last_wall_normal: Vector2 = Vector2.ZERO
var _wall_coyote_timer: float = 0.0
var _wall_jump_lock_timer: float = 0.0
var _wall_cast_timer: float = 0.0
var _wall_dust_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_cooldown: float = 0.0
var _dash_invuln_timer: float = 0.0
var _dash_dir: int = 1
var _dash_ghost_timer: float = 0.0
var _dash_sparkle_timer: float = 0.0
var _air_dash_available: bool = true
var _slide_timer: float = 0.0
var _slide_dust_timer: float = 0.0
var _slide_dir: int = 1
var _flutter_time_left: float = MAX_FLUTTER_TIME
var _flutter_sparkle_timer: float = 0.0
var _from_flutter_land: bool = false
var _last_tap_dir: int = 0
var _last_tap_timer: float = 0.0
var _air_jumps_left: int = 0
var _double_jump_anim_timer: float = 0.0
var _bubble_hit_cd: float = 0.0
var _rush_ghost_timer: float = 0.0
var _powerup_fx_time: float = 0.0
var _bubble_popping: bool = false
var _rush_halo: AnimatedSprite2D = null
var _magnet_aura: AnimatedSprite2D = null
var _bubble_overlay: AnimatedSprite2D = null

var sticky_timer: float = 0.0
var _sticky_wiggle_cd: float = 0.0
var _sticky_last_wiggle_dir: int = 0
var _sticky_drip_timer: float = 0.0
var _sticky_shake_timer: float = 0.0
var _sticky_reapply_grace: float = 0.0

var sleepy_timer: float = 0.0
var _sleepy_wake_cd: float = 0.0
var _sleepy_last_dir: int = 0
var _sleepy_zzz_timer: float = 0.0
var _sleepy_shake_timer: float = 0.0
var _sleepy_bob_time: float = 0.0
var _sleepy_reapply_grace: float = 0.0

var _ice_zone_count: int = 0
var _ice_skid_sfx_cd: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _base_anim_scale: Vector2 = DEFAULT_SCALE

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var ceiling_left: RayCast2D = $CeilingCheckLeft
@onready var ceiling_right: RayCast2D = $CeilingCheckRight
@onready var belly_left: RayCast2D = $BellyCheckLeft
@onready var belly_right: RayCast2D = $BellyCheckRight
@onready var belly_front_high: RayCast2D = $BellyFrontHigh
@onready var belly_front_low: RayCast2D = $BellyFrontLow
@onready var cast_point: Marker2D = $CastPoint
@onready var crawl_wand_tip: Marker2D = $CrawlWandTip
@onready var charge_glow: AnimatedSprite2D = $CastPoint/ChargeGlow
@onready var foot_shadow: Polygon2D = $FootShadow
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 8.0
	_spawn_position = global_position
	GameState.last_safe_position = global_position
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		# Emily_Locomotion_Detailed_Spritesheet (4x4)
		{
			"name": "idle",
			"texture_path": "res://art/characters/Emily_Locomotion_Detailed_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [0, 1, 2, 3], "fps": 5.0, "loop": true,
		},
		{
			"name": "run",
			"texture_path": "res://art/characters/Emily_Locomotion_Detailed_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [4, 5, 6, 7, 8, 9, 10, 11], "fps": 13.0, "loop": true,
		},
		{
			"name": "skid",
			"texture_path": "res://art/characters/Emily_Locomotion_Detailed_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [12], "fps": 10.0, "loop": false,
		},
		{
			"name": "turnaround",
			"texture_path": "res://art/characters/Emily_Locomotion_Detailed_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [13], "fps": 12.0, "loop": false,
		},
		{
			"name": "crouch",
			"texture_path": "res://art/characters/Emily_Locomotion_Detailed_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [14], "fps": 6.0, "loop": false,
		},
		# Emily_Detailed_Crawl_Normalized (4x4, baseline aligned)
		{
			"name": "crawl_enter",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [0, 1, 2], "fps": 14.0, "loop": false,
		},
		{
			"name": "crawl_idle",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [3], "fps": 6.0, "loop": true,
		},
		{
			"name": "crawl_move",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [2, 3, 4, 6, 7], "fps": 9.5, "loop": true,
		},
		{
			"name": "belly_crawl_idle",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [8], "fps": 6.0, "loop": true,
		},
		{
			"name": "belly_crawl_move",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [8, 9, 10], "fps": 8.0, "loop": true,
		},
		{
			"name": "belly_crawl_rise",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [11], "fps": 12.0, "loop": false,
		},
		{
			"name": "crawl_cast",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [12, 14], "fps": 12.0, "loop": false,
		},
		{
			"name": "crawl_exit",
			"texture_path": "res://art/characters/Emily_Detailed_Crawl_Normalized.png",
			"cols": 4, "rows": 4, "indices": [15, 0], "fps": 14.0, "loop": false,
		},
		{
			"name": "look_up",
			"texture_path": "res://art/characters/Emily_Locomotion_Detailed_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [15], "fps": 6.0, "loop": false,
		},
		# Emily_Aerial_Combat_Spritesheet (4x4)
		{
			"name": "jump_takeoff",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [0], "fps": 14.0, "loop": false,
		},
		{
			"name": "jump_rise",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [1], "fps": 10.0, "loop": false,
		},
		{
			"name": "jump_apex",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [2], "fps": 10.0, "loop": false,
		},
		{
			"name": "fall",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [3], "fps": 10.0, "loop": false,
		},
		{
			"name": "land",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [4, 5], "fps": 14.0, "loop": false,
		},
		{
			"name": "cast_air",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [6, 7], "fps": 12.0, "loop": false,
		},
		{
			"name": "hurt",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [8, 9, 10, 11], "fps": 12.0, "loop": false,
		},
		{
			"name": "victory",
			"texture_path": "res://art/characters/Emily_Aerial_Combat_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [12, 13, 14, 15], "fps": 10.0, "loop": false,
		},
		# Emily_Spritesheet (4x4)
		{
			"name": "cast_ground",
			"texture_path": "res://art/characters/Emily_Spritesheet.png",
			"cols": 4, "rows": 4, "row": 3, "fps": 14.0, "loop": false,
		},
		# Emily_Broom_Transitions_Spritesheet (4x4) & Magic_Broom_And_Emily_Flying_Spritesheet (4x4)
		{
			"name": "broom_mount",
			"texture_path": "res://art/characters/Emily_Broom_Transitions_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [0, 1, 2, 3], "fps": 14.0, "loop": false,
		},
		{
			"name": "broom_climb",
			"texture_path": "res://art/characters/Emily_Broom_Transitions_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [4, 5, 6, 7], "fps": 10.0, "loop": true,
		},
		{
			"name": "broom_dive",
			"texture_path": "res://art/characters/Emily_Broom_Transitions_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [8, 9, 10, 11], "fps": 10.0, "loop": true,
		},
		{
			"name": "broom_dismount",
			"texture_path": "res://art/characters/Emily_Broom_Transitions_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [12, 13, 14, 15], "fps": 14.0, "loop": false,
		},
		{
			"name": "broom_fly",
			"texture_path": "res://art/characters/Magic_Broom_And_Emily_Flying_Spritesheet.png",
			"cols": 4, "rows": 4, "row": 1, "fps": 10.0, "loop": true,
		},
		{
			"name": "broom_boost",
			"texture_path": "res://art/characters/Magic_Broom_And_Emily_Flying_Spritesheet.png",
			"cols": 4, "rows": 4, "row": 3, "fps": 12.0, "loop": true,
		},
		# Emily_Action_Moves_Normalized (4x4, foot-baseline aligned)
		{
			"name": "dash_start",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [0], "fps": 14.0, "loop": false,
		},
		{
			"name": "dash_burst",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [1, 2], "fps": 14.0, "loop": true,
		},
		{
			"name": "dash_recover",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [3], "fps": 12.0, "loop": false,
		},
		{
			"name": "wall_grab",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [4], "fps": 12.0, "loop": false,
		},
		{
			"name": "wall_slide",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [5], "fps": 10.0, "loop": true,
		},
		{
			"name": "wall_jump",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [6], "fps": 12.0, "loop": false,
		},
		{
			"name": "wall_cast",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [7], "fps": 14.0, "loop": false,
		},
		{
			"name": "slide_start",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [8], "fps": 14.0, "loop": false,
		},
		{
			"name": "slide_loop",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [9, 10], "fps": 12.0, "loop": true,
		},
		{
			"name": "slide_recover",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [11], "fps": 12.0, "loop": false,
		},
		{
			"name": "double_jump",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [12], "fps": 12.0, "loop": false,
		},
		{
			"name": "flutter_start",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [13], "fps": 14.0, "loop": false,
		},
		{
			"name": "flutter_hover",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [14], "fps": 10.0, "loop": true,
		},
		{
			"name": "flutter_land",
			"texture_path": ACTION_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [15], "fps": 14.0, "loop": false,
		},
	])
	charge_glow.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "wand_charge",
			"texture_path": "res://art/items/Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.png",
			"cols": 4, "rows": 4, "row": 0, "fps": 10.0, "loop": true,
		},
		{
			"name": "wand_charge_ready",
			"texture_path": "res://art/items/Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [2, 3], "fps": 16.0, "loop": true,
		},
	])
	charge_glow.visible = false
	_setup_powerup_overlays()
	GameState.powerup_ended.connect(_on_powerup_ended)
	GameState.powerup_started.connect(_on_powerup_started_or_refreshed)
	GameState.powerup_refreshed.connect(_on_powerup_started_or_refreshed)
	GameState.upgrade_unlocked.connect(_on_upgrade_unlocked)
	_respawn_magic = RESPAWN_MAGIC_SCRIPT.new()
	_respawn_magic.name = "RespawnMagic"
	add_child(_respawn_magic)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)
	_enter_state(State.IDLE)
	broom_toggled.emit(false)


func _unhandled_input(event: InputEvent) -> void:
	if demo_mode or controls_locked or _is_respawning or state == State.RESPAWN_DESCEND or GameState.dialogue_active:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		if is_on_floor() and not is_flying and state != State.HURT and _can_stand_up():
			_enter_state(State.VICTORY)


func _physics_process(delta: float) -> void:
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _state_timer > 0.0:
		_state_timer = maxf(0.0, _state_timer - delta)
	if _hazard_cooldown > 0.0:
		_hazard_cooldown = maxf(0.0, _hazard_cooldown - delta)
	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	if _wall_coyote_timer > 0.0:
		_wall_coyote_timer = maxf(0.0, _wall_coyote_timer - delta)
	if _wall_jump_lock_timer > 0.0:
		_wall_jump_lock_timer = maxf(0.0, _wall_jump_lock_timer - delta)
	if _wall_cast_timer > 0.0:
		_wall_cast_timer = maxf(0.0, _wall_cast_timer - delta)
	if _bubble_hit_cd > 0.0:
		_bubble_hit_cd = maxf(0.0, _bubble_hit_cd - delta)
	if _double_jump_anim_timer > 0.0:
		_double_jump_anim_timer = maxf(0.0, _double_jump_anim_timer - delta)
	_sync_powerup_overlays(delta)

	if _dash_invuln_timer > 0.0:
		_dash_invuln_timer = maxf(0.0, _dash_invuln_timer - delta)
		if _invuln_timer <= 0.0:
			sprite.modulate = Color(1.18, 1.12, 1.38, 1.0) if _dash_invuln_timer > 0.0 else _get_base_modulate()

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		if _invuln_timer > 0.0:
			var blink_on := int(floor(_invuln_timer / 0.08)) % 2 == 0
			sprite.modulate.a = 0.45 if blink_on else 1.0
		else:
			sprite.modulate = _get_base_modulate()

	_update_sticky_honey(delta)

	if _post_respawn_sparkle_timer > 0.0:
		_post_respawn_sparkle_timer = maxf(0.0, _post_respawn_sparkle_timer - delta)
		if int(floor(_post_respawn_sparkle_timer / 0.16)) != int(floor((_post_respawn_sparkle_timer + delta) / 0.16)):
			_spawn_vfx("broom_sparkles", global_position + Vector2(randf_range(-8.0, 8.0), randf_range(-10.0, 10.0)), false, 0.10)

	if not _is_defeated and not _is_respawning and state != State.RESPAWN_DESCEND and not controls_locked and global_position.y > FALL_OUT_Y:
		respawn_from_hazard()
		return

	if state == State.RESPAWN_DESCEND:
		_update_respawn_descent(delta)
		return

	if controls_locked or GameState.dialogue_active:
		_cancel_charge()
		if _is_defeated and _defeated_in_hazard:
			velocity = Vector2.ZERO
			_play_anim("hurt")
			foot_shadow.visible = false
			sprite.position.y = 0.0
			sprite.rotation = 0.0
			return
		if is_flying:
			velocity = Vector2.ZERO
			_play_anim("broom_fly")
		else:
			velocity.x = 0.0
			if not is_on_floor():
				velocity.y = minf(MAX_FALL_SPEED, velocity.y + FALL_GRAVITY * delta)
			if _is_defeated:
				_play_anim("hurt")
			elif state == State.VICTORY:
				_play_anim("victory")
			elif needs_belly_crawl(false):
				_play_anim("belly_crawl_idle")
			elif not _can_stand_up():
				_play_anim("crawl_idle")
			else:
				_play_anim("idle")
		move_and_slide()
		_was_on_floor = is_on_floor()
		foot_shadow.visible = not is_flying and is_on_floor()
		sprite.position.y = 0.0
		sprite.rotation = 0.0
		return

	if _sleepy_reapply_grace > 0.0:
		_sleepy_reapply_grace = maxf(0.0, _sleepy_reapply_grace - delta)
	if _sleepy_wake_cd > 0.0:
		_sleepy_wake_cd = maxf(0.0, _sleepy_wake_cd - delta)
	if _sleepy_shake_timer > 0.0:
		_sleepy_shake_timer = maxf(0.0, _sleepy_shake_timer - delta)
	if _ice_skid_sfx_cd > 0.0:
		_ice_skid_sfx_cd = maxf(0.0, _ice_skid_sfx_cd - delta)

	if sleepy_timer > 0.0 and not demo_mode and not controls_locked and not GameState.dialogue_active and not _is_defeated:
		_update_sleepy_state(delta)
		return

	if demo_mode:
		_update_demo_ai(delta)

	# Timers for forgiving ground jumps & safe checkpoint
	if not is_flying:
		if is_on_floor():
			_coyote_timer = COYOTE_TIME
			_air_dash_available = true
			_air_jumps_left = 1 if GameState.has_springy_boots else 0
			_flutter_time_left = MAX_FLUTTER_TIME
			_wall_coyote_timer = 0.0
			GameState.recharge_magic(MAGIC_RECHARGE_RATE * delta)
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)
			_safe_ground_timer = 0.0

		if _read_jump_just_pressed():
			_jump_buffer_timer = JUMP_BUFFER_TIME
		else:
			_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	# Broom toggle (blocked if cramped under low ceiling)
	if _read_broom_just_pressed():
		try_toggle_broom()

	var dir := _read_move_axis()
	var dash_dir := _consume_dash_trigger(delta, dir)
	if dash_dir != 0 and _dash_cooldown <= 0.0 and not is_flying and state not in [State.HURT, State.VICTORY, State.RESPAWN_DESCEND, State.STARLIGHT_DASH, State.LOW_SLIDE]:
		if is_on_floor() and (_read_down_pressed() or not _can_stand_up()):
			_start_low_slide(dash_dir)
		elif is_on_floor() or _air_dash_available:
			_start_starlight_dash(dash_dir)

	var want_attack := _process_wand_charge(delta)

	match state:
		State.BROOM_MOUNT:
			velocity.x = move_toward(velocity.x, dir * FLY_SPEED * 0.5, FLY_ACCEL * delta)
			velocity.y = move_toward(velocity.y, -24.0, FLY_ACCEL * delta)
			sprite.position.y = 0.0
			sprite.rotation = 0.0

		State.BROOM_FLY:
			if demo_mode or GameState.has_powerup(GameState.TimedPowerup.STARLIGHT_RUSH):
				GameState.magic = GameState.max_magic
				GameState.magic_changed.emit(GameState.magic, GameState.max_magic)
			if not GameState.has_powerup(GameState.TimedPowerup.STARLIGHT_RUSH) and not GameState.drain_magic(MAGIC_DRAIN_RATE * delta):
				_enter_state(State.BROOM_DISMOUNT)
				broom_toggled.emit(false)
			else:
				var move_vec := _read_move_vector()
				var target_vel := move_vec * FLY_SPEED
				var rate := FLY_ACCEL if move_vec.length_squared() > 0.01 else FLY_FRICTION
				velocity = velocity.move_toward(target_vel, rate * delta)
				if absf(move_vec.x) > 0.05:
					_set_facing(1 if move_vec.x > 0.0 else -1)
				if want_attack:
					_shoot_star(false)

				_fly_time += delta
				var hover_weight := clampf(1.0 - velocity.length() / 28.0, 0.0, 1.0)
				sprite.position.y = sin(_fly_time * 4.5) * 2.0 * hover_weight
				sprite.rotation = lerpf(sprite.rotation, clampf(velocity.x / FLY_SPEED * 0.07, -0.07, 0.07), delta * 10.0)
				_update_broom_fly_anim()
				var audio_mgr := get_node_or_null("/root/AudioManager")
				if audio_mgr != null and audio_mgr.has_method("set_loop_pitch"):
					var target_pitch := 1.0
					if velocity.y > 25.0:
						target_pitch = 0.92
					elif velocity.y < -25.0 or absf(velocity.x) > 115.0:
						target_pitch = 1.14
					audio_mgr.set_loop_pitch("broom_hover_loop", target_pitch)

				_sparkle_timer -= delta
				if _sparkle_timer <= 0.0:
					_sparkle_timer = 0.18
					_spawn_vfx("broom_sparkles", global_position + Vector2(-14.0 * facing, 4.0), facing < 0, 0.10)

		State.BROOM_DISMOUNT:
			velocity.x = move_toward(velocity.x, dir * SPEED * _get_speed_mult() * 0.7, AIR_ACCEL * delta)
			velocity.y = minf(MAX_FALL_SPEED, velocity.y + FALL_GRAVITY * 0.75 * delta)
			sprite.position.y = 0.0
			sprite.rotation = 0.0

		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, AIR_FRICTION * delta)
			if not is_on_floor():
				velocity.y = minf(MAX_FALL_SPEED, velocity.y + FALL_GRAVITY * delta)
			sprite.position.y = 0.0
			sprite.rotation = 0.0

		State.VICTORY:
			velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
			if not is_on_floor():
				velocity.y = minf(MAX_FALL_SPEED, velocity.y + FALL_GRAVITY * delta)
			if absf(dir) > 0.05 or _jump_buffer_timer > 0.0 or want_attack:
				_handle_ground_actions(dir, want_attack, delta)

		State.CAST_GROUND:
			velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
			if not is_on_floor():
				velocity.y = minf(MAX_FALL_SPEED, velocity.y + FALL_GRAVITY * delta)
				_enter_state(State.FALL)
			elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and _can_stand_up():
				_start_jump()

		State.CAST_AIR:
			_apply_air_movement(dir, delta)
			if _jump_buffer_timer > 0.0 and _air_jumps_left > 0 and _can_stand_up():
				_start_double_jump()
			elif is_on_floor() and velocity.y >= 0.0:
				_enter_state(_landed_ceiling_state() if not _can_stand_up() else State.LAND)

		State.SKID:
			var skid_fric := ICE_SKID_FRICTION if (is_on_ice() and sticky_timer <= 0.0) else SKID_FRICTION
			velocity.x = move_toward(velocity.x, 0.0, skid_fric * delta)
			if is_on_ice() and _ice_skid_sfx_cd <= 0.0 and absf(velocity.x) > 35.0:
				_ice_skid_sfx_cd = 0.18
				_play_sfx("ice_skid", 0.06, -4.0)
				_spawn_vfx("run_dust", global_position + Vector2(6.0 * facing, 15.5), facing < 0, 0.10)
			if not is_on_floor():
				_enter_state(State.FALL)
			elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and _can_stand_up():
				_start_jump()
			elif want_attack:
				_start_ground_cast()
			elif absf(dir) <= 0.05 or signf(dir) == signf(velocity.x) or absf(velocity.x) <= 20.0:
				_pending_facing = 1 if dir > 0.0 else (-1 if dir < 0.0 else facing)
				if _pending_facing != facing:
					_set_facing(_pending_facing)
					_enter_state(State.TURNAROUND)
				else:
					_enter_state(State.RUN if absf(dir) > 0.05 else State.IDLE)

		State.TURNAROUND:
			velocity.x = move_toward(velocity.x, dir * SPEED * _get_speed_mult(), GROUND_ACCEL * delta)
			if not is_on_floor():
				_enter_state(State.FALL)
			elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and _can_stand_up():
				_start_jump()
			elif want_attack:
				_start_ground_cast()
			elif _state_timer <= 0.0:
				_enter_state(State.RUN if absf(dir) > 0.05 else State.IDLE)

		State.JUMP_TAKEOFF:
			_apply_air_movement(dir, delta)
			if want_attack:
				_start_air_cast()
			elif _jump_buffer_timer > 0.0 and _air_jumps_left > 0 and _can_stand_up():
				_start_double_jump()
			elif _state_timer <= 0.0:
				_enter_state(State.JUMP_RISE)

		State.JUMP_RISE, State.JUMP_APEX, State.FALL:
			_apply_air_movement(dir, delta)
			if want_attack:
				_start_air_cast()
			elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and velocity.y >= 0.0 and _can_stand_up():
				_start_jump()
			elif _jump_buffer_timer > 0.0 and _wall_coyote_timer > 0.0 and _can_stand_up():
				_start_wall_jump(_last_wall_normal)
			elif _jump_buffer_timer > 0.0 and _air_jumps_left > 0 and _can_stand_up():
				_start_double_jump()
			elif is_on_floor() and velocity.y >= 0.0:
				_enter_state(_landed_ceiling_state() if not _can_stand_up() else State.LAND)
			elif velocity.y > 25.0 and _flutter_time_left > 0.0 and _read_jump_pressed() and _can_stand_up():
				_enter_state(State.FLUTTER_HOVER)
			else:
				if absf(velocity.y) < 40.0:
					if state != State.JUMP_APEX:
						_enter_state(State.JUMP_APEX)
				elif velocity.y < 0.0:
					if state != State.JUMP_RISE:
						_enter_state(State.JUMP_RISE)
					elif _double_jump_anim_timer <= 0.0 and sprite.animation == "double_jump":
						_play_anim("jump_rise")
				else:
					if state != State.FALL:
						_enter_state(State.FALL)

		State.FLUTTER_HOVER:
			_flutter_time_left = maxf(0.0, _flutter_time_left - delta)
			sprite.position.y = 0.0
			sprite.rotation = 0.0
			velocity.y = minf(velocity.y + FALL_GRAVITY * 0.45 * delta, FLUTTER_MAX_FALL_SPEED)
			_last_air_vy = FLUTTER_MAX_FALL_SPEED
			if absf(dir) > 0.05:
				velocity.x = move_toward(velocity.x, dir * SPEED * _get_speed_mult(), AIR_ACCEL * delta)
				_set_facing(1 if dir > 0.0 else -1)
			else:
				velocity.x = move_toward(velocity.x, 0.0, AIR_FRICTION * delta)
			_play_anim("flutter_start" if _state_timer > 0.0 else "flutter_hover")
			_flutter_sparkle_timer -= delta
			if _flutter_sparkle_timer <= 0.0:
				_flutter_sparkle_timer = 0.14
				_spawn_vfx("broom_sparkles", global_position + Vector2(randf_range(-5.0, 5.0), 12.0), false, 0.085)
			if want_attack:
				_start_air_cast()
			elif _jump_buffer_timer > 0.0 and _wall_coyote_timer > 0.0 and _can_stand_up():
				_start_wall_jump(_last_wall_normal)
			elif _jump_buffer_timer > 0.0 and _air_jumps_left > 0 and _can_stand_up():
				_start_double_jump()
			elif is_on_floor() and velocity.y >= 0.0:
				_from_flutter_land = true
				_enter_state(_landed_ceiling_state() if not _can_stand_up() else State.LAND)
			elif not _read_jump_pressed() or _flutter_time_left <= 0.0:
				_enter_state(State.FALL)

		State.WALL_SLIDE:
			_air_dash_available = true
			_air_jumps_left = 1 if GameState.has_springy_boots else 0
			_flutter_time_left = MAX_FLUTTER_TIME
			_wall_coyote_timer = WALL_COYOTE_TIME
			_last_wall_normal = _wall_normal
			_update_wall_orientation(_wall_normal.x)
			velocity.x = -_wall_normal.x * 20.0
			velocity.y = minf(velocity.y + FALL_GRAVITY * 0.35 * delta, WALL_SLIDE_MAX_SPEED)
			sprite.position.y = 0.0
			sprite.rotation = 0.0
			if want_attack:
				_shoot_star(false)
				_wall_cast_timer = WALL_CAST_TIME
			if _wall_cast_timer > 0.0:
				_play_anim("wall_cast")
			elif _state_timer > 0.0:
				_play_anim("wall_grab")
			else:
				_play_anim("wall_slide")
			_wall_dust_timer -= delta
			if _wall_dust_timer <= 0.0:
				_wall_dust_timer = 0.18
				_spawn_vfx("run_dust", global_position + Vector2(-_wall_normal.x * 7.0, 6.0), _wall_normal.x < 0.0, 0.08)
			if _jump_buffer_timer > 0.0:
				_start_wall_jump(_wall_normal)
			elif is_on_floor():
				_enter_state(_landed_ceiling_state() if not _can_stand_up() else State.LAND)
			elif dir * _wall_normal.x > 0.15:
				_enter_state(State.FALL)

		State.WALL_JUMP:
			if _wall_jump_lock_timer > 0.0:
				sprite.position.y = 0.0
				sprite.rotation = 0.0
				if _read_jump_just_released() and velocity.y < -90.0:
					velocity.y *= 0.5
				var wgrav := RISE_GRAVITY if velocity.y < 0.0 else FALL_GRAVITY
				velocity.y = minf(MAX_FALL_SPEED, velocity.y + wgrav * delta)
				_last_air_vy = maxf(_last_air_vy, velocity.y)
				_update_wall_orientation(_last_wall_normal.x)
				_play_anim("wall_jump")
			else:
				_apply_air_movement(dir, delta)
			if want_attack:
				_start_air_cast()
			elif _jump_buffer_timer > 0.0 and _air_jumps_left > 0 and _can_stand_up() and _wall_jump_lock_timer <= 0.0:
				_start_double_jump()
			elif is_on_floor() and velocity.y >= 0.0:
				_enter_state(_landed_ceiling_state() if not _can_stand_up() else State.LAND)
			elif _wall_jump_lock_timer <= 0.0 and velocity.y >= -40.0:
				_enter_state(State.JUMP_APEX if absf(velocity.y) < 40.0 else State.FALL)

		State.STARLIGHT_DASH:
			_dash_timer -= delta
			velocity = Vector2(_dash_dir * DASH_SPEED, 0.0)
			sprite.position.y = 0.0
			sprite.rotation = 0.0
			var dash_elapsed := DASH_DURATION - _dash_timer
			if dash_elapsed < 0.03:
				_play_anim("dash_start")
			elif dash_elapsed < DASH_DURATION - 0.04:
				_play_anim("dash_burst")
			else:
				_play_anim("dash_recover")
			_dash_ghost_timer -= delta
			if _dash_ghost_timer <= 0.0:
				_dash_ghost_timer = 0.045
				_spawn_dash_afterimage()
			_dash_sparkle_timer -= delta
			if _dash_sparkle_timer <= 0.0:
				_dash_sparkle_timer = 0.045
				_spawn_vfx("broom_sparkles", global_position + Vector2(-10.0 * _dash_dir, randf_range(-6.0, 8.0)), _dash_dir < 0, 0.11)
			if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and _can_stand_up():
				_start_jump()
			elif _dash_timer <= 0.0:
				if is_on_floor():
					velocity.x = _dash_dir * SPEED * _get_speed_mult() * 0.85
					if needs_belly_crawl(false):
						_enter_state(State.BELLY_CRAWL)
					elif not _can_stand_up() or _read_down_pressed():
						_enter_state(State.CRAWL_MOVE)
					else:
						_enter_state(State.RUN if absf(dir) > 0.05 else State.IDLE)
				else:
					velocity.x = _dash_dir * SPEED * _get_speed_mult()
					_enter_state(State.FALL)

		State.LOW_SLIDE:
			if not is_on_floor():
				_enter_state(State.FALL)
			elif needs_belly_crawl(true):
				_enter_state(State.BELLY_CRAWL)
			elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and _can_stand_up():
				_start_jump()
			else:
				_slide_timer -= delta
				var slide_frac := clampf(1.0 - _slide_timer / LOW_SLIDE_DURATION, 0.0, 1.0)
				var slide_top := LOW_SLIDE_SPEED * (1.15 if (is_on_ice() and sticky_timer <= 0.0) else 1.0)
				velocity.x = _slide_dir * lerpf(slide_top, CRAWL_SPEED, slide_frac)
				sprite.position.y = 0.0
				sprite.rotation = 0.0
				var slide_elapsed := LOW_SLIDE_DURATION - _slide_timer
				if slide_elapsed < 0.045:
					_play_anim("slide_start")
				elif slide_elapsed < LOW_SLIDE_DURATION - 0.06 or not _can_stand_up():
					_play_anim("slide_loop")
				else:
					_play_anim("slide_recover")
				_slide_dust_timer -= delta
				if _slide_dust_timer <= 0.0:
					_slide_dust_timer = 0.075
					_spawn_vfx("run_dust", global_position + Vector2(-8.0 * _slide_dir, 15.5), _slide_dir < 0, 0.09)
				if _slide_timer <= 0.0:
					if needs_belly_crawl(false):
						_enter_state(State.BELLY_CRAWL)
					elif not _can_stand_up() or _read_down_pressed():
						_enter_state(State.CRAWL_MOVE if absf(dir) > 0.05 else State.CRAWL_IDLE)
					else:
						_enter_state(State.RUN if absf(dir) > 0.05 else State.IDLE)

		State.CRAWL_ENTER:
			_process_crawl_ground(dir, want_attack, delta)

		State.CRAWL_IDLE, State.CRAWL_MOVE:
			_process_crawl_ground(dir, want_attack, delta)

		State.BELLY_CRAWL:
			_process_belly_crawl(dir, want_attack, delta)

		State.BELLY_CRAWL_RISE:
			velocity.x = move_toward(velocity.x, dir * CRAWL_SPEED, GROUND_ACCEL * delta)
			if absf(dir) > 0.05:
				_set_facing(1 if dir > 0.0 else -1)
			if not is_on_floor():
				_enter_state(State.FALL)
			elif needs_belly_crawl(absf(dir) > 0.05):
				_enter_state(State.BELLY_CRAWL)
			elif want_attack:
				_start_crawl_cast()

		State.CRAWL_CAST:
			velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
			if not is_on_floor():
				velocity.y = minf(MAX_FALL_SPEED, velocity.y + FALL_GRAVITY * delta)
				_enter_state(State.FALL)

		State.CRAWL_EXIT:
			velocity.x = move_toward(velocity.x, dir * SPEED, GROUND_ACCEL * delta)
			if not is_on_floor():
				_enter_state(State.FALL)
			elif not _can_stand_up():
				_enter_state(State.BELLY_CRAWL if needs_belly_crawl(false) else State.CRAWL_IDLE)
			elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
				_start_jump()
			elif want_attack:
				_start_ground_cast()
			elif absf(dir) > 0.05:
				_set_facing(1 if dir > 0.0 else -1)
				_enter_state(State.RUN)

		State.IDLE, State.RUN, State.CROUCH, State.LOOK_UP, State.LAND:
			_handle_ground_actions(dir, want_attack, delta)

	move_and_slide()

	if not is_flying:
		if state == State.WALL_SLIDE:
			var still_wall := _get_valid_wall_normal()
			if still_wall == Vector2.ZERO:
				_enter_state(State.FALL)
			else:
				_wall_normal = still_wall
		elif state in [State.JUMP_RISE, State.JUMP_APEX, State.FALL, State.CAST_AIR, State.FLUTTER_HOVER, State.WALL_JUMP]:
			if not is_on_floor() and velocity.y > 0.0 and _wall_jump_lock_timer <= 0.0 and _can_stand_up():
				var wn := _get_valid_wall_normal()
				if wn != Vector2.ZERO and dir * (-wn.x) > 0.15:
					_wall_normal = wn
					_last_wall_normal = wn
					_enter_state(State.WALL_SLIDE)

		if is_on_floor() and not _is_standing_on_moving_platform():
			_safe_ground_timer += delta
			if _safe_ground_timer >= 0.15 and _can_stand_up():
				GameState.last_safe_position = global_position
		else:
			_safe_ground_timer = 0.0
		if not _was_on_floor and is_on_floor():
			if state in [State.JUMP_RISE, State.JUMP_APEX, State.FALL, State.CAST_AIR, State.FLUTTER_HOVER, State.WALL_JUMP]:
				_from_flutter_land = (state == State.FLUTTER_HOVER)
				_squash_scale = Vector2(1.14, 0.86)
				_enter_state(_landed_ceiling_state() if not _can_stand_up() else State.LAND)
	_was_on_floor = is_on_floor()
	foot_shadow.visible = not is_flying and is_on_floor()
	_squash_scale = _squash_scale.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
	sprite.scale = _base_anim_scale * _squash_scale
	if camera != null and "look_ahead_x" in camera:
		camera.look_ahead_x = 0.0 if demo_mode else float(facing) * 22.0


func _is_standing_on_moving_platform() -> bool:
	if not is_on_floor():
		return false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y < -0.5:
			var collider := col.get_collider()
			if collider is Node and collider.is_in_group("moving_platforms"):
				return true
	var kcol := move_and_collide(Vector2(0, 3.0), true)
	if kcol != null and kcol.get_normal().y < -0.5:
		var kcollider := kcol.get_collider()
		if kcollider is Node and kcollider.is_in_group("moving_platforms"):
			return true
	for plat in get_tree().get_nodes_in_group("moving_platforms"):
		if plat.has_method("has_rider") and plat.has_rider(self):
			return true
	return false


func _process_wand_charge(delta: float) -> bool:
	if state == State.HURT:
		_cancel_charge()
		return false

	var want_tap := false
	if _read_attack_just_pressed() and _attack_timer <= 0.0:
		want_tap = true
		_is_holding_attack = true
		_attack_held_time = 0.0
		_charge_ready = false
		_charge_sparkle_timer = 0.0

	if _is_holding_attack:
		var tip_pos := _get_active_cast_point().global_position
		charge_glow.global_position = tip_pos
		if _read_attack_pressed():
			_attack_held_time += delta
			var threshold := CHARGE_TIME_COMET if GameState.has_comet_wand else CHARGE_TIME_NORMAL
			if _attack_held_time >= CHARGE_START_DELAY:
				_stop_charge_fade()
				if not charge_glow.visible:
					charge_glow.visible = true
					charge_glow.rotation = 0.0
					charge_glow.modulate = Color(1.1, 1.05, 0.95, 0.95)
					charge_glow.play("wand_charge")
					_start_loop("wand_charge_loop", -9.0)
				if _attack_held_time >= threshold:
					_charge_ready = true
					if not _was_charge_ready:
						_was_charge_ready = true
						_charge_lock_flash = 0.14
						_stop_loop("wand_charge_loop", 0.06)
						_play_sfx("wand_charge_ready")
					if charge_glow.animation != "wand_charge_ready":
						charge_glow.play("wand_charge_ready")
					var rumble := Vector2(sin(_attack_held_time * 58.0) * 1.2, cos(_attack_held_time * 73.0) * 1.2)
					charge_glow.global_position = tip_pos + rumble
					var throb := CHARGE_BASE_SCALE * (1.2 + 0.14 * sin(_attack_held_time * 26.0))
					charge_glow.scale = Vector2(throb, throb)
					charge_glow.rotation += delta * 4.5
					var glow_pulse := 0.5 + 0.5 * sin(_attack_held_time * 32.0)
					var bright := 1.35 + 0.40 * glow_pulse
					charge_glow.modulate = Color(bright, bright * 0.94, 0.85 + 0.35 * glow_pulse, 1.0)
					_charge_sparkle_timer -= delta
					if _charge_sparkle_timer <= 0.0:
						_charge_sparkle_timer = 0.13
						var ang := _attack_held_time * 15.0
						var offset := Vector2(cos(ang), sin(ang)) * 9.0
						_spawn_vfx("broom_sparkles", tip_pos + offset, false, 0.08)
					if _charge_lock_flash > 0.0:
						_charge_lock_flash = maxf(0.0, _charge_lock_flash - delta)
					if _invuln_timer <= 0.0:
						if _charge_lock_flash > 0.0:
							var f := _charge_lock_flash / 0.14
							sprite.modulate = Color(1.0 + 0.85 * f, 1.0 + 0.7 * f, 1.0 + 0.25 * f, 1.0)
						else:
							var pulse := 1.0 + 0.18 * (0.5 + 0.5 * sin(_attack_held_time * 18.0))
							sprite.modulate = Color(pulse, pulse * 0.96, 0.85, 1.0)
				else:
					var frac := clampf((_attack_held_time - CHARGE_START_DELAY) / (threshold - CHARGE_START_DELAY), 0.0, 1.0)
					_set_loop_pitch("wand_charge_loop", lerpf(0.85, 1.35, frac))
					var s := CHARGE_BASE_SCALE * lerpf(0.2, 1.2, frac)
					charge_glow.scale = Vector2(s, s)
					charge_glow.rotation += delta * 2.5
					charge_glow.modulate = Color(1.15, 1.1, 0.9, lerpf(0.7, 1.0, frac))
					_charge_sparkle_timer -= delta
					if _charge_sparkle_timer <= 0.0:
						_charge_sparkle_timer = 0.15
						var ang := _attack_held_time * 11.0
						var offset := Vector2(cos(ang), sin(ang)) * 7.0
						_spawn_vfx("broom_sparkles", tip_pos + offset, false, 0.075)
		else:
			if _charge_ready:
				_cancel_charge(true)
				_shoot_star(true)
				_play_sfx("wand_comet_release")
				GameState.rumble(0.35, 0.55, 0.12)
				if camera != null and camera.has_method("shake"):
					camera.shake(2.0, 0.12)
				if not is_flying:
					if state == State.WALL_SLIDE:
						_wall_cast_timer = WALL_CAST_TIME
					elif _is_in_crawl_state() or state == State.CROUCH or not _can_stand_up():
						_enter_state(State.CRAWL_CAST)
					else:
						_enter_state(State.CAST_GROUND if is_on_floor() else State.CAST_AIR)
			else:
				_cancel_charge(false)
	elif charge_glow.visible:
		charge_glow.global_position = _get_active_cast_point().global_position

	return want_tap


func _stop_charge_fade() -> void:
	if _charge_fade_tween and _charge_fade_tween.is_valid():
		_charge_fade_tween.kill()
		_charge_fade_tween = null


func _cancel_charge(instant: bool = true) -> void:
	_stop_loop("wand_charge_loop", 0.08)
	_is_holding_attack = false
	_attack_held_time = 0.0
	_charge_ready = false
	_was_charge_ready = false
	_charge_lock_flash = 0.0
	if _invuln_timer <= 0.0:
		sprite.modulate = _get_base_modulate()
	if instant or not charge_glow.visible:
		_stop_charge_fade()
		charge_glow.visible = false
		charge_glow.rotation = 0.0
		charge_glow.stop()
	else:
		_stop_charge_fade()
		_charge_fade_tween = create_tween()
		_charge_fade_tween.set_parallel(true)
		_charge_fade_tween.tween_property(charge_glow, "scale", Vector2.ZERO, 0.10)
		_charge_fade_tween.tween_property(charge_glow, "modulate:a", 0.0, 0.10)
		_charge_fade_tween.chain().tween_callback(func() -> void:
			charge_glow.visible = false
			charge_glow.rotation = 0.0
			charge_glow.stop()
		)


func _handle_ground_actions(dir: float, want_attack: bool, delta: float) -> void:
	if not is_on_floor():
		sprite.position.y = 0.0
		sprite.rotation = 0.0
		_enter_state(State.FALL)
		return

	var forced_crouch := not _can_stand_up()
	if _read_down_pressed() and _read_jump_just_pressed() and _try_drop_through_platform():
		return
	var holding_down := _read_down_pressed() or forced_crouch

	if holding_down:
		if needs_belly_crawl(absf(dir) > 0.05):
			_enter_state(State.BELLY_CRAWL)
		else:
			_enter_state(State.CRAWL_ENTER)
		return

	sprite.position.y = 0.0
	sprite.rotation = 0.0

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		_start_jump()
		return

	if want_attack:
		_start_ground_cast()
		return

	if absf(dir) > 0.05:
		var input_sign := 1 if dir > 0.0 else -1
		if absf(velocity.x) >= SKID_MIN_SPEED and signf(velocity.x) != float(input_sign):
			_pending_facing = input_sign
			_enter_state(State.SKID)
			return
		var g_accel := ICE_ACCEL if (is_on_ice() and sticky_timer <= 0.0) else GROUND_ACCEL
		velocity.x = move_toward(velocity.x, dir * SPEED * _get_speed_mult(), g_accel * delta)
		_set_facing(input_sign)
		if state != State.RUN:
			_enter_state(State.RUN)
	else:
		var g_fric := ICE_FRICTION if (is_on_ice() and sticky_timer <= 0.0) else GROUND_FRICTION
		velocity.x = move_toward(velocity.x, 0.0, g_fric * delta)
		if state == State.LAND:
			return
		if absf(velocity.x) < 12.0 and _read_up_pressed():
			if state != State.LOOK_UP:
				_enter_state(State.LOOK_UP)
			return
		if state != State.IDLE:
			_enter_state(State.IDLE)


func _apply_air_movement(dir: float, delta: float) -> void:
	sprite.position.y = 0.0
	sprite.rotation = 0.0

	if _read_jump_just_released() and velocity.y < -90.0:
		velocity.y *= 0.5

	var grav := RISE_GRAVITY if velocity.y < 0.0 else FALL_GRAVITY
	if absf(velocity.y) < 48.0:
		grav *= 0.65
	velocity.y = minf(MAX_FALL_SPEED, velocity.y + grav * delta)
	_last_air_vy = maxf(_last_air_vy, velocity.y)

	if absf(dir) > 0.05:
		velocity.x = move_toward(velocity.x, dir * SPEED * _get_speed_mult(), AIR_ACCEL * delta)
		_set_facing(1 if dir > 0.0 else -1)
	else:
		velocity.x = move_toward(velocity.x, 0.0, AIR_FRICTION * delta)


func _process_crawl_ground(dir: float, want_attack: bool, delta: float) -> void:
	sprite.position.y = 0.0
	sprite.rotation = 0.0
	if not is_on_floor():
		_enter_state(State.FALL)
		return

	if needs_belly_crawl(absf(dir) > 0.05):
		_enter_state(State.BELLY_CRAWL)
		return

	if want_attack:
		_start_crawl_cast()
		return

	var forced_crouch := not _can_stand_up()
	if _read_down_pressed() and _read_jump_just_pressed() and _try_drop_through_platform():
		return
	var holding_down := _read_down_pressed() or forced_crouch
	if not holding_down:
		if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
			_start_jump()
		else:
			_enter_state(State.CRAWL_EXIT)
		return

	if absf(dir) > 0.05:
		var input_sign := 1 if dir > 0.0 else -1
		var crawl_spd := CRAWL_SPEED * (STICKY_SPEED_MULT if sticky_timer > 0.0 else 1.0)
		velocity.x = move_toward(velocity.x, dir * crawl_spd, GROUND_ACCEL * delta)
		_set_facing(input_sign)
		if state != State.CRAWL_ENTER and state != State.CRAWL_MOVE:
			_enter_state(State.CRAWL_MOVE)
		if state == State.CRAWL_MOVE:
			_crawl_dust_timer -= delta
			if _crawl_dust_timer <= 0.0:
				_crawl_dust_timer = 0.28
				_spawn_vfx("run_dust", global_position + Vector2(-7.0 * facing, 15.0), facing < 0, 0.066)
				_play_random_sfx(["crawl_step_1", "crawl_step_2"], 0.08)
	else:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		if state != State.CRAWL_ENTER and state != State.CRAWL_IDLE:
			_enter_state(State.CRAWL_IDLE)


func _process_belly_crawl(dir: float, want_attack: bool, delta: float) -> void:
	sprite.position.y = 0.0
	sprite.rotation = 0.0
	if not is_on_floor():
		_enter_state(State.FALL)
		return

	if want_attack:
		_start_crawl_cast()
		return

	if absf(dir) > 0.05:
		var input_sign := 1 if dir > 0.0 else -1
		var belly_spd := BELLY_CRAWL_SPEED * (STICKY_SPEED_MULT if sticky_timer > 0.0 else 1.0)
		velocity.x = move_toward(velocity.x, dir * belly_spd, GROUND_ACCEL * delta)
		_set_facing(input_sign)
		_play_anim("belly_crawl_move")
		_belly_slide_timer -= delta
		if _belly_slide_timer <= 0.0:
			_belly_slide_timer = 0.34
			_play_sfx("belly_slide", 0.07)
	else:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		_belly_slide_timer = 0.08
		_play_anim("belly_crawl_idle")

	if not needs_belly_crawl(absf(dir) > 0.05):
		_enter_state(State.BELLY_CRAWL_RISE)


func can_stand_up() -> bool:
	ceiling_left.force_raycast_update()
	ceiling_right.force_raycast_update()
	return not ceiling_left.is_colliding() and not ceiling_right.is_colliding()


func _can_stand_up() -> bool:
	return can_stand_up()


func needs_belly_crawl(check_ahead: bool = true) -> bool:
	belly_left.force_raycast_update()
	belly_right.force_raycast_update()
	if belly_left.is_colliding() or belly_right.is_colliding():
		return true
	if check_ahead:
		belly_front_high.force_raycast_update()
		belly_front_low.force_raycast_update()
		if belly_front_high.is_colliding() and not belly_front_low.is_colliding():
			return true
	return false


func _is_in_crawl_state() -> bool:
	return state in [
		State.CRAWL_ENTER,
		State.CRAWL_IDLE,
		State.CRAWL_MOVE,
		State.BELLY_CRAWL,
		State.BELLY_CRAWL_RISE,
		State.CRAWL_CAST,
	]


func _landed_ceiling_state() -> State:
	if needs_belly_crawl(false):
		return State.BELLY_CRAWL
	return State.CRAWL_IDLE


func _get_active_cast_point() -> Marker2D:
	if _is_in_crawl_state() or state == State.CROUCH:
		return crawl_wand_tip
	return cast_point


func _set_hitbox_mode(mode: String) -> void:
	if _hitbox_mode == mode:
		return
	_hitbox_mode = mode
	var rect := collision_shape.shape as RectangleShape2D
	if rect == null:
		return
	match mode:
		"belly":
			rect.size = Vector2(18, 12)
			collision_shape.position = Vector2(0, 9.0)
		"crawl":
			rect.size = Vector2(16, 17)
			collision_shape.position = Vector2(0, 6.5)
		_:
			rect.size = Vector2(14, 30)
			collision_shape.position = Vector2(0, 0.0)


func _exit_tree() -> void:
	_stop_loop("broom_hover_loop", 0.0)
	_stop_loop("wand_charge_loop", 0.0)


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, 1.0)


func _play_random_sfx(sfx_names: Array, pitch_jitter: float = 0.08, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_random_sfx"):
		audio_mgr.play_random_sfx(sfx_names, pitch_jitter, volume_db)


func _start_loop(loop_id: String, volume_db: float = -10.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("start_loop"):
		audio_mgr.start_loop(loop_id, volume_db)


func _set_loop_pitch(loop_id: String, pitch: float) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("set_loop_pitch"):
		audio_mgr.set_loop_pitch(loop_id, pitch)


func _stop_loop(loop_id: String, fade_out: float = 0.12) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("stop_loop"):
		audio_mgr.stop_loop(loop_id, fade_out)


func _start_jump() -> void:
	if not _can_stand_up():
		return
	_last_air_vy = 0.0
	_double_jump_anim_timer = 0.0
	velocity.y = JUMP_VELOCITY * (STICKY_JUMP_VEL_MULT if sticky_timer > 0.0 else 1.0)
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	_squash_scale = Vector2(0.88, 1.14)
	_play_sfx("jump", 0.04)
	_enter_state(State.JUMP_TAKEOFF)


func _try_drop_through_platform() -> bool:
	var kcol := move_and_collide(Vector2(0.0, 3.0), true)
	if kcol == null:
		return false
	var collider := kcol.get_collider()
	if collider is Node:
		var cnode := collider as Node
		var is_one_way_lift: bool = cnode.is_in_group("moving_platforms")
		var is_gift_top: bool = cnode.get_parent() != null and String(cnode.get_parent().name).begins_with("GiftTrampoline")
		if is_one_way_lift or is_gift_top:
			position.y += 4.0
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			_enter_state(State.FALL)
			return true
	return false


func _start_double_jump() -> void:
	if not _can_stand_up() or _air_jumps_left <= 0:
		return
	_air_jumps_left = maxi(0, _air_jumps_left - 1)
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	_last_air_vy = 0.0
	_flutter_time_left = MAX_FLUTTER_TIME
	_double_jump_anim_timer = 0.24
	velocity.y = DOUBLE_JUMP_VELOCITY
	_squash_scale = Vector2(0.88, 1.14)
	_play_sfx("double_jump", 0.04)
	_spawn_vfx("broom_sparkles", global_position + Vector2(0.0, 14.0), false, 0.13)
	_enter_state(State.JUMP_RISE)
	_play_anim("double_jump")


func _start_ground_cast() -> void:
	_shoot_star(false)
	_enter_state(State.CAST_GROUND)


func _start_crawl_cast() -> void:
	_shoot_star(false)
	_enter_state(State.CRAWL_CAST)


func _start_air_cast() -> void:
	_shoot_star(false)
	_enter_state(State.CAST_AIR)


func _enter_state(new_state: State) -> void:
	state = new_state
	match new_state:
		State.BELLY_CRAWL:
			_set_hitbox_mode("belly")
		State.CRAWL_CAST:
			_set_hitbox_mode("belly" if needs_belly_crawl(false) else "crawl")
		State.CROUCH, State.CRAWL_ENTER, State.CRAWL_IDLE, State.CRAWL_MOVE, State.BELLY_CRAWL_RISE, State.LOW_SLIDE:
			_set_hitbox_mode("crawl")
		State.FALL, State.CAST_AIR, State.FLUTTER_HOVER, State.WALL_JUMP:
			if not _can_stand_up():
				_set_hitbox_mode("belly" if needs_belly_crawl(false) else "crawl")
			else:
				_set_hitbox_mode("stand")
		_:
			_set_hitbox_mode("stand")

	match new_state:
		State.IDLE:
			_play_anim("idle")
		State.RUN:
			_play_anim("run")
		State.SKID:
			_play_anim("skid")
			_play_sfx("skid", 0.06)
			_spawn_vfx("run_dust", global_position + Vector2(6.0 * facing, 15.5), facing < 0, 0.13)
		State.TURNAROUND:
			_state_timer = 0.08
			_play_anim("turnaround")
		State.CROUCH:
			_play_anim("crouch")
		State.CRAWL_ENTER:
			_crawl_dust_timer = 0.14
			_play_anim("crawl_enter")
		State.CRAWL_IDLE:
			_play_anim("crawl_idle")
		State.CRAWL_MOVE:
			_crawl_dust_timer = 0.10
			_play_anim("crawl_move")
		State.BELLY_CRAWL:
			_belly_slide_timer = 0.10
			_play_anim("belly_crawl_move" if absf(velocity.x) > 5.0 else "belly_crawl_idle")
		State.BELLY_CRAWL_RISE:
			_play_anim("belly_crawl_rise")
		State.CRAWL_CAST:
			_play_anim("crawl_cast")
		State.CRAWL_EXIT:
			_play_anim("crawl_exit")
		State.LOOK_UP:
			_play_anim("look_up")
		State.JUMP_TAKEOFF:
			_state_timer = 0.055
			_play_anim("jump_takeoff")
			_spawn_vfx("jump_dust", global_position + Vector2(0.0, 15.5), false, 0.14)
		State.JUMP_RISE:
			_play_anim("double_jump" if _double_jump_anim_timer > 0.0 else "jump_rise")
		State.JUMP_APEX:
			_play_anim("jump_apex")
		State.FALL:
			_play_anim("fall")
		State.LAND:
			if _from_flutter_land:
				_play_anim("flutter_land")
				_from_flutter_land = false
			else:
				_play_anim("land")
			var land_db := lerpf(-8.0, 0.0, clampf(_last_air_vy / 380.0, 0.0, 1.0))
			_last_air_vy = 0.0
			_play_sfx("land", 0.05, land_db)
			_spawn_vfx("land_dust", global_position + Vector2(0.0, 15.5), false, 0.14)
		State.WALL_SLIDE:
			_state_timer = 0.06
			_wall_dust_timer = 0.08
			_wall_cast_timer = 0.0
			velocity.y = minf(velocity.y, WALL_SLIDE_MAX_SPEED)
			_update_wall_orientation(_wall_normal.x)
			_play_anim("wall_grab")
		State.WALL_JUMP:
			_update_wall_orientation(_last_wall_normal.x)
			_play_anim("wall_jump")
		State.STARLIGHT_DASH:
			_play_anim("dash_start")
		State.LOW_SLIDE:
			_play_anim("slide_start")
		State.FLUTTER_HOVER:
			_state_timer = 0.14
			_flutter_sparkle_timer = 0.04
			_play_sfx("flutter_hover", 0.05, -2.0)
			_play_anim("flutter_start")
		State.CAST_GROUND:
			_play_anim("cast_ground")
		State.CAST_AIR:
			_play_anim("cast_air")
		State.HURT:
			_cancel_charge()
			_play_anim("hurt")
		State.VICTORY:
			_play_anim("victory")
		State.BROOM_MOUNT:
			_play_anim("broom_mount")
			_play_sfx("broom_mount")
			_start_loop("broom_hover_loop", -10.0)
			_spawn_vfx("broom_sparkles", global_position + Vector2(-12.0 * facing, 6.0), facing < 0, 0.12)
		State.BROOM_FLY:
			_sparkle_timer = 0.12
			_update_broom_fly_anim()
		State.BROOM_DISMOUNT:
			_stop_loop("broom_hover_loop", 0.14)
			_play_sfx("broom_dismount")
			_play_anim("broom_dismount")
			_spawn_vfx("broom_sparkles", global_position + Vector2(-10.0 * facing, 6.0), facing < 0, 0.12)


func _update_broom_fly_anim() -> void:
	if velocity.y < -25.0:
		_play_anim("broom_climb")
	elif velocity.y > 25.0:
		_play_anim("broom_dive")
	elif absf(velocity.x) > 115.0:
		_play_anim("broom_boost")
	else:
		_play_anim("broom_fly")


func _play_anim(anim_name: String) -> void:
	if sprite.animation != anim_name:
		sprite.play(anim_name)
	var layout: Dictionary = ANIM_LAYOUT.get(anim_name, { "scale": DEFAULT_SCALE, "offset_y": -37.0 })
	_base_anim_scale = layout["scale"]
	sprite.scale = _base_anim_scale * _squash_scale
	sprite.offset.y = layout["offset_y"]


func _set_facing(new_facing: int) -> void:
	facing = 1 if new_facing >= 0 else -1
	sprite.flip_h = facing < 0
	cast_point.position.x = absf(cast_point.position.x) * facing
	crawl_wand_tip.position.x = absf(crawl_wand_tip.position.x) * facing
	belly_front_high.target_position.x = absf(belly_front_high.target_position.x) * facing
	belly_front_low.target_position.x = absf(belly_front_low.target_position.x) * facing


func _shoot_star(charged: bool = false) -> void:
	var has_spread := GameState.has_powerup(GameState.TimedPowerup.TRIPLE_SPREAD)
	_attack_timer = ATTACK_COOLDOWN * (0.80 if has_spread else 1.0)
	if not charged:
		_play_sfx("wand_tap", 0.06)
	var parent := get_parent() if demo_mode and get_parent() else (get_tree().current_scene if get_tree().current_scene else get_parent())
	var spawn_pos := _get_active_cast_point().global_position
	var angles: Array = [-15.0, 0.0, 15.0] if (has_spread and not charged) else [0.0]
	for angle_val in angles:
		var angle_deg := float(angle_val)
		var bolt := PROJECTILE_SCENE.instantiate()
		var dir_vec := Vector2(facing, 0).rotated(deg_to_rad(angle_deg))
		bolt.configure(dir_vec, charged, charged and has_spread)
		bolt.global_position = spawn_pos
		parent.call_deferred("add_child", bolt)


func _spawn_vfx(anim_name: String, world_pos: Vector2, flip_left: bool = false, vfx_scale: float = 0.14) -> void:
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = world_pos
	var parent := get_parent() if demo_mode and get_parent() else (get_tree().current_scene if get_tree().current_scene else get_parent())
	if parent == null:
		vfx.free()
		return
	parent.add_child(vfx)
	vfx.setup(anim_name, flip_left, vfx_scale)


func trigger_victory_pose() -> void:
	_enter_state(State.VICTORY)
	_spawn_vfx("broom_sparkles", global_position + Vector2(0.0, -8.0), false, 0.16)


func try_toggle_broom() -> bool:
	if controls_locked or GameState.dialogue_active or _is_defeated or _is_respawning or state in [State.HURT, State.RESPAWN_DESCEND]:
		return false
	if state in [State.BROOM_MOUNT, State.BROOM_FLY]:
		if not is_on_floor():
			_coyote_timer = COYOTE_TIME
			_air_jumps_left = 1 if GameState.has_springy_boots else 0
			_flutter_time_left = MAX_FLUTTER_TIME
			_air_dash_available = true
		_enter_state(State.BROOM_DISMOUNT)
		broom_toggled.emit(false)
		return true
	if state != State.BROOM_DISMOUNT and GameState.has_broom and GameState.magic >= MIN_MAGIC_TO_FLY and _can_stand_up():
		clear_sticky_honey(true)
		_enter_state(State.BROOM_MOUNT)
		broom_toggled.emit(true)
		return true
	return false


func play_stage_clear_pose() -> void:
	controls_locked = true
	_cancel_charge()
	_stop_loop("broom_hover_loop", 0.05)
	_stop_loop("wand_charge_loop", 0.05)
	velocity.x = 0.0
	if not is_flying and _can_stand_up():
		_enter_state(State.VICTORY)


func take_damage(amount: int = 1, from_x: float = 0.0, attacker: Node = null) -> void:
	if demo_mode:
		if _invuln_timer <= 0.0 and not is_flying:
			_invuln_timer = 0.8
			velocity.y = -180.0
			_spawn_vfx("broom_sparkles", global_position, false, 0.14)
		return
	if _is_defeated or _is_respawning or state == State.RESPAWN_DESCEND or _invuln_timer > 0.0 or _dash_invuln_timer > 0.0 or controls_locked or GameState.dialogue_active:
		return
	if GameState.has_powerup(GameState.TimedPowerup.BUBBLE_SHIELD):
		if _bubble_hit_cd > 0.0:
			return
		_bubble_hit_cd = BUBBLE_HIT_COOLDOWN
		if attacker != null and attacker.has_method("apply_bubble_bounce"):
			attacker.apply_bubble_bounce(global_position.x)
		if not is_on_floor() and not is_flying:
			var push_dir := signf(global_position.x - from_x)
			if is_zero_approx(push_dir):
				push_dir = -float(facing)
			velocity = Vector2(push_dir * 95.0, -165.0)
		_play_sfx("bubble_bounce", 0.06)
		GameState.rumble(0.25, 0.25, 0.08)
		_spawn_vfx("broom_sparkles", global_position, false, 0.15)
		if _bubble_overlay != null:
			_bubble_overlay.modulate = Color(1.6, 1.6, 1.8, 1.0)
		GameState.consume_bubble_hit()
		return
	var outcome := GameState.damage_player(amount)
	clear_sleepy(true)
	_invuln_timer = 1.0

	if outcome == "golden_popped":
		_play_sfx("golden_shield_pop")
		sprite.modulate = Color(1.0, 0.92, 0.45, 1.0)
		_spawn_vfx("broom_sparkles", global_position, false, 0.15)
		if camera != null and camera.has_method("shake"):
			camera.shake(2.5, 0.14)
	else:
		_play_sfx("emily_hurt")
		sprite.modulate = Color(1.0, 0.35, 0.35, 1.0)
		if camera != null and camera.has_method("shake"):
			camera.shake(2.0, 0.12)
	GameState.rumble(0.45, 0.75, 0.18)

	if not is_flying:
		var push_dir := signf(global_position.x - from_x)
		if is_zero_approx(push_dir):
			push_dir = -float(facing)
		velocity = Vector2(push_dir * 140.0, -140.0)

	if outcome == "defeated":
		_handle_defeat(false)
	elif not is_flying:
		_enter_state(State.HURT)


func set_checkpoint(pos: Vector2) -> void:
	_spawn_position = pos


func respawn_from_hazard() -> void:
	if demo_mode:
		var safe_demo := GameState.last_safe_position
		if safe_demo == Vector2.ZERO:
			safe_demo = _spawn_position
		global_position = safe_demo
		velocity = Vector2.ZERO
		if is_flying:
			broom_toggled.emit(false)
		_enter_state(State.IDLE)
		return
	if _is_defeated or _is_respawning or state == State.RESPAWN_DESCEND or _hazard_cooldown > 0.0:
		return
	_hazard_cooldown = 0.45
	var outcome := GameState.damage_player(2)
	_invuln_timer = 1.2
	_cancel_charge()
	_stop_loop("broom_hover_loop", 0.05)
	_stop_loop("wand_charge_loop", 0.05)
	_play_sfx("golden_shield_pop" if outcome == "golden_popped" else "emily_hurt")
	sprite.modulate = Color(1.0, 0.92, 0.45, 1.0) if outcome == "golden_popped" else Color(1.0, 0.35, 0.35, 1.0)
	if camera != null and camera.has_method("shake"):
		camera.shake(2.2, 0.14)
	GameState.rumble(0.45, 0.75, 0.18)
	if outcome == "defeated":
		_handle_defeat(true)
	else:
		_is_respawning = true
		controls_locked = true
		visible = false
		velocity = Vector2.ZERO
		if is_flying:
			broom_toggled.emit(false)
		await get_tree().create_timer(0.32, false).timeout
		if not is_inside_tree():
			_is_respawning = false
			controls_locked = false
			visible = true
			return
		var safe := GameState.last_safe_position
		if safe == Vector2.ZERO:
			safe = _spawn_position
		_begin_respawn_descent(safe)


func _handle_defeat(from_hazard: bool) -> void:
	if _is_defeated:
		return
	sticky_timer = 0.0
	sleepy_timer = 0.0
	_ice_zone_count = 0
	_is_defeated = true
	_defeated_in_hazard = from_hazard
	controls_locked = true
	_invuln_timer = 1.6
	_cancel_charge()
	_stop_loop("broom_hover_loop", 0.05)
	_stop_loop("wand_charge_loop", 0.05)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_jingle"):
		audio_mgr.play_jingle("jingle_defeat", -2.0, -28.0)
	if from_hazard:
		velocity = Vector2.ZERO
		visible = false
	elif not is_flying:
		_enter_state(State.HURT)
	await get_tree().create_timer(1.35).timeout
	if not is_inside_tree():
		return
	_respawn(_spawn_position)


func _respawn(target_pos: Vector2) -> void:
	_stop_loop("broom_hover_loop", 0.05)
	_stop_loop("wand_charge_loop", 0.05)
	_is_defeated = false
	_defeated_in_hazard = false
	GameState.health = GameState.max_health
	GameState.magic = GameState.max_magic
	GameState.health_changed.emit(GameState.health, GameState.max_health, GameState.has_golden_heart)
	GameState.magic_changed.emit(GameState.magic, GameState.max_magic)
	_begin_respawn_descent(target_pos)


func _begin_respawn_descent(target_pos: Vector2) -> void:
	sticky_timer = 0.0
	sleepy_timer = 0.0
	_ice_zone_count = 0
	_is_respawning = false
	controls_locked = false
	visible = true
	sprite.position.x = 0.0
	sprite.modulate = Color.WHITE
	_cancel_charge()
	_stop_loop("broom_hover_loop", 0.05)
	_stop_loop("wand_charge_loop", 0.05)

	var start_y := target_pos.y - RESPAWN_DROP_HEIGHT
	if camera != null:
		start_y = maxf(start_y, float(camera.limit_top) + 20.0)
	_respawn_target = target_pos
	_respawn_start = Vector2(target_pos.x, start_y)
	_respawn_progress = 0.0
	_respawn_sparkle_timer = 0.0

	global_position = _respawn_start
	velocity = Vector2.ZERO
	if is_flying:
		broom_toggled.emit(false)
	collision_mask = 0
	_invuln_timer = RESPAWN_DESCEND_DURATION + RESPAWN_POST_INVULN
	if _respawn_magic != null:
		_respawn_magic.activate(_respawn_target.y - _respawn_start.y)
	_play_sfx("cube_star_release", 0.0, -3.5)
	_play_sfx("cube_star_fly", 0.0, -7.5)
	_spawn_vfx("starlight_portal", _respawn_start, false, 0.16)
	_enter_state(State.RESPAWN_DESCEND)


func _update_respawn_descent(delta: float) -> void:
	_cancel_charge()
	_respawn_progress = minf(1.0, _respawn_progress + delta / RESPAWN_DESCEND_DURATION)
	var eased := 1.0 - pow(1.0 - _respawn_progress, 2.2)
	var dir := _read_move_axis()
	if absf(dir) > 0.1:
		_set_facing(1 if dir > 0.0 else -1)

	var next_x := clampf(
		global_position.x + dir * RESPAWN_STEER_SPEED * delta,
		_respawn_target.x - RESPAWN_MAX_STEER_X,
		_respawn_target.x + RESPAWN_MAX_STEER_X
	)
	var next_y := lerpf(_respawn_start.y, _respawn_target.y, eased)
	global_position = Vector2(next_x, next_y)
	velocity = Vector2.ZERO
	_was_on_floor = false
	foot_shadow.visible = false
	_play_anim("jump_apex")

	# Weightless levitation bob + warm starlight shimmer inside fairy bubble
	var fx_t := _respawn_progress * RESPAWN_DESCEND_DURATION
	sprite.position.y = sin(fx_t * 6.5) * 1.2
	sprite.rotation = 0.0
	var shimmer := 1.0 + 0.16 * (0.5 + 0.5 * sin(fx_t * 9.0))
	sprite.modulate = Color(shimmer, shimmer * 0.96, 1.0 + 0.12 * (shimmer - 1.0), sprite.modulate.a)

	if _respawn_magic != null:
		_respawn_magic.update_fx(delta, _respawn_progress, _respawn_target.y - global_position.y)

	# Allow Wonder Boy-style early hop-off in the final stretch if spot is clear
	if _respawn_progress >= 0.55 and _read_jump_just_pressed():
		collision_mask = 1
		var spot_clear := not test_move(global_transform, Vector2.ZERO) and not test_move(global_transform, Vector2(0.0, -14.0))
		if spot_clear:
			_finish_respawn_descent(true)
			return
		collision_mask = 0

	if _respawn_progress >= 1.0:
		collision_mask = 1
		if test_move(global_transform, Vector2.ZERO):
			global_position.x = _respawn_target.x
		global_position.y = _respawn_target.y
		_finish_respawn_descent(false)


func _finish_respawn_descent(hop_off: bool = false) -> void:
	collision_mask = 1
	_is_respawning = false
	controls_locked = false
	visible = true
	sprite.position.y = 0.0
	sprite.rotation = 0.0
	if _respawn_magic != null:
		_respawn_magic.deactivate_and_pop()
	_invuln_timer = RESPAWN_POST_INVULN
	_hazard_cooldown = 0.45
	_post_respawn_sparkle_timer = 0.65
	velocity = Vector2.ZERO
	_play_sfx("golden_shield_pop", 0.04, -5.0)
	_play_sfx("star_touch", 0.0, -2.0)
	_spawn_vfx("starlight_pop", global_position, false, 0.17)
	_spawn_vfx("broom_sparkles", global_position, false, 0.14)
	if hop_off:
		_start_jump()
	else:
		_enter_state(State.IDLE)


func _on_frame_changed() -> void:
	if state == State.RUN and is_on_floor() and (sprite.frame == 1 or sprite.frame == 5):
		_spawn_vfx("run_dust", global_position + Vector2(-6.0 * facing, 15.5), facing < 0, 0.11)
		_play_random_sfx(["step_1", "step_2", "step_3"], 0.08)


func _on_animation_finished() -> void:
	match state:
		State.CRAWL_ENTER:
			if needs_belly_crawl(absf(velocity.x) > 5.0):
				_enter_state(State.BELLY_CRAWL)
			elif not _read_down_pressed() and _can_stand_up():
				_enter_state(State.CRAWL_EXIT)
			else:
				_enter_state(State.CRAWL_MOVE if absf(velocity.x) > 5.0 else State.CRAWL_IDLE)
		State.BELLY_CRAWL_RISE:
			if needs_belly_crawl(false):
				_enter_state(State.BELLY_CRAWL)
			elif not _read_down_pressed() and _can_stand_up():
				_enter_state(State.CRAWL_EXIT)
			else:
				_enter_state(State.CRAWL_MOVE if absf(velocity.x) > 5.0 else State.CRAWL_IDLE)
		State.CRAWL_CAST:
			if needs_belly_crawl(false):
				_enter_state(State.BELLY_CRAWL)
			elif _read_down_pressed() or not _can_stand_up():
				var dir := _read_move_axis()
				_enter_state(State.CRAWL_MOVE if absf(dir) > 0.05 else State.CRAWL_IDLE)
			else:
				_enter_state(State.CRAWL_EXIT)
		State.CRAWL_EXIT:
			if not _can_stand_up():
				_enter_state(_landed_ceiling_state())
			else:
				_enter_state(State.RUN if absf(velocity.x) > 8.0 else State.IDLE)
		State.CAST_GROUND, State.LAND, State.VICTORY:
			if is_on_floor():
				if not _can_stand_up():
					_enter_state(_landed_ceiling_state())
				else:
					_enter_state(State.RUN if absf(velocity.x) > 8.0 else State.IDLE)
			else:
				_enter_state(State.FALL)
		State.CAST_AIR, State.HURT:
			if is_on_floor():
				_enter_state(_landed_ceiling_state() if not _can_stand_up() else State.LAND)
			else:
				_enter_state(State.JUMP_RISE if velocity.y < 0.0 else State.FALL)
		State.BROOM_MOUNT:
			_enter_state(State.BROOM_FLY)
		State.BROOM_DISMOUNT:
			if is_on_floor():
				_spawn_vfx("land_dust", global_position + Vector2(0.0, 15.5), false, 0.14)
				_enter_state(State.IDLE)
			else:
				_enter_state(State.FALL)


func _read_move_axis() -> float:
	return _demo_dir if demo_mode else Input.get_axis("move_left", "move_right")


func _read_move_vector() -> Vector2:
	return _demo_fly_vec if demo_mode else Input.get_vector("move_left", "move_right", "move_up", "move_down")


func _read_jump_just_pressed() -> bool:
	return _demo_want_jump if demo_mode else Input.is_action_just_pressed("jump")


func _read_jump_just_released() -> bool:
	return false if demo_mode else Input.is_action_just_released("jump")


func _read_jump_pressed() -> bool:
	return false if demo_mode else Input.is_action_pressed("jump")


func _consume_dash_trigger(delta: float, dir: float) -> int:
	if demo_mode:
		return 0
	if _last_tap_timer > 0.0:
		_last_tap_timer = maxf(0.0, _last_tap_timer - delta)
		if _last_tap_timer <= 0.0:
			_last_tap_dir = 0

	var tap_dir := 0
	if Input.is_action_just_pressed("move_left"):
		tap_dir = -1
	elif Input.is_action_just_pressed("move_right"):
		tap_dir = 1
	if tap_dir != 0:
		if tap_dir == _last_tap_dir and _last_tap_timer > 0.0:
			_last_tap_dir = 0
			_last_tap_timer = 0.0
			return tap_dir
		_last_tap_dir = tap_dir
		_last_tap_timer = DOUBLE_TAP_WINDOW

	if Input.is_action_just_pressed("dash"):
		if absf(dir) > 0.05:
			return 1 if dir > 0.0 else -1
		return facing
	return 0


func _start_starlight_dash(dash_direction: int) -> void:
	clear_sticky_honey(true)
	_dash_dir = 1 if dash_direction >= 0 else -1
	_set_facing(_dash_dir)
	_dash_timer = DASH_DURATION
	_dash_cooldown = DASH_COOLDOWN * (0.5 if GameState.has_powerup(GameState.TimedPowerup.STARLIGHT_RUSH) else 1.0)
	_dash_invuln_timer = DASH_INVULN_TIME
	_dash_ghost_timer = 0.0
	_dash_sparkle_timer = 0.0
	if not is_on_floor():
		_air_dash_available = false
	velocity = Vector2(_dash_dir * DASH_SPEED, 0.0)
	_play_sfx("starlight_dash", 0.04)
	if camera != null and camera.has_method("shake"):
		camera.shake(1.2, 0.08)
	GameState.rumble(0.2, 0.15, 0.08)
	_enter_state(State.STARLIGHT_DASH)


func _start_low_slide(slide_direction: int) -> void:
	_slide_dir = 1 if slide_direction >= 0 else -1
	_set_facing(_slide_dir)
	_slide_timer = LOW_SLIDE_DURATION
	_dash_cooldown = DASH_COOLDOWN
	_slide_dust_timer = 0.04
	velocity.x = _slide_dir * LOW_SLIDE_SPEED
	_play_sfx("low_slide", 0.06)
	_spawn_vfx("run_dust", global_position + Vector2(-8.0 * _slide_dir, 15.5), _slide_dir < 0, 0.12)
	_enter_state(State.LOW_SLIDE)


func _start_wall_jump(wall_norm: Vector2) -> void:
	var away := 1.0 if wall_norm.x >= 0.0 else -1.0
	_last_wall_normal = Vector2(away, 0.0)
	_wall_coyote_timer = 0.0
	_wall_jump_lock_timer = WALL_JUMP_LOCK_TIME
	_jump_buffer_timer = 0.0
	_last_air_vy = 0.0
	velocity = Vector2(away * WALL_JUMP_X, WALL_JUMP_Y)
	_squash_scale = Vector2(0.88, 1.14)
	_play_sfx("wall_jump", 0.05)
	_spawn_vfx("jump_dust", global_position + Vector2(-away * 7.0, 8.0), away > 0.0, 0.11)
	_enter_state(State.WALL_JUMP)


func _get_valid_wall_normal() -> Vector2:
	if is_on_floor() or not is_on_wall_only():
		return Vector2.ZERO
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var norm := col.get_normal()
		if absf(norm.x) > 0.85:
			var collider := col.get_collider()
			if collider is Node:
				if collider.name == "LevelBounds":
					continue
				if _is_one_way_collider(collider):
					continue
			return Vector2(signf(norm.x), 0.0)
	return Vector2.ZERO


func _is_one_way_collider(collider: Node) -> bool:
	if collider.is_in_group("moving_platforms"):
		var one_way: Variant = collider.get("one_way_collision")
		if one_way == null or bool(one_way):
			return true
	for child in collider.get_children():
		if child is CollisionShape2D and child.one_way_collision:
			return true
	return false


func _update_wall_orientation(normal_x: float) -> void:
	# Row 2 frames (4..7) brace against a RIGHT wall when flip_h = false.
	var away := 1 if normal_x > 0.0 else -1
	facing = away
	sprite.flip_h = (normal_x > 0.0)
	cast_point.position.x = absf(cast_point.position.x) * away
	crawl_wand_tip.position.x = absf(crawl_wand_tip.position.x) * away
	belly_front_high.target_position.x = absf(belly_front_high.target_position.x) * away
	belly_front_low.target_position.x = absf(belly_front_low.target_position.x) * away


func _spawn_dash_afterimage(tint: Color = Color(0.88, 0.62, 1.0, 0.55)) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(sprite.animation):
		return
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.flip_h = sprite.flip_h
	ghost.scale = sprite.scale
	ghost.offset = sprite.offset
	ghost.global_position = sprite.global_position
	ghost.z_index = z_index - 1
	ghost.modulate = tint
	var parent := get_parent() if demo_mode and get_parent() else (get_tree().current_scene if get_tree().current_scene else get_parent())
	if parent == null:
		ghost.free()
		return
	parent.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tw.tween_callback(ghost.queue_free)


func _get_speed_mult() -> float:
	var mult := RUSH_SPEED_MULT if GameState.has_powerup(GameState.TimedPowerup.STARLIGHT_RUSH) else 1.0
	if sticky_timer > 0.0:
		mult *= (STICKY_SPEED_MULT if is_on_floor() else STICKY_AIR_SPEED_MULT)
	return mult


func _get_base_modulate() -> Color:
	if sleepy_timer > 0.0:
		return Color(0.86, 0.78, 1.12, 1.0)
	if sticky_timer > 0.0:
		return Color(1.12, 0.88, 0.38, 1.0)
	return Color.WHITE


func set_on_ice(active: bool) -> void:
	_ice_zone_count = maxi(0, _ice_zone_count + (1 if active else -1))


func is_on_ice() -> bool:
	return _ice_zone_count > 0


func launch_trampoline(bounce_vy: float = -490.0) -> void:
	if _is_defeated or _is_respawning or state == State.RESPAWN_DESCEND or controls_locked:
		return
	clear_sticky_honey(true)
	clear_sleepy(true)
	if is_flying:
		_stop_loop("broom_hover_loop", 0.06)
		broom_toggled.emit(false)
	_air_dash_available = true
	_flutter_time_left = MAX_FLUTTER_TIME
	_air_jumps_left = 1 if GameState.has_springy_boots else 0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_last_air_vy = 0.0
	velocity.y = bounce_vy
	_enter_state(State.JUMP_RISE)


func apply_sleepy(duration: float = 10.0) -> bool:
	if demo_mode or _is_defeated or _is_respawning or state == State.RESPAWN_DESCEND or controls_locked or GameState.dialogue_active:
		return false
	if _invuln_timer > 0.0 or _dash_invuln_timer > 0.0 or state == State.STARLIGHT_DASH:
		return false
	if GameState.has_powerup(GameState.TimedPowerup.BUBBLE_SHIELD):
		return false
	if _sleepy_reapply_grace > 0.0 and sleepy_timer <= 0.0:
		return false

	var was_asleep := sleepy_timer > 0.0
	sleepy_timer = maxf(sleepy_timer, duration)
	if not was_asleep:
		_cancel_charge()
		if is_flying:
			_stop_loop("broom_hover_loop", 0.08)
			broom_toggled.emit(false)
			_enter_state(State.FALL)
		_sleepy_last_dir = 0
		_sleepy_zzz_timer = 0.12
		_sleepy_shake_timer = 0.16
		_sleepy_bob_time = 0.0
		_play_sfx("stinky_sleep", 0.04, -1.0)
		_spawn_sleep_zzz("Zzz")
		_spawn_popup("SLEEPY!", Color(0.78, 0.68, 1.0, 1.0))
	if _invuln_timer <= 0.0 and _dash_invuln_timer <= 0.0 and not _charge_ready:
		sprite.modulate = _get_base_modulate()
	return true


func clear_sleepy(with_grace: bool = true) -> void:
	var was_asleep := sleepy_timer > 0.0
	sleepy_timer = 0.0
	_sleepy_shake_timer = 0.0
	_sleepy_last_dir = 0
	sprite.position.x = 0.0
	if with_grace:
		_sleepy_reapply_grace = 0.65
	if _invuln_timer <= 0.0 and _dash_invuln_timer <= 0.0 and not _charge_ready:
		sprite.modulate = _get_base_modulate()
	if was_asleep:
		_spawn_vfx("broom_sparkles", global_position + Vector2(0.0, -8.0), false, 0.12)
		if is_on_floor() and _can_stand_up() and not is_flying and state != State.HURT:
			_enter_state(State.IDLE)


func _update_sleepy_state(delta: float) -> void:
	_cancel_charge()
	_sleepy_bob_time += delta
	sleepy_timer = maxf(0.0, sleepy_timer - delta)

	var woke_tap := _read_jump_just_pressed() or _read_attack_just_pressed()
	var tap_dir := 0
	if Input.is_action_just_pressed("move_left"):
		tap_dir = -1
	elif Input.is_action_just_pressed("move_right"):
		tap_dir = 1
	if tap_dir != 0 and tap_dir != _sleepy_last_dir:
		_sleepy_last_dir = tap_dir
		woke_tap = true

	if woke_tap and _sleepy_wake_cd <= 0.0:
		_sleepy_wake_cd = SLEEPY_WAKE_COOLDOWN
		_sleepy_shake_timer = 0.14
		sleepy_timer = maxf(0.0, sleepy_timer - SLEEPY_WAKE_REDUCTION)
		_spawn_sleep_zzz("z!")
		_play_sfx("ui_hover", 0.08, -8.0)

	if sleepy_timer <= 0.0:
		clear_sleepy(true)
		return

	if _invuln_timer <= 0.0 and _dash_invuln_timer <= 0.0 and not _charge_ready:
		sprite.modulate = _get_base_modulate()

	sprite.position.x = sin(_sleepy_shake_timer * 65.0) * 2.0 if _sleepy_shake_timer > 0.0 else 0.0

	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		if needs_belly_crawl(false):
			_set_hitbox_mode("belly")
			_play_anim("belly_crawl_idle")
		else:
			_set_hitbox_mode("crawl")
			_play_anim("crouch")
	else:
		# Check for solid floor below so Emily gently lands or hovers safely over water/pits
		var space := get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0.0, 160.0), 1)
		q.exclude = [get_rid()]
		var has_floor_below := not space.intersect_ray(q).is_empty()
		if has_floor_below:
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			velocity.y = minf(velocity.y + FALL_GRAVITY * 0.45 * delta, 90.0)
		else:
			var safe_dx := GameState.last_safe_position.x - global_position.x
			var safe_vx := clampf(safe_dx * 1.5, -45.0, 45.0) if absf(safe_dx) > 6.0 else 0.0
			velocity.x = move_toward(velocity.x, safe_vx, 180.0 * delta)
			velocity.y = sin(_sleepy_bob_time * 4.5) * 14.0
		_set_hitbox_mode("stand")
		_play_anim("fall")

	move_and_slide()
	_was_on_floor = is_on_floor()
	foot_shadow.visible = is_on_floor()

	_sleepy_zzz_timer -= delta
	if _sleepy_zzz_timer <= 0.0:
		_sleepy_zzz_timer = 0.42
		_spawn_sleep_zzz("Zzz" if randf() < 0.6 else "z")


func _spawn_sleep_zzz(text_val: String) -> void:
	var parent := get_parent() if demo_mode and get_parent() else (get_tree().current_scene if get_tree().current_scene else get_parent())
	if parent == null:
		return
	var lbl := Label.new()
	lbl.text = text_val
	lbl.z_index = 20
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.74, 1.0, 1.0))
	lbl.add_theme_color_override("font_shadow_color", Color(0.2, 0.12, 0.3, 0.9))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.global_position = global_position + Vector2(randf_range(-4.0, 6.0), -20.0)
	var drift := Vector2(randf_range(5.0, 12.0), -18.0)
	lbl.tree_entered.connect(func() -> void:
		var tw := lbl.create_tween()
		tw.set_parallel(true)
		tw.tween_property(lbl, "global_position", lbl.global_position + drift, 0.75)
		tw.tween_property(lbl, "modulate:a", 0.0, 0.75)
		tw.chain().tween_callback(lbl.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", lbl)


func apply_sticky_honey(duration: float = 10.0) -> bool:
	if demo_mode or _is_defeated or _is_respawning or state == State.RESPAWN_DESCEND or controls_locked or GameState.dialogue_active:
		return false
	if is_flying or _invuln_timer > 0.0 or _dash_invuln_timer > 0.0 or state == State.STARLIGHT_DASH:
		return false
	if GameState.has_powerup(GameState.TimedPowerup.BUBBLE_SHIELD):
		return false
	if _sticky_reapply_grace > 0.0 and sticky_timer <= 0.0:
		return false

	var was_stuck := sticky_timer > 0.0
	sticky_timer = maxf(sticky_timer, duration)
	if not was_stuck:
		_sticky_last_wiggle_dir = 0
		_sticky_drip_timer = 0.14
		_sticky_shake_timer = 0.16
		_play_sfx("honey_stick", 0.06, -1.0)
		_spawn_honey_droplets(4)
		_spawn_popup("STUCK!", Color(1.0, 0.84, 0.2, 1.0))
	if _invuln_timer <= 0.0 and _dash_invuln_timer <= 0.0 and not _charge_ready:
		sprite.modulate = _get_base_modulate()
	return true


func clear_sticky_honey(with_grace: bool = true) -> void:
	var was_stuck := sticky_timer > 0.0
	sticky_timer = 0.0
	_sticky_shake_timer = 0.0
	_sticky_last_wiggle_dir = 0
	sprite.position.x = 0.0
	if with_grace:
		_sticky_reapply_grace = 0.55
	if _invuln_timer <= 0.0 and _dash_invuln_timer <= 0.0 and not _charge_ready:
		sprite.modulate = _get_base_modulate()
	if was_stuck:
		_spawn_honey_droplets(5)


func _update_sticky_honey(delta: float) -> void:
	if _sticky_reapply_grace > 0.0:
		_sticky_reapply_grace = maxf(0.0, _sticky_reapply_grace - delta)
	if _sticky_wiggle_cd > 0.0:
		_sticky_wiggle_cd = maxf(0.0, _sticky_wiggle_cd - delta)
	if _sticky_shake_timer > 0.0:
		_sticky_shake_timer = maxf(0.0, _sticky_shake_timer - delta)

	if sticky_timer <= 0.0:
		if sprite.position.x != 0.0:
			sprite.position.x = 0.0
		return

	if demo_mode or controls_locked or GameState.dialogue_active or _is_defeated:
		sprite.position.x = 0.0
		return

	sticky_timer = maxf(0.0, sticky_timer - delta)

	var wiggled := _read_jump_just_pressed()
	var wiggle_dir := 0
	if Input.is_action_just_pressed("move_left"):
		wiggle_dir = -1
	elif Input.is_action_just_pressed("move_right"):
		wiggle_dir = 1
	if wiggle_dir != 0 and wiggle_dir != _sticky_last_wiggle_dir:
		_sticky_last_wiggle_dir = wiggle_dir
		wiggled = true

	if wiggled and _sticky_wiggle_cd <= 0.0:
		_sticky_wiggle_cd = STICKY_WIGGLE_COOLDOWN
		_sticky_shake_timer = 0.14
		sticky_timer = maxf(0.0, sticky_timer - STICKY_WIGGLE_REDUCTION)
		_spawn_honey_droplets(3)
		_play_sfx("honey_stick", 0.10, -5.0)

	if sticky_timer <= 0.0:
		clear_sticky_honey(true)
		return

	if _invuln_timer <= 0.0 and _dash_invuln_timer <= 0.0 and not _charge_ready:
		sprite.modulate = _get_base_modulate()

	sprite.position.x = sin(_sticky_shake_timer * 65.0) * 2.0 if _sticky_shake_timer > 0.0 else 0.0

	_sticky_drip_timer -= delta
	if _sticky_drip_timer <= 0.0:
		_sticky_drip_timer = 0.28
		_spawn_honey_droplets(1)


func _spawn_honey_droplets(count: int) -> void:
	var parent := get_parent() if demo_mode and get_parent() else (get_tree().current_scene if get_tree().current_scene else get_parent())
	if parent == null:
		return
	for i in count:
		var drop := Polygon2D.new()
		drop.z_index = 4
		drop.color = Color(1.0, 0.78, 0.16, 0.95)
		drop.polygon = PackedVector2Array([-1.5, -1.5, 1.5, -1.5, 1.5, 1.5, -1.5, 1.5])
		drop.global_position = global_position + Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 10.0))
		parent.add_child(drop)
		var target_pos := drop.position + Vector2(randf_range(-12.0, 12.0), randf_range(6.0, 14.0))
		var tw := drop.create_tween()
		tw.set_parallel(true)
		tw.tween_property(drop, "position", target_pos, 0.28)
		tw.tween_property(drop, "modulate:a", 0.0, 0.28)
		tw.chain().tween_callback(drop.queue_free)


func _spawn_popup(text: String, color: Color) -> void:
	var parent := get_parent() if demo_mode and get_parent() else (get_tree().current_scene if get_tree().current_scene else get_parent())
	if parent == null:
		return
	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = global_position + Vector2(0.0, -24.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)


func _setup_powerup_overlays() -> void:
	var frames := SpriteHelper.build_sprite_frames([
		{
			"name": "bubble_loop",
			"texture_path": POWERUPS_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [8, 9, 10], "fps": 8.0, "loop": true,
		},
		{
			"name": "bubble_pop",
			"texture_path": POWERUPS_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [11], "fps": 12.0, "loop": false,
		},
		{
			"name": "magnet_ring",
			"texture_path": POWERUPS_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [12, 13], "fps": 6.0, "loop": true,
		},
		{
			"name": "rush_halo",
			"texture_path": POWERUPS_SHEET_PATH,
			"cols": 4, "rows": 4, "indices": [14, 15], "fps": 10.0, "loop": true,
		},
	])
	_rush_halo = _create_overlay_sprite("RushHalo", frames, "rush_halo", Vector2(0.085, 0.085), -1, Color(1.0, 1.0, 1.0, 0.85))
	_magnet_aura = _create_overlay_sprite("MagnetAura", frames, "magnet_ring", Vector2(0.095, 0.095), -1, Color(1.0, 0.95, 0.72, 0.72))
	_bubble_overlay = _create_overlay_sprite("BubbleOverlay", frames, "bubble_loop", Vector2(0.088, 0.088), 2, Color(1.0, 1.0, 1.0, 0.85))
	_bubble_overlay.animation_finished.connect(func() -> void:
		if _bubble_overlay.animation == "bubble_pop":
			_bubble_popping = false
			_bubble_overlay.visible = GameState.has_powerup(GameState.TimedPowerup.BUBBLE_SHIELD)
			if _bubble_overlay.visible:
				_bubble_overlay.play("bubble_loop")
	)


func _create_overlay_sprite(node_name: String, frames: SpriteFrames, anim: String, overlay_scale: Vector2, overlay_z: int, tint: Color) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.name = node_name
	s.sprite_frames = frames
	s.animation = anim
	s.scale = overlay_scale
	s.z_index = overlay_z
	s.modulate = tint
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.visible = false
	add_child(s)
	return s


func _on_upgrade_unlocked(upgrade_id: String) -> void:
	if upgrade_id == "springy_boots":
		_air_jumps_left = 1


func _on_powerup_started_or_refreshed(type: int, _duration: float) -> void:
	if type == GameState.TimedPowerup.BUBBLE_SHIELD and _bubble_overlay != null:
		_bubble_popping = false
		_bubble_overlay.visible = true
		_bubble_overlay.play("bubble_loop")


func _on_powerup_ended(type: int) -> void:
	if type == GameState.TimedPowerup.BUBBLE_SHIELD and _bubble_overlay != null:
		_bubble_popping = true
		_bubble_overlay.visible = true
		_bubble_overlay.modulate = Color(1.0, 1.0, 1.0, 0.95)
		_bubble_overlay.play("bubble_pop")


func _sync_powerup_overlays(delta: float) -> void:
	_powerup_fx_time += delta
	var has_rush := GameState.has_powerup(GameState.TimedPowerup.STARLIGHT_RUSH)
	var has_magnet := GameState.has_powerup(GameState.TimedPowerup.STAR_MAGNET)
	var has_bubble := GameState.has_powerup(GameState.TimedPowerup.BUBBLE_SHIELD)

	if has_rush:
		GameState.magic = GameState.max_magic
		if _rush_halo != null:
			_rush_halo.visible = visible
			if _rush_halo.animation != "rush_halo":
				_rush_halo.play("rush_halo")
			var blink_a := 0.85
			if GameState.get_powerup_time_left(GameState.TimedPowerup.STARLIGHT_RUSH) <= 3.0:
				blink_a = 0.28 + 0.62 * (0.5 + 0.5 * sin(_powerup_fx_time * 24.0))
			_rush_halo.modulate = Color(1.05, 1.0, 0.95, blink_a)
		if visible and state in [State.RUN, State.STARLIGHT_DASH, State.BROOM_FLY] and absf(velocity.x) > 40.0:
			_rush_ghost_timer -= delta
			if _rush_ghost_timer <= 0.0:
				_rush_ghost_timer = 0.09
				var ghost_hue := fmod(_powerup_fx_time * 1.4, 1.0)
				_spawn_dash_afterimage(Color.from_hsv(ghost_hue, 0.5, 1.0, 0.42))
	elif _rush_halo != null:
		_rush_halo.visible = false

	if _magnet_aura != null:
		if has_magnet and visible:
			_magnet_aura.visible = true
			if _magnet_aura.animation != "magnet_ring":
				_magnet_aura.play("magnet_ring")
			var pulse := 1.0 + 0.08 * sin(_powerup_fx_time * 5.5)
			_magnet_aura.scale = Vector2(0.095, 0.095) * pulse
			var blink_m := 0.72
			if GameState.get_powerup_time_left(GameState.TimedPowerup.STAR_MAGNET) <= 3.0:
				blink_m = 0.24 + 0.56 * (0.5 + 0.5 * sin(_powerup_fx_time * 24.0))
			_magnet_aura.modulate = Color(1.0, 0.95, 0.72, blink_m)
		else:
			_magnet_aura.visible = false

	if _bubble_overlay != null and not _bubble_popping:
		if has_bubble and visible:
			_bubble_overlay.visible = true
			if _bubble_overlay.animation != "bubble_loop":
				_bubble_overlay.play("bubble_loop")
			var base_a := 0.85
			if GameState.get_powerup_time_left(GameState.TimedPowerup.BUBBLE_SHIELD) <= 3.0:
				base_a = 0.28 + 0.62 * (0.5 + 0.5 * sin(_powerup_fx_time * 24.0))
			var target_tint := Color(1.0, 1.0, 1.0, base_a)
			_bubble_overlay.modulate = _bubble_overlay.modulate.lerp(target_tint, minf(1.0, delta * 12.0))
		else:
			_bubble_overlay.visible = false


func _read_down_pressed() -> bool:
	return false if demo_mode else Input.is_action_pressed("move_down")


func _read_up_pressed() -> bool:
	return false if demo_mode else Input.is_action_pressed("move_up")


func _read_broom_just_pressed() -> bool:
	return _demo_want_broom if demo_mode else Input.is_action_just_pressed("toggle_broom")


func _read_attack_just_pressed() -> bool:
	return _demo_want_tap if demo_mode else Input.is_action_just_pressed("attack")


func _read_attack_pressed() -> bool:
	return _demo_hold_attack if demo_mode else Input.is_action_pressed("attack")


func _update_demo_ai(delta: float) -> void:
	_demo_time += delta
	_demo_jump_cd = maxf(0.0, _demo_jump_cd - delta)
	_demo_attack_cd = maxf(0.0, _demo_attack_cd - delta)
	_demo_dir = 1.0
	_demo_want_jump = false
	_demo_want_tap = false
	_demo_want_broom = false

	var px := global_position.x
	var py := global_position.y

	# Showcase Magic Broom flight over Stage 1 plateau & stream
	if not _demo_broom_started and px >= 860.0 and GameState.has_broom and not is_flying:
		_demo_want_broom = true
		_demo_broom_started = true
	elif _demo_broom_started and not _demo_broom_ended and px >= 1370.0 and is_flying:
		_demo_want_broom = true
		_demo_broom_ended = true

	if is_flying:
		var target_y := 132.0 + sin(_demo_time * 2.4) * 22.0
		var dy := clampf((target_y - py) / 28.0, -0.85, 0.85)
		_demo_fly_vec = Vector2(1.0, dy).normalized()
	else:
		_demo_fly_vec = Vector2.ZERO
		if is_on_floor() and _demo_jump_cd <= 0.0:
			var want_hop := false
			# Choreographed jumps: ArcStars & upper canopy ledge
			if not _demo_arc_jumped and px >= 88.0 and px <= 116.0:
				_demo_arc_jumped = true
				want_hop = true
			elif not _demo_ledge_jumped and px >= 394.0 and px <= 426.0:
				_demo_ledge_jumped = true
				want_hop = true
			elif _demo_check_terrain_jump() or absf(velocity.x) < 8.0 and _demo_time > 0.35:
				want_hop = true

			if want_hop:
				_demo_want_jump = true
				_demo_jump_cd = 0.42

	# Reactive Star Bolt + Charged Comet Shot showcase against enemies/cubes ahead
	if _demo_charge_left > 0.0:
		_demo_charge_left = maxf(0.0, _demo_charge_left - delta)
		_demo_hold_attack = _demo_charge_left > 0.0
	elif _demo_attack_cd <= 0.0:
		var target := _find_demo_target_ahead()
		if target != null:
			_demo_want_tap = true
			_demo_attack_cd = 0.65
			if target.is_in_group("breakable") or int(floor(_demo_time / 4.0)) % 2 == 1:
				_demo_charge_left = 0.65
				_demo_hold_attack = true
			else:
				_demo_hold_attack = false
		else:
			_demo_hold_attack = false


func _demo_check_terrain_jump() -> bool:
	var space := get_world_2d().direct_space_state
	# Low/mid wall ahead
	for oy in [-2.0, 6.0]:
		var origin := global_position + Vector2(6.0, oy)
		var q_wall := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(22.0, 0.0), 1)
		q_wall.exclude = [get_rid()]
		if not space.intersect_ray(q_wall).is_empty():
			return true
	# Drop/gap ahead (stream or ledge drop)
	var foot_probe := global_position + Vector2(18.0, 8.0)
	var q_floor := PhysicsRayQueryParameters2D.create(foot_probe, foot_probe + Vector2(0.0, 28.0), 1)
	q_floor.exclude = [get_rid()]
	return space.intersect_ray(q_floor).is_empty()


func _find_demo_target_ahead() -> Node2D:
	var best: Node2D = null
	var best_dx := 160.0
	for grp in ["enemies", "breakable"]:
		for node in get_tree().get_nodes_in_group(grp):
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			var n2d := node as Node2D
			var dx := n2d.global_position.x - global_position.x
			var dy := absf(n2d.global_position.y - global_position.y)
			if dx > 20.0 and dx < best_dx and dy < 42.0:
				best_dx = dx
				best = n2d
	return best
