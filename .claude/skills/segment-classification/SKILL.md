---
name: segment-classification
description: Pilot konuşması / açık mikrofon gürültüsü / telsiz / sessizlik tespitini anlatırken, eşik ayarlarken, yanlış etiketleri analiz ederken ya da yeni bir özellik/sınıflandırıcı eklerken kullan. Özelliklerin tanımı, karar kuralları ve kullanıcının düzelttiği tablolardan eşik ayarlama yöntemi.
---

# Segment sınıflandırma (kural tabanlı v1)

## Sinyal varsayımları

- Tek kanal (stereo ise iki kanal aynı): interkom çıkışı. Pilot ve gelen telsiz karışık.
- Hot mic: interkom açıkken hep kabin/motor gürültüsü var -> "gürültü tabanı".
- Pilot mikrofonu geniş bantlı: sürtünmeli sesler (s, ş, f, ç) 4-7 kHz'e enerji taşır.
- VHF telsiz sesi ~300-3000 Hz ile sınırlı: 4-7 kHz bandı kabin gürültüsünün üstüne çıkmaz.

## Hat (src/analysis)

1. `loadAnalysisSignal`: kanal ortalaması, 16 kHz, bloklu okuma.
2. `computeFrameFeatures`: 30 ms çerçeve, 10 ms adım. Özellikler:
   `level_dB`, `low_dB` (50-300), `voice_dB` (300-3000), `high_dB` (4000-7000),
   `flatness` (300-7000), `rolloff_hz` (%85), `flux`.
3. `estimateNoiseFloor`: 30 s kayan pencerede, sessizlik dışı çerçevelerin %10 yüzdeliği.
4. `classifyFrames`: 0 silence (`level < silence_dBFS`), 2 speech
   (`snr >= speech_snr_dB` ve `flatness <= speech_flatness_max`), kalan 1 mic_noise.
   Medyan filtre + hangover.
5. `framesToSegments`: minimum süreden kısa segmentler uzun komşuya katılır
   (`minSilence_s`, `minNoise_s`, `minSpeech_s`).
6. `classifySpeechSegments`: konuşma segmentlerinde pilot/telsiz kararı:
   - `hf_lift_dB = p90(high_dB segment) - p90(high_dB çevredeki gürültü)`
     (çevre: segmentin ±`context_s` içindeki mic_noise çerçeveleri; yetmezse tüm kayıt)
   - `hf_ratio_dB = medyan(high_dB - voice_dB)`, `rolloff_hz = medyan`
   - ipucu_i = (eşik_i - değer_i) / ölçek_i, skor = ağırlıklı ortalama (`cfg.radio.weights`)
   - skor > 0 -> `radio_rx`, değilse `pilot_speech`; güven = min(1, |skor|)
   - güven < `uncertainConfidence` -> `uncertain` (`best_guess` korunur)

Varsayılan ağırlık `[1 0 0]`: yalnızca `hf_lift_dB`. Diğer ikisi gerçek veride
ayırıcı olduğu görülürse açılır.

## Eşik ayarlama (kullanıcı tablo paylaştığında)

Kullanıcı düzenlenmiş `*_review.xlsx` ya da `*_manifest.csv` paylaşırsa:

1. Doğru etiket = `label_override` doluysa o, değilse onaylı (`approve = 1`) satırın `label`'ı.
   `approve = 0` olup override'ı boş satırlar "yanlış ama doğrusu bilinmiyor" sayılır.
2. Karışıklık matrisi çıkar (otomatik `label` x doğru etiket), süreyle ağırlıklı da.
3. Hata türüne göre ilgili özelliğin dağılımına bak (tablodaki sütunlar):

| belirti | bakılacak sütun | ayarlanacak alan |
|---|---|---|
| telsiz -> pilot_speech sanılıyor | `hf_lift_dB` (telsizde yüksek çıkıyorsa) | `radio.hfLift_dB_threshold` yukarı; gerekirse `bands.high_hz` alt sınırı yukarı (telsiz bandı 3.4 kHz'e kadar çıkabilir) |
| pilot -> radio_rx sanılıyor | `hf_lift_dB` düşük | eşik aşağı; `weights`'e `hf_ratio_dB` ekle |
| konuşma kaçıyor (mic_noise içinde kalıyor) | `snr_dB` | `frames.speech_snr_dB` aşağı; `speech_flatness_max` yukarı |
| gürültü konuşma sanılıyor (motor değişimi, rüzgâr) | `snr_dB`, `flatness` | `speech_snr_dB` yukarı; `noise.window_s` kısalt |
| konuşmalar bölünüyor | `duration_s` | `segments.minNoise_s` ve `smooth.hangoverAfter_s` yukarı |
| ayrı konuşmalar birleşiyor | | `segments.minNoise_s` aşağı |
| interkom kapalı kısımlar gürültü sanılıyor | `level_dBFS` | `frames.silence_dBFS` yukarı |

4. Eşiği iki sınıfın dağılımlarının arasına (ör. medyanların ortası ya da
   hatayı en aza indiren nokta) koy; ölçeği dağılım genişliğine göre seç.
5. Değişikliği kullanıcıya bir `cfg` bloğu olarak öner, `defaultConfig.m`'i ancak
   birkaç kayıtta tutarlı çıkınca değiştir. Sentetik testin hâlâ geçtiğini kontrol et.

Tabloyu Python ile incelemek gerekirse (bulut ortamında MATLAB yok)
`openpyxl`/`pandas` kullanılabilir; ses dosyası paylaşılırsa aynı özellikler
`smokeTestCore` benzeri bir Octave script'iyle hesaplanabilir.

## Yeni özellik / sınıflandırıcı eklerken

- Özellik `computeFrameFeatures`'a (çerçeve) ya da `classifySpeechSegments`'e (segment) eklenir;
  segment özeti tabloya sütun olarak çıkacaksa sütun sözleşmesini güncelle
  (bkz. review-and-extract skill).
- Eşikler `defaultConfig.m`'de; Octave uyumluluğunu koru.
- `makeSyntheticRecording`'e yeni durumu temsil eden bir parça ekle ve `smokeTestCore`'da kontrol et.
- Öğrenen modele geçiş: veri kaynağı `output/*/<kayit>_manifest.csv` + segment WAV'ları;
  kayıt bazında ayrılmış train/test (aynı uçuştan parçalar iki tarafa düşmesin).
