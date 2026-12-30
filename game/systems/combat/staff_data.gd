class_name StaffData
extends Resource
## Quello che fa di un'arma un bastone da mago (ItemData.staff; null = non lo è). Il fuoco sta qui e in `Staff`, `Firebolt`, `Burning`.
## Danno, portata e tempi restano dove li hanno le altre armi (`attack`, `action`). Numeri: docs/balance.md → «Armi».

@export var speed := 14.0              ## m/s del dardo
@export var steer := 3.0               ## radianti al secondo con cui segue il bersaglio agganciato
@export var singe := 1.5               ## chi sta a tanti metri da chi il dardo prende si scotta…
@export var singe_share := 0.35        ## …di questa quota del danno
@export var blast := 2.3               ## metri: lo scoppio del terzo colpo
@export var blast_share := 0.6
@export var burn := 0.12               ## chi è preso arde: quota del danno dell'arma a ogni vampata…
@export var burns := 3                 ## …quante vampate…
@export var every := 0.7               ## …e ogni quanti secondi. Un dardo nuovo le fa ripartire, non si sommano

@export_group("Terzo colpo")
## Solo come si vede: danno, portata e scoppio sono gli stessi di ogni bastone. Vuoti = la palla di fuoco di sempre.
@export var stag: PackedScene          ## la bestia di fuoco che corre col dardo (FireStag)
@export var flies := false             ## la bestia ha le ali: vola alla quota del dardo invece di correre a terra
@export var mark: Texture2D            ## il segno che resta bruciato a terra (HornMark)
