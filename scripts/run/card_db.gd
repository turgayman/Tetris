class_name CardDB
extends RefCounted
## Dükkânda satılan deste kartları: küçük parçalar, bomba ve özel bloklu
## standart parçalar.

const SPECIAL_PRICES := {&"D1": 4, &"D2": 3, &"I3": 3, &"L3": 3, &"BOMB": 5}
const ENH_PRICES := {&"gold": 5, &"crystal": 6, &"glass": 4}
const PLAIN_PRICE := 2

const DESCRIPTIONS := {
	&"D1": "1 karelik parça: her boşluğa sığar.",
	&"D2": "2 karelik parça.",
	&"I3": "3 karelik düz parça.",
	&"L3": "3 karelik köşe parçası.",
	&"BOMB": "Düştüğü yerde 3x3 alanı patlatır; her blok +10 çip.",
	&"gold": "Silinen her altın blok +1 altın verir.",
	&"crystal": "Silinen her kristal blok +0.5 çarpan verir.",
	&"glass": "Silinen her cam blok +50 çip verir.",
}


static func price_of(id: StringName) -> int:
	var enh := PieceLibrary.enhancement_of(id)
	if enh != &"":
		return ENH_PRICES.get(enh, 4)
	return SPECIAL_PRICES.get(id, PLAIN_PRICE)


static func describe(id: StringName) -> String:
	var enh := PieceLibrary.enhancement_of(id)
	if enh != &"":
		return DESCRIPTIONS[enh]
	return DESCRIPTIONS.get(id, "Destene bir kopya daha ekler.")


static func name_of(id: StringName) -> String:
	var def := PieceLibrary.get_def(id)
	return def.display_name if def != null else String(id)


## Dükkân için rastgele bir kart: %40 özel blok, %35 küçük/bomba, %25 düz kopya.
static func random_card(rng: RandomNumberGenerator) -> StringName:
	var roll := rng.randf()
	var std := PieceLibrary.standard_ids()
	if roll < 0.4:
		var enhs: Array = ENH_PRICES.keys()
		var base := std[rng.randi_range(0, std.size() - 1)]
		return PieceLibrary.make_id(base, enhs[rng.randi_range(0, enhs.size() - 1)])
	if roll < 0.75:
		var specials := PieceLibrary.special_ids()
		return specials[rng.randi_range(0, specials.size() - 1)]
	return std[rng.randi_range(0, std.size() - 1)]
