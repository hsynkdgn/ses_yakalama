---
name: matlab-conventions
description: Bu projede MATLAB kodu yazarken ya da değiştirirken kullan. Fonksiyon şablonu, cfg/seçenek kullanımı, isimlendirme, Türkçe yorum kuralı, Octave uyumluluğu ve test zorunluluğu.
---

# MATLAB kod kuralları (ses_yakalama)

## Fonksiyon şablonu

```matlab
function out = doSomething(inputFile, varargin)
%DOSOMETHING Tek satırlık Türkçe özet.
%
%   out = doSomething('kayit.wav')
%   out = doSomething(file, 'Config', cfg, 'Overwrite', true)
%
%   Ne yaptığını, girdileri ve çıktıları Türkçe anlat.
%
%   Seçenekler:
%     'Config'     cfg struct (varsayılan defaultConfig())
%     'Overwrite'  true | false (varsayılan false)

defaults = struct('Config', [], 'Overwrite', false);
opts = parseOptions(defaults, varargin{:});
cfg = opts.Config;
if isempty(cfg)
    cfg = defaultConfig();
end
...
end
```

- Kullanıcıya açık fonksiyonlar isim-değer seçeneklerini `parseOptions` ile alır
  (MATLAB ve Octave'da aynı çalışır). `arguments` bloğu kullanma: Octave desteklemez.
- Çekirdek fonksiyonlar (`computeFrameFeatures`, `classifyFrames` ...) doğrudan
  `cfg` alır, seçenek ayrıştırmaz.
- Help metni Türkçe, örnek çağrı içerir. `help fonksiyon` kullanıcıya yeterli olmalı.

## İsimlendirme

- Fonksiyon ve değişken: `lowerCamelCase`, İngilizce (`analyzeRecording`, `floor_dB`).
- Birim son eki zorunlu: `_s`, `_dB`, `_dBFS`, `_hz` (`start_s`, `hf_lift_dB`).
- Etiket ve tablo sütunları: `snake_case`, İngilizce (`pilot_speech`, `start_override_s`).
- Dosya adı = fonksiyon adı, bir dosyada bir kullanıcı fonksiyonu (+ yerel yardımcılar).

## Parametreler

- Her eşik/sabit `config/defaultConfig.m` içinde, Türkçe açıklama ve birimle.
- Yeni alan eklerken grubunu koru: `cfg.io`, `cfg.analysis`, `cfg.bands`, `cfg.noise`,
  `cfg.frames`, `cfg.smooth`, `cfg.segments`, `cfg.radio`, `cfg.review`, `cfg.extract`, `cfg.labels`.

## Octave uyumluluğu (çekirdek)

`src/analysis`, `src/util`, `src/io` (convertVideoToWav'ın audioread yolu hariç)
ve `extractSegmentAudio` Octave'da çalışmalı, çünkü bulut ortamında yalnızca Octave var.
Bu dosyalarda kullanma:

- `table`, `string`, `"çift tırnak"`, `contains`/`startsWith` (Octave 7 öncesi), `arguments`
- toolbox'a özel fonksiyonlar (`prctile`, `buffer`, `detectSpeech`, `medfilt1`).
  Yerine: `localPercentile`, indeksle çerçeveleme, `movmedian`/`movmax`.
- `round(x, n)` (Octave'da basamak argümanı yok).

`resample` her iki tarafta da var (MATLAB: Signal Processing Toolbox, Octave: signal paketi).

## Bellek

Saatlik dosyalarda orijinal hızda tüm sinyali belleğe alma. `audioread(file, [s e])`
ile blok blok oku (`loadAnalysisSignal` örneği). Çerçeve matrislerini
`cfg.analysis.framesPerChunk` parçalarla kur.

## Kullanıcıya mesajlar

`fprintf` ile Türkçe, kısa: ne yapıldı, dosya nerede, sonraki adım ne.
Hata mesajı nasıl düzeltileceğini söyler (ör. ffmpeg bulunamadı -> nereye yol yazılır).

## Test zorunluluğu

1. Davranış değişikliği -> `tests/smokeTestCore.m` ya da `tests/testPipeline.m`'e kontrol ekle.
2. Çalıştır: `octave --no-gui --quiet --eval "addpath('tests'); smokeTestCore"`
3. MATLAB'a özel dosyalar için Octave ayrıştırıcısıyla sözdizimi kontrolü:
   `octave --no-gui --quiet --eval "__parse_file__('src/review/writeReviewTable.m')"`
4. Kullanıcıya MATLAB'da `runtests('tests')` çalıştırmasını söyle; Octave'da
   doğrulanamayan kısmı açıkça belirt.
