function cfg = defaultConfig()
%DEFAULTCONFIG Projedeki tüm parametre ve eşiklerin varsayılan değerleri.
%
%   cfg = defaultConfig()
%
%   Tüm fonksiyonlar 'Config' seçeneğiyle bir cfg alır. Eşikleri değiştirmek
%   için bu dosyayı düzenlemek yerine bir kopya üzerinde çalışın:
%
%       cfg = defaultConfig();
%       cfg.frames.speech_snr_dB = 8;
%       res = analyzeRecording('kayit.wav', 'Config', cfg);
%
%   Birimler alan adının sonunda yazar: _s saniye, _dB desibel, _dBFS tam
%   ölçeğe göre desibel, _hz hertz.

%% Giriş / çıkış
cfg.io.ffmpeg = 'ffmpeg';          % ffmpeg çalıştırılabilir dosyası (PATH'te değilse tam yol)
cfg.io.convertMethod = 'auto';     % 'auto' (önce audioread, olmazsa ffmpeg) | 'audioread' | 'ffmpeg'
cfg.io.mergeGoProChapters = true;  % GH01xxxx, GH02xxxx ... bölümlerini tek WAV'a birleştir
cfg.io.wavDir = '';                % boşsa <proje>/data/wav
cfg.io.bitsPerSample = 24;         % dönüştürülen WAV bit derinliği (16 | 24 | 32)

%% Analiz kopyası (yalnızca tespit için; kesim her zaman orijinal dosyadan)
cfg.analysis.fs = 16000;           % analiz örnekleme hızı
cfg.analysis.frameLength_s = 0.030;% çerçeve uzunluğu
cfg.analysis.hop_s = 0.010;        % çerçeve adımı (zaman çözünürlüğü)
cfg.analysis.blockLength_s = 60;   % uzun dosyalar bu uzunlukta bloklarla okunur
cfg.analysis.framesPerChunk = 4000;% FFT bellek sınırı için iç parça boyu

%% Frekans bantları
cfg.bands.low_hz   = [50 300];     % motor / gövde uğultusu
cfg.bands.voice_hz = [300 3000];   % telsizin taşıdığı ses bandı
cfg.bands.high_hz  = [4000 7000];  % telsizde olmayan, pilot mikrofonunda olan bant (sürtünmeli sesler)
cfg.bands.flatness_hz = [300 7000];% spektral düzlük bu bantta hesaplanır
cfg.bands.rolloffPercent = 0.85;   % rolloff: enerjinin %85'inin altında kaldığı frekans

%% Gürültü tabanı (kabin/mikrofon gürültüsü seviyesi)
cfg.noise.window_s = 30;           % kayan pencere
cfg.noise.update_s = 1;            % taban her bu kadar saniyede yeniden hesaplanır
cfg.noise.percentile = 10;         % penceredeki sessiz olmayan çerçevelerin bu yüzdeliği taban kabul edilir
cfg.noise.minFrames = 50;          % pencerede en az bu kadar geçerli çerçeve olmalı

%% Çerçeve sınıflandırma
cfg.frames.silence_dBFS = -60;     % bunun altı: kanal kapalı / sessizlik
cfg.frames.speech_snr_dB = 6;      % gürültü tabanının bu kadar üstü: konuşma adayı
cfg.frames.speech_flatness_max = 0.6; % konuşma çerçevesinde spektral düzlük bunun altında olmalı (1 = kapalı)

%% Yumuşatma
cfg.smooth.median_frames = 5;      % durum dizisine medyan filtresi (tek sayı)
cfg.smooth.hangoverBefore_s = 0.05;% konuşmayı başlangıçtan önce bu kadar uzat
cfg.smooth.hangoverAfter_s = 0.20; % konuşmayı bitişten sonra bu kadar uzat

%% Segmentler
cfg.segments.minSilence_s = 0.5;   % daha kısa sessizlik komşusuna katılır
cfg.segments.minNoise_s = 0.8;     % daha kısa gürültü (ör. cümle arası duraklama) komşusuna katılır
cfg.segments.minSpeech_s = 0.3;    % daha kısa konuşma (tık, çıtırtı) komşusuna katılır
cfg.segments.uncertainConfidence = 0.3; % güven bunun altındaysa etiket 'uncertain'
cfg.segments.context_s = 1.5;      % pilot/telsiz kararında segmentin öncesi/sonrasından bakılan süre
cfg.segments.minContextFrames = 20;% bağlamda en az bu kadar gürültü çerçevesi yoksa tüm kaydın gürültüsü kullanılır

%% Pilot / telsiz ayrımı (yalnızca konuşma segmentleri)
% Her ipucu (eşik - değer)/ölçek ile normalize edilir; pozitif = telsiz.
% Skor = ağırlıklı ortalama; skor > 0 ise radio_rx, değilse pilot_speech.
% Güven = min(1, |skor|).
cfg.radio.hfLift_dB_threshold = 3; % 4-7 kHz bandının p90'ı, çevredeki gürültüye göre bu kadar yükselmiyorsa telsiz
cfg.radio.hfLift_dB_scale = 3;
cfg.radio.hfRatio_dB_threshold = -20; % segment içi yüksek bant / ses bandı oranı (medyan)
cfg.radio.hfRatio_dB_scale = 6;
cfg.radio.rolloff_hz_threshold = 3200;
cfg.radio.rolloff_hz_scale = 800;
cfg.radio.weights = [1 0 0];       % [hfLift hfRatio rolloff] ağırlıkları; gerçek veriyle ayarlanacak

%% İnceleme tablosu
cfg.review.format = 'xlsx';        % 'xlsx' (önerilen) | 'csv'
cfg.review.outputDir = '';         % boşsa <proje>/output/<kayit>

%% Çıkarma (extract)
cfg.extract.labels = {'pilot_speech', 'pilot_mic_noise'}; % 'auto' modda çıkarılacak etiketler
cfg.extract.bitsPerSample = 24;
cfg.extract.fade_s = 0.010;        % kesim uçlarında tık olmasın diye yumuşak giriş/çıkış
% Etikete göre kenar payı: pozitif = genişlet, negatif = daralt.
% Gürültü segmentleri konuşma başlangıcını içermesin diye daraltılır.
cfg.extract.padding_s = struct( ...
    'pilot_speech',    0.20, ...
    'radio_rx',        0.20, ...
    'pilot_mic_noise', -0.20, ...
    'silence',         -0.10, ...
    'uncertain',       0.20, ...
    'default',         0.00);

%% Etiketler
cfg.labels.all = {'pilot_speech', 'pilot_mic_noise', 'radio_rx', 'silence', 'uncertain'};
end
