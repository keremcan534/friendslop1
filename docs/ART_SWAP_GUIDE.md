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
| `dish_normal` | `idle` | Eski çizgi film tabağı (vardiyada artık `shift_walls/dish_*.png` kullanılır) |
| `sponge` | `idle` | Eski çizgi film süngeri (vardiyada artık `shift_walls/sponge.png` kullanılır) |
| `chomping_pot` | `idle`, `telegraph`, `bite` | Savaş anomalisi — Dişli Tencere |
| `sealed_eye_plate` | `idle` | Bulmaca anomalisi — Mühürlü Göz Tabağı |
| `whispering_kettle` | `idle` | Bilmece anomalisi — Fısıldayan Çaydanlık |
| `cracked_mug` | `idle` | Sohbet anomalisi — Dertli Çatlak Kupa |
| `magic_lamp` | `idle` | Alaaddin'in Sihirli Lambası |
| `genie` | `idle` | Lambadan çıkan Rubber Hose Cin |
| `kitchen_shadow` | `idle`, `jumpscare` | Karanlık servis penceresi / Jumpscare yüzü |

## 3. Arka Planlar ve Sesler
- **Arka Planlar (1920×1080 PNG):**
  - `art/backgrounds/kitchen_bg.png` (ana menü)
  - `art/backgrounds/home_ledger_bg.png`
- **Sesler (WAV):**
  - `audio/sfx/*.wav` (`scrub`, `clean_ding`, `bell`, `shutter_slam`, `parry_clang`, `bite_crunch`, `genie_whoosh`, `ui_click`, `jumpscare`)
  - `audio/ambience/kitchen_stage_0.wav` .. `kitchen_stage_3.wav`
  - Yeniden sentezlemek için: `python tools/generate_audio_assets.py`

## 4. 3 Duvarlı Mutfak
- **Görseller:** Üç duvar tek bir 3D Blender odasından render edilir ve `art/backgrounds/shift_walls/` klasöründedir. Elle değiştirmek yerine `tools/blender/build_shift_walls.py` düzenlenip yeniden render alınır:
  ```sh
  blender -b --factory-startup -P tools/blender/build_shift_walls.py
  ```
  Hızlı önizleme için `-- --scale 0.5 --samples 16 --out <klasör>`, tek duvar için `--walls left` eklenir.
- **Katmanlar:** Her duvarın `<duvar>_room.png` (lamba açık), `<duvar>_dark.png` (lamba kapalı) ve `<duvar>_depth.png` (dönerken derinlik) resmi vardır. Kepenk ve hareket eden nesneler ayrı şeffaf resimlerdir: `<duvar>_<nesne>.png`.
- **Konumlar:** `layout.json` render sırasında yazılır; resimlerin yerini ve vana göbeği gibi noktaları 1920×1080 duvar pikseliyle verir. Tıklama alanları, tuşlar ve etiketler `data/shift/wall_layout.json` dosyasındadır. Bir nesne Blender'da taşınırsa bu dosya da güncellenir; `test_shift_view` ikisinin uyuştuğunu denetler.
- **Hareketler:** İbre, su seviyesi, buhar, süpürge savurma ve benzerleri `scripts/shift/room/prop_painter.gd` içinde bu resimlerin üstüne çizilir.
- **Arka plan:** `scripts/shift/room/wall_backdrop.gd` ayrı bir düğümdür; oyun kuralları ona bağlı değildir. Bakış yönü `set_look`, lamba `set_lamp`, kepenk `set_shutter` ile bildirilir.
- **Jumpscare yüzleri:** `art/sprites/<jumpscare anahtarı>/jumpscare_01.png` (örneğin `vent_monster`) eklenirse kodla çizilen yüzün yerini alır.
