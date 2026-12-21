function [state, snr_dB] = classifyFrames(F, floor_dB, cfg)
%CLASSIFYFRAMES Her çerçeveye durum kodu verir ve durum dizisini yumuşatır.
%
%   [state, snr_dB] = classifyFrames(F, floor_dB, cfg)
%
%   state kodları:
%     0  silence    seviye < cfg.frames.silence_dBFS (kanal kapalı)
%     1  mic_noise  sessizlik değil, konuşma değil (açık mikrofon, kabin gürültüsü)
%     2  speech     SNR >= cfg.frames.speech_snr_dB ve düzlük <= speech_flatness_max
%   Pilot / telsiz ayrımı burada değil, segment düzeyinde
%   classifySpeechSegments'te yapılır.

snr_dB = F.level_dB - floor_dB(:);
state = ones(F.nFrames, 1);
isSpeech = snr_dB >= cfg.frames.speech_snr_dB & ...
           F.flatness <= cfg.frames.speech_flatness_max;
state(isSpeech) = 2;
state(F.level_dB < cfg.frames.silence_dBFS) = 0;

% Medyan filtresi: tek çerçevelik sıçramaları temizler.
m = cfg.smooth.median_frames;
if m > 1
    state = round(movmedian(state, m));
end

% Hangover: konuşmayı başlangıç öncesi/bitiş sonrası biraz uzat (yalnızca
% gürültü çerçevelerinin üstüne; sessizliğe taşmaz).
ha = round(cfg.smooth.hangoverAfter_s / F.hop_s);
hb = round(cfg.smooth.hangoverBefore_s / F.hop_s);
if ha > 0 || hb > 0
    grown = movmax(double(state == 2), [ha hb]) > 0;
    state(grown & state == 1) = 2;
end
end
