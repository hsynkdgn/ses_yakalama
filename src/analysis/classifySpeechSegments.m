function segs = classifySpeechSegments(segs, F, floor_dB, state, cfg)
%CLASSIFYSPEECHSEGMENTS Segmentlere etiket, güven skoru ve özet özellikler ekler.
%
%   segs = classifySpeechSegments(segs, F, floor_dB, state, cfg)
%
%   Eklenen alanlar:
%     label, best_guess, confidence, level_dBFS, snr_dB, hf_ratio_dB,
%     hf_lift_dB, rolloff_hz
%
%   Durum -> etiket:
%     silence (0)   -> 'silence'
%     mic_noise (1) -> 'pilot_mic_noise'
%     speech (2)    -> 'pilot_speech' ya da 'radio_rx'
%
%   Pilot / telsiz ayrımı (kural tabanlı, v1):
%     Interkomdan gelen pilot sesi geniş bantlıdır; 4-7 kHz bandında
%     (s, ş, f, ç gibi seslerden) belirgin yükselme yapar. Telsizden gelen
%     yayın ise ~300-3000 Hz ile sınırlıdır; yüksek bant çevredeki kabin
%     gürültüsünün üstüne çıkmaz.
%       hf_lift_dB  = p90(segmentin yüksek bandı) - p90(çevredeki gürültünün yüksek bandı)
%       hf_ratio_dB = medyan(yüksek bant - ses bandı)   (segment içi)
%       rolloff_hz  = medyan rolloff
%     Her ipucu (eşik - değer)/ölçek ile normalize edilip cfg.radio.weights
%     ile ağırlıklı ortalaması alınır. Skor > 0 -> radio_rx.
%   Güven < cfg.segments.uncertainConfidence ise label = 'uncertain'
%   (best_guess alanı en olası etiketi tutar).

nF = F.nFrames;
ctx = round(cfg.segments.context_s / F.hop_s);
noiseFrames = find(state == 1);
if isempty(noiseFrames)
    globalNoiseHigh = localPercentile(F.high_dB, 10);
else
    globalNoiseHigh = localPercentile(F.high_dB(noiseFrames), 90);
end
w = cfg.radio.weights(:)';
if sum(w) <= 0
    w = [1 0 0];
end

for k = 1:numel(segs)
    idx = segs(k).startFrame:segs(k).endFrame;
    lvl = F.level_dB(idx);
    snr = lvl - floor_dB(idx);
    segs(k).level_dBFS = median(lvl);
    segs(k).snr_dB = median(snr);
    segs(k).hf_ratio_dB = median(F.high_dB(idx) - F.voice_dB(idx));
    segs(k).rolloff_hz = median(F.rolloff_hz(idx));
    segs(k).hf_lift_dB = NaN;

    switch segs(k).state
        case 0
            guess = 'silence';
            conf = clamp01((cfg.frames.silence_dBFS - segs(k).level_dBFS) / 10);
        case 1
            guess = 'pilot_mic_noise';
            conf = clamp01((cfg.frames.speech_snr_dB - segs(k).snr_dB) / cfg.frames.speech_snr_dB);
        otherwise
            before = max(1, segs(k).startFrame - ctx):segs(k).startFrame - 1;
            after = segs(k).endFrame + 1:min(nF, segs(k).endFrame + ctx);
            c = [before, after];
            c = c(state(c) == 1);
            if numel(c) >= cfg.segments.minContextFrames
                ctxHigh = localPercentile(F.high_dB(c), 90);
            else
                ctxHigh = globalNoiseHigh;
            end
            segs(k).hf_lift_dB = localPercentile(F.high_dB(idx), 90) - ctxHigh;

            cues = [ ...
                (cfg.radio.hfLift_dB_threshold - segs(k).hf_lift_dB) / cfg.radio.hfLift_dB_scale, ...
                (cfg.radio.hfRatio_dB_threshold - segs(k).hf_ratio_dB) / cfg.radio.hfRatio_dB_scale, ...
                (cfg.radio.rolloff_hz_threshold - segs(k).rolloff_hz) / cfg.radio.rolloff_hz_scale];
            score = sum(w .* cues) / sum(w);
            if score > 0
                guess = 'radio_rx';
            else
                guess = 'pilot_speech';
            end
            conf = clamp01(abs(score));
    end

    segs(k).best_guess = guess;
    segs(k).confidence = conf;
    if conf < cfg.segments.uncertainConfidence
        segs(k).label = 'uncertain';
    else
        segs(k).label = guess;
    end
end
end

function v = clamp01(v)
v = min(1, max(0, v));
end
