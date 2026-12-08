class_name Art
extends RefCounted
## Oyunun tüm dokuları ve yazı tipleri tek yerden (tools/make_art.py üretir).

const FONT := preload("res://art/fonts/Baloo2-600.ttf")
const FONT_BOLD := preload("res://art/fonts/Baloo2-800.ttf")

const WOOD_DARK := preload("res://art/bg/wood_dark.png")
const WOOD_LIGHT := preload("res://art/bg/wood_light.png")

const TILE_BASE := preload("res://art/tiles/base.png")
const TILE_GLOSS := preload("res://art/tiles/gloss.png")
const TILE_CRYSTAL := preload("res://art/tiles/crystal.png")
const TILE_GOLD := preload("res://art/tiles/gold.png")
const TILE_GLASS := preload("res://art/tiles/glass.png")
const TILE_STONE := preload("res://art/tiles/stone.png")
const TILE_WALL := preload("res://art/tiles/wall.png")
const TILE_BOMB := preload("res://art/tiles/bomb.png")
const TILE_CAGE := preload("res://art/tiles/cage.png")

const BIRD_A := preload("res://art/sprites/bird_a.png")
const BIRD_B := preload("res://art/sprites/bird_b.png")

const SHARDS: Array[Texture2D] = [
	preload("res://art/fx/shard0.png"), preload("res://art/fx/shard1.png"),
	preload("res://art/fx/shard2.png"), preload("res://art/fx/shard3.png"),
]
const SPARK := preload("res://art/fx/spark.png")
const SMOKE := preload("res://art/fx/smoke.png")
const STAR := preload("res://art/fx/star.png")
const RING := preload("res://art/fx/ring.png")
const COIN := preload("res://art/fx/coin.png")
const CONFETTI := preload("res://art/fx/confetti.png")

const UI_PANEL := preload("res://art/ui/panel.png")
const UI_WELL := preload("res://art/ui/well.png")
const UI_BTN := preload("res://art/ui/btn.png")
const UI_BTN_PRESSED := preload("res://art/ui/btn_pressed.png")
const UI_BTN_DISABLED := preload("res://art/ui/btn_disabled.png")
const UI_BTN_PRIMARY := preload("res://art/ui/btn_primary.png")
const UI_BTN_PRIMARY_PRESSED := preload("res://art/ui/btn_primary_pressed.png")
const UI_BTN_TEAL := preload("res://art/ui/btn_teal.png")
const UI_BTN_TEAL_PRESSED := preload("res://art/ui/btn_teal_pressed.png")


## Dokudan 9 dilimli kutu (köşeler esnemez).
static func box(tex: Texture2D, margin := 36.0, content := 18.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.set_texture_margin_all(margin)
	s.set_content_margin_all(content)
	return s


## Düğme dokuları: alttaki "dudak" payı için alt içerik boşluğu biraz fazla.
static func button_box(tex: Texture2D, pressed := false) -> StyleBoxTexture:
	var s := box(tex, 40.0, 14.0)
	s.content_margin_bottom = 20.0 if not pressed else 16.0
	s.content_margin_top = 10.0 if not pressed else 14.0
	return s
