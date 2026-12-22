# Rubber Hose Görsel Değiştirme Rehberi (`VisualActor`)

Bu projede hiçbir karakter, tabak veya anomali sabit bir görsel piksel boyutuna bağlı değildir. Tüm görseller `scenes/actors/visual_actor.tscn` sarmalayıcısı üzerinden **klasör ve dosya adı konvansiyonuyla** yüklenir.

## 1. Klasör ve Dosya Adı Kuralı

```text
art/sprites/<entity_id>/<state>_01.png
art/sprites/<entity_id>/<state>_02.png
art/sprites/<entity_id>/<state>_03.png
```

- Aynı `<state>` ön ekine sahip numaralı PNG kareleri (`_01`, `_02`, `_03`...) otomatik olarak 6 FPS `SpriteFrames` animasyonuna çevrilir ve Godot'nun `ink_wobble.gdshader` + squash-and-stretch hareketi eklenir.
- PNG çözünürlüğü değişse bile `VisualActor.target_display_size` görüntüyü sabit kutuya orantılı sığdırır; çarpışma ve tıklama alanları bozulmaz.
- Şeffaf arka planlı (RGBA PNG) dosyalar kullanın.

## 2. Mevcut Varlıklar ve Animasyon Durumları

| `entity_id` | Kullanılan Durumlar (`<state>`) | Açıklama |
|---|---|---|
| `dish_normal` | `idle` | Normal bulaşık tabağı |
| `sponge` | `idle` | Sünger |
| `chomping_pot` | `idle`, `telegraph`, `bite` | Savaş anomalisi — Dişli Tencere |
| `sealed_eye_plate` | `idle` | Bulmaca anomalisi — Mühürlü Göz Tabağı |
| `whispering_kettle` | `idle` | Bilmece anomalisi — Fısıldayan Çaydanlık |
| `cracked_mug` | `idle` | Sohbet anomalisi — Dertli Çatlak Kupa |
| `magic_lamp` | `idle` | Alaaddin'in Sihirli Lambası |
| `genie` | `idle` | Lambadan çıkan Rubber Hose Cin |
| `kitchen_shadow` | `idle`, `jumpscare` | Karanlık servis penceresi / Jumpscare yüzü |

## 3. Arka Planlar ve Sesler
- **Arka Planlar (1920×1080 PNG):**
  - `art/backgrounds/kitchen_bg.png`
  - `art/backgrounds/home_ledger_bg.png`
- **Sesler (WAV):**
  - `audio/sfx/*.wav` (`scrub`, `clean_ding`, `bell`, `shutter_slam`, `parry_clang`, `bite_crunch`, `genie_whoosh`, `ui_click`, `jumpscare`)
  - `audio/ambience/kitchen_stage_0.wav` .. `kitchen_stage_3.wav`
  - Yeniden sentezlemek için: `python tools/generate_audio_assets.py`

## 4. 3 Duvarlı Mutfak
- **Nesneler:** Duvarlardaki nesneler şimdilik kodla çizilir (`scripts/shift/room/prop_painter.gd`). `art/sprites/<id>/idle_01.png` eklenirse o nesne için çizim yerine bu görsel kullanılır. `id` değerleri, duvarları, konumları ve boyutları `data/shift/wall_layout.json` dosyasındadır.
- **Dikkat:** Görsel konan nesne tek durumludur. İbre, kepenk açıklığı veya kapıdaki gölge gibi değişen durumları görselle göstermek için `RoomProp` genişletilmelidir.
- **Arka plan:** `scripts/shift/room/wall_backdrop.gd` ayrı bir düğümdür. Geniş tek kare arka plan buraya konur; oyun kuralları ona bağlı değildir. Bakış yönü `set_look`, lamba `set_lamp`, kepenk `set_shutter` ile bildirilir.
- **Jumpscare yüzleri:** `art/sprites/<jumpscare anahtarı>/jumpscare_01.png` (örneğin `vent_monster`) eklenirse kodla çizilen yüzün yerini alır.
