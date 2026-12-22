# Ek Şartname: 3 Duvarlı Vardiya (2026-12-22)

Bu belge [ana tasarımın](2026-12-22-rubber-hose-dishwasher-design.md) mutfak vardiyası bölümünün yerine geçer. Ev defteri, mevsimler, kayıtlar ve 5 anomali arketipi değişmedi.

## 1. Duvarlar

Oyuncu lavabonun başında durur ve üç duvar arasında bakışını çevirir. Kurallar bakış yönüne bağlıdır: bir alet yalnızca kendi duvarına bakarken çalışır.

| Duvar | Ne var | Tehlike |
| --- | --- | --- |
| `LEFT` | Karanlık kapı, ışık ve ısı şalteri, ısıtıcı, su borusu | `door_monster`, ışığı attıran su birikintisi |
| `CENTER` | Lavabo, kepenk ve gözetleme deliği, zil, mızıka, ıslak bez, çarpma kolu, "kıpırdama" levhası, tıpa | 5 kepenk canavarı, `peephole_stare`, taşan lavabo, `kitchen_shadow` |
| `RIGHT` | Havalandırma ve süpürge, kazan ve vana, temiz tabak rafı | `vent_monster`, `heat_valve` |

Tabak sayısı sınırlıdır. Yığın bitince delikten bakılır, sonra kepenk çekilir ve yeni parti gelir. Anomaliler bu partilerin içinden çıkar; iki anomali arasında her zaman normal tabak vardır.

## 2. Ortak kaynaklar

- **Gürültü (0–100):** Hızlı ovalama, süpürge, mızıka, zil, kepenk ve özellikle çarpma kolu yükseltir. Yüksek gürültü bütün canavarları hızlandırır ve Kör Taklitçi'yi kızdırır.
- **Buhar:** Vana basıncı düşürür ama deliğin camını buğulandırır. Buğu zamanla dağılır ya da silinir.
- **Su:** İhmal edilen lavabo dolar, taşarsa sol duvara sızar ve ışığı kısa süreliğine attırır. Işık kendiliğinden geri gelir; kesinti sırasında kapıdaki canavara karşı oyuncu cezalandırılmaz.
- **Işık:** Kapalıyken ovalamak yavaştır ve delikten hiçbir şey görünmez.
- **Raf:** Temiz tabaklar sağdaki rafa dizilir. 5'lik deste elle istiflenince prim verir. Davranış `rack_banking_mode` ile seçilir (`bonus`, `split`, `full_wage`).

## 3. Kepenk tehditleri

Her canavar `data/shutter_threats/` altında bir JSON dosyasıdır. Yanlış alet, bakmadan açmak ya da süreyi kaçırmak `shutter_<id>` jumpscare'i demektir.

| Canavar | Doğru karşılık | İlk çıktığı gün |
| --- | --- | --- |
| `bell_watcher` | Servis zili | 1 |
| `grease_gremlin` | Islak bez | 2 |
| `melody_fiend` | Mızıka (basılı tut) | 3 |
| `blind_mimic` | Kıpırdamadan bekle | 5 |
| `fast_lunger` | Kepengi çarp | 7 |

Havalandırma ve kazan 1. gün, kapıdaki nefes 2. gün başlar. Yeni tehdit çıkan günlerde vardiya öncesi kartta kısa bir tarif görünür. İlk yılın 10. gününe kadar delik, tanınan canavarın karşılığını da yazar.

## 4. Mevsimler ve yükseltmeler

- **İlkbahar:** Tehditler sırayla eklenir, aralıklar uzundur.
- **Yaz:** Basınç daha hızlı artar (×1,4), buğu kalın ve kalıcıdır.
- **Sonbahar:** Havalandırma daha sık gelir (×0,7 aralık) ve daha az süre tanır.
- **Kış:** Işığı kapatmak ısıtıcıyı da keser; kapıdaki canavar daha uzun oyalanır (×1,75).
- **Yıl 2+:** `EndlessScaler.get_survival_scaling()` basıncı, saldırganlığı, gürültüyü, süreleri ve anomali oranını birlikte artırır.

| Yükseltme | Etki |
| --- | --- |
| `clear_brass_peephole` | Güvenli bakış +1 sn, buğu daha hızlı dağılır |
| `wrapped_broom` | Süpürge gürültüsü ×0,4 |
| `brass_pressure_valve` | Basınç artışı ×0,72, boşalma ×1,15 |
| `oiled_shutter` | Kepenk süresi ×0,55, gürültüsü ×0,45 |

## 5. Sessiz de oynanabilirlik

Her ses ipucunun bir görsel karşılığı vardır: toz ve titreyen ızgara, yanıp sönen lamba ve büyüyen gölge, titreyen ibre ve buhar, takırdayan pervaz, ekran kenarında atan ok. Ayrıca `[SAĞ] Havalandırma tırmalanıyor...` gibi yönlü altyazılar açılıp kapatılabilir. Ayarlar `user://settings.cfg` içinde durur, kayıt dosyalarına karışmaz.

## 6. Mimari

- `KitchenShiftController` (`scripts/systems/shift/`) bütün kuralları yürütür ve `advance(delta)` ile ilerler. Sahne ağacına ihtiyaç duymaz, bu yüzden testler deterministiktir.
- `ShiftTuning.build()` ayarları JSON, mevsim, hava, yıl ve yükseltmelerden tek sözlükte toplar. Betiklerde denge sayısı yoktur.
- `shift_scene.gd` yalnızca görünümdür: girdiyi kontrolcüye, durumu resme ve sese çevirir.
- Duvar yerleşimi `data/shift/wall_layout.json` dosyasındadır. Arka plan (`WallBackdrop`) ayrı bir düğümdür; `set_look`, `set_lamp` ve `set_shutter` dışında bir şeye bağlı değildir. Duvar resimleri `tools/blender/build_shift_walls.py` ile 3D odadan render edilir (`art/backgrounds/shift_walls/`).

## 7. Denge ölçümü

İnsan temposunda oynayan bir simülasyon botu (tepki süresi 0,9 ve 1,4 sn, her gün için 20 vardiya) şu hayatta kalma oranlarını verdi: 1. gün %100, 5–14. gün %85–100, yaz %80–90, sonbahar ve kış %65–90, 2. yıl kışı %40–55. Günlük kazanç temel giderlerin yaklaşık 1,5–4,5 katı çıktı. Bu sayılar gerçek oyuncu testi değildir; bot tehditleri hatasız tanır.
