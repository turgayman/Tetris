class_name PerkDB
extends RefCounted
## Tılsımlar (perk'ler): dükkândan alınan, puanlamayı ve kuralları değiştiren
## pasif güçler. Etkileri `PerkEffects` içinde.
##
## rarity: 1 yaygın, 2 nadir, 3 efsane. icon: rozette yazan kısa metin.

const PERKS := {
	&"tekci": {
		"name": "Sabırlı", "price": 3, "rarity": 1, "icon": "1+", "color": "81b29a",
		"desc": "Tek satır silince +80 çip.",
	},
	&"cift": {
		"name": "Çifte Kavrulmuş", "price": 4, "rarity": 1, "icon": "2+", "color": "3d9ebd",
		"desc": "2 satır silince +2 çarpan.",
	},
	&"uclu": {
		"name": "Üç Kuruş", "price": 5, "rarity": 1, "icon": "3+", "color": "5a6fbf",
		"desc": "3 satır silince +3 çarpan.",
	},
	&"dortlu": {
		"name": "Dört Dörtlük", "price": 6, "rarity": 2, "icon": "4x", "color": "c9a227",
		"desc": "4 satır silince çarpan x2.",
	},
	&"zincir": {
		"name": "Zincirleme", "price": 6, "rarity": 2, "icon": "Zn", "color": "e07a5f",
		"desc": "Her kombo adımı için +0.5 çarpan.",
	},
	&"kumsaati": {
		"name": "Kum Saati", "price": 5, "rarity": 1, "icon": "+20", "color": "f2cc8f",
		"desc": "Her bölüm +20 saniye.",
	},
	&"agir": {
		"name": "Ağır Çekim", "price": 5, "rarity": 1, "icon": "Yv", "color": "a3c4bc",
		"desc": "Parçalar %30 daha yavaş düşer.",
	},
	&"kumbara": {
		"name": "Kumbara", "price": 5, "rarity": 1, "icon": "$3", "color": "e8b931",
		"desc": "Her bölüm sonunda +3 altın.",
	},
	&"tefeci": {
		"name": "Tefeci", "price": 6, "rarity": 2, "icon": "%", "color": "e8b931",
		"desc": "Faiz sınırı 5'ten 10 altına çıkar.",
	},
	&"midas": {
		"name": "Midas", "price": 6, "rarity": 2, "icon": "Au", "color": "e8b931",
		"desc": "Altın bloklar 2 kat altın ve +30 çip verir.",
	},
	&"billur": {
		"name": "Billur Köşk", "price": 6, "rarity": 2, "icon": "<>", "color": "8fdcf0",
		"desc": "Kristal bloklar +0.5 yerine +1 çarpan verir.",
	},
	&"temiz": {
		"name": "Temiz Sayfa", "price": 5, "rarity": 2, "icon": "[ ]", "color": "f4ecd8",
		"desc": "Tahta tamamen temizlenince çarpan x4.",
	},
	&"erken": {
		"name": "Erken Kuş", "price": 5, "rarity": 1, "icon": "30", "color": "81b29a",
		"desc": "Bölümün ilk 30 saniyesinde +1.5 çarpan.",
	},
	&"sondakika": {
		"name": "Son Dakika", "price": 6, "rarity": 2, "icon": "!!", "color": "c94c6d",
		"desc": "Son 20 saniyede çarpan x2.",
	},
	&"planci": {
		"name": "Planlamacı", "price": 4, "rarity": 1, "icon": "P", "color": "b5a8d6",
		"desc": "Tutulmamış parçayla yapılan silmeler +1 çarpan.",
	},
	&"koleksiyon": {
		"name": "Koleksiyoncu", "price": 7, "rarity": 3, "icon": "K", "color": "c9a227",
		"desc": "Sahip olduğun her tılsım için +0.4 çarpan.",
	},
	&"sade": {
		"name": "Sade Deste", "price": 6, "rarity": 2, "icon": "-", "color": "d4a5a5",
		"desc": "Destende 7'den az kart varsa eksik her kart için +0.75 çarpan.",
	},
	&"kalabalik": {
		"name": "Kalabalık", "price": 5, "rarity": 1, "icon": "+", "color": "e9a03b",
		"desc": "Destendeki her kart için her silmede +8 çip.",
	},
	&"cubuk": {
		"name": "Çubuk Ustası", "price": 5, "rarity": 1, "icon": "I", "color": "e07a5f",
		"desc": "Çubuk ile yapılan silmeler +2 çarpan.",
	},
	&"tepe": {
		"name": "Tepe Ustası", "price": 4, "rarity": 1, "icon": "T", "color": "3d9ebd",
		"desc": "Tepe ile yapılan silmeler +120 çip.",
	},
	&"yikim": {
		"name": "Yıkım Ustası", "price": 6, "rarity": 2, "icon": "B", "color": "c94c6d",
		"desc": "Bombalar 5x5 alanı patlatır, her blok +20 çip.",
	},
	&"kalp": {
		"name": "Yedek Kalp", "price": 7, "rarity": 3, "icon": "<3", "color": "c94c6d",
		"desc": "Tahta taşınca bir kez kurtarır, sonra kırılır.",
	},
	&"hirsiz": {
		"name": "Zaman Hırsızı", "price": 5, "rarity": 2, "icon": "Z$", "color": "f2cc8f",
		"desc": "Hedefe erken ulaşınca kalan her 10 sn için +1 altın.",
	},
	&"durbun": {
		"name": "Dürbün", "price": 3, "rarity": 1, "icon": "oo", "color": "8d8a9e",
		"desc": "Sisli patronda bile 2 parça görürsün; her silmede +20 çip.",
	},
}


static func get_perk(id: StringName) -> Dictionary:
	return PERKS.get(id, {})


static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in PERKS:
		ids.append(id)
	return ids


static func color_of(id: StringName) -> Color:
	return Color(String(get_perk(id).get("color", "8d8a9e")))


static func sell_price(id: StringName) -> int:
	return maxi(1, int(get_perk(id).get("price", 2)) / 2)
