function [segs, F, floor_dB, state] = detectSegments(x, fs, cfg)
%DETECTSEGMENTS Bellekteki mono sinyalde segment tespiti (dosya okumadan).
%
%   [segs, F, floor_dB, state] = detectSegments(x, fs, cfg)
%
%   Adımlar: computeFrameFeatures -> estimateNoiseFloor -> classifyFrames
%            -> framesToSegments -> classifySpeechSegments
%   Testler ve analyzeRecording bu fonksiyonu kullanır.

if nargin < 3 || isempty(cfg)
    cfg = defaultConfig();
end
F = computeFrameFeatures(x, fs, cfg);
floor_dB = estimateNoiseFloor(F.level_dB, F.hop_s, cfg);
state = classifyFrames(F, floor_dB, cfg);
segs = framesToSegments(state, F.hop_s, cfg);
segs = classifySpeechSegments(segs, F, floor_dB, state, cfg);

dur = numel(x) / fs;
for k = 1:numel(segs)
    segs(k).end_s = min(segs(k).end_s, dur);
    segs(k).duration_s = segs(k).end_s - segs(k).start_s;
end
end
