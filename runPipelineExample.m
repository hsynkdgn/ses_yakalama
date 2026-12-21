%% runPipelineExample  Uçtan uca örnek akış
% Bu script'i bölüm bölüm (Ctrl+Enter) çalıştırın. Her adımdan sonra
% sonucu kontrol edip bir sonrakine geçin.

%% 0) Kurulum (her MATLAB oturumunda bir kez)
setupProject
cfg = defaultConfig();
% Eşikleri değiştirmek isterseniz burada yapın, ör.:
% cfg.frames.speech_snr_dB = 8;

%% 1) Videoyu WAV'a çevir (girdi zaten WAV ise bu adım dosyayı aynen döndürür)
% GoPro bölümleri (GH01xxxx, GH02xxxx, ...) aynı klasördeyse otomatik birleştirilir.
inputFile = fullfile('data', 'raw', 'GH010123.MP4');   % <-- kendi dosyanız
wavFile = convertVideoToWav(inputFile, 'Config', cfg);

%% 2) Analiz et ve inceleme tablosunu üret
res = analyzeRecording(wavFile, 'Config', cfg);
% Komut penceresinde etiket başına özet görünür.
% Tablo: output/<kayit>/<kayit>_review.xlsx

%% 3) Şüpheli segmentleri dinle
% Önce güveni düşük olanlara ve 'uncertain' etiketlilere bakın.
% playSegment(res.reviewFile, 5)
% playSegment(res.reviewFile, 5, 'Padding', 1)

%% 4) Tabloyu Excel'de düzenle
% approve        : 1 / E = kes, 0 / H = kesme, boş = karar yok
% label_override : etiket yanlışsa doğrusu (pilot_speech, pilot_mic_noise, radio_rx, ...)
% start_override_s / end_override_s : sınırları düzeltmek için (saniye ya da hh:mm:ss.sss)
% Kaydedip Excel'i kapatın.
% winopen(res.reviewFile)   % Windows'ta tabloyu açar

%% 5) Onaylananları kes
manifest = extractSegments(res.reviewFile, 'Config', cfg);
% Yalnızca belirli id'ler:   extractSegments(res.reviewFile, 'Ids', [3 5 7])
% Onaysızları da etiketine göre kes (approve = 0 hariç):
%                            extractSegments(res.reviewFile, 'Mode', 'auto')
