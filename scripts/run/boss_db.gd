class_name BossDB
extends RefCounted
## Patron bölümlerinin özel kuralları. Her katın patronu macera başında
## rastgele seçilir ve harita ekranında önceden gösterilir.

const BOSSES := {
	&"tas_duvar": {
		"name": "Taş Duvar", "desc": "Bölüm, altta 4 sıra taşla başlar.",
	},
	&"yukselen": {
		"name": "Yükselen Zemin", "desc": "Her 12 saniyede alttan bir taş sırası yükselir.",
	},
	&"sis": {
		"name": "Sis", "desc": "Sıradaki parçalar görünmez.",
	},
	&"kelepce": {
		"name": "Kelepçe", "desc": "Tut kullanılamaz, sadece saat yönünde dönülür.",
	},
	&"firtina": {
		"name": "Fırtına", "desc": "Parçalar iki kat hızlı düşer.",
	},
	&"dar": {
		"name": "Dar Kuyu", "desc": "Sağdaki 2 sütun duvarla kapalı.",
	},
	&"kabuk": {
		"name": "Kalın Kabuk", "desc": "Hedef puan %40 daha yüksek.",
	},
}

const RISE_INTERVAL := 12.0
const WALL_COLUMNS := 2


static func get_boss(id: StringName) -> Dictionary:
	return BOSSES.get(id, {})


static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in BOSSES:
		ids.append(id)
	return ids
