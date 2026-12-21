function segs = framesToSegments(state, hop_s, cfg)
%FRAMESTOSEGMENTS Çerçeve durum dizisini zaman segmentlerine çevirir.
%
%   segs = framesToSegments(state, F.hop_s, cfg)
%
%   Ardışık aynı durumlar tek segment olur. Minimum süreden kısa segmentler
%   (cfg.segments.minSilence_s / minNoise_s / minSpeech_s) daha uzun
%   komşularına katılır; böylece cümle arası kısa duraklamalar konuşmanın
%   içinde kalır, tek tıklar konuşma sayılmaz.
%
%   segs: struct dizisi, alanlar startFrame, endFrame, state, start_s, end_s

state = state(:);
n = numel(state);
if n == 0
    segs = struct('startFrame', {}, 'endFrame', {}, 'state', {}, 'start_s', {}, 'end_s', {});
    return
end
minDur = [cfg.segments.minSilence_s, cfg.segments.minNoise_s, cfg.segments.minSpeech_s];

[st, en, lab] = runs(state);
while numel(st) > 1
    dur = (en - st + 1) * hop_s;
    short = dur < minDur(lab + 1)';
    if ~any(short)
        break
    end
    % Komşularından kısa (yerel minimum) olan kısa segmentleri seç,
    % yan yana iki seçim olmasın.
    dl = [Inf; dur(1:end - 1)];
    dr = [dur(2:end); Inf];
    pick = short & dur <= dl & dur <= dr;
    pick = pick & ~[false; pick(1:end - 1)];
    if ~any(pick)
        pick = short & ~[false; short(1:end - 1)];
    end
    for k = find(pick)'
        if k == 1
            nb = 2;
        elseif k == numel(st)
            nb = k - 1;
        elseif dur(k - 1) >= dur(k + 1)
            nb = k - 1;
        else
            nb = k + 1;
        end
        lab(k) = lab(nb);
    end
    [st, en, lab] = collapse(st, en, lab);
end

nS = numel(st);
segs = struct('startFrame', cell(nS, 1), 'endFrame', [], 'state', [], 'start_s', [], 'end_s', []);
for k = 1:nS
    segs(k).startFrame = st(k);
    segs(k).endFrame = en(k);
    segs(k).state = lab(k);
    segs(k).start_s = (st(k) - 1) * hop_s;
    segs(k).end_s = en(k) * hop_s;
end
end

function [st, en, lab] = runs(v)
d = [true; diff(v) ~= 0];
st = find(d);
en = [st(2:end) - 1; numel(v)];
lab = v(st);
end

function [st, en, lab] = collapse(st, en, lab)
keep = [true; diff(lab) ~= 0];
last = [keep(2:end); true];
st = st(keep);
en = en(last);
lab = lab(keep);
end
