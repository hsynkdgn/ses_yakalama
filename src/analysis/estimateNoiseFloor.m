function floor_dB = estimateNoiseFloor(level_dB, hop_s, cfg)
%ESTIMATENOISEFLOOR Kayan pencerede gürültü tabanı (kabin/mikrofon gürültüsü).
%
%   floor_dB = estimateNoiseFloor(F.level_dB, F.hop_s, cfg)
%
%   Her cfg.noise.update_s saniyede, cfg.noise.window_s uzunluğundaki
%   pencerede sessizlik eşiğinin üstündeki çerçevelerin
%   cfg.noise.percentile yüzdeliği taban kabul edilir. Arası doğrusal
%   aradeğerlenir. Sessizlik çerçeveleri (kanal kapalı) hesaba katılmaz;
%   böylece interkom kapalıyken taban aşağı çekilmez.

level_dB = level_dB(:);
nF = numel(level_dB);
win = max(1, round(cfg.noise.window_s / hop_s));
step = max(1, round(cfg.noise.update_s / hop_s));
valid = level_dB > cfg.frames.silence_dBFS;

centers = (1:step:nF)';
vals = nan(size(centers));
half = floor(win / 2);
for k = 1:numel(centers)
    i0 = max(1, centers(k) - half);
    i1 = min(nF, centers(k) + half);
    v = level_dB(i0:i1);
    v = v(valid(i0:i1));
    if numel(v) >= cfg.noise.minFrames
        vals(k) = localPercentile(v, cfg.noise.percentile);
    end
end

ok = ~isnan(vals);
if ~any(ok)
    if any(valid)
        g = localPercentile(level_dB(valid), cfg.noise.percentile);
    else
        g = cfg.frames.silence_dBFS;
    end
    floor_dB = repmat(g, nF, 1);
    return
end
c = centers(ok);
v = vals(ok);
if numel(c) == 1
    floor_dB = repmat(v, nF, 1);
    return
end
floor_dB = interp1(c, v, (1:nF)', 'linear');
floor_dB(1:c(1) - 1) = v(1);
floor_dB(c(end) + 1:end) = v(end);
end
