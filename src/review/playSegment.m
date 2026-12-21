function player = playSegment(source, id, varargin)
%PLAYSEGMENT İnceleme tablosundaki bir segmenti MATLAB'da dinletir.
%
%   playSegment('output/kayit/kayit_review.xlsx', 7)
%   playSegment(T, 7)                          % readReviewTable çıktısı
%   playSegment(res, 7)                        % analyzeRecording çıktısı
%   playSegment(file, 7, 'Padding', 1)         % 1 s öncesi/sonrasıyla
%   p = playSegment(file, 7); stop(p)          % arka planda çal, durdur
%
%   Çıkış argümanı istenmezse çalma bitene kadar bekler.
%   Override (start_override_s / end_override_s) doluysa o aralık çalınır.
%
%   Seçenekler:
%     'Padding'  segmentin iki yanına eklenecek süre (s), varsayılan 0.3

defaults = struct('Padding', 0.3);
opts = parseOptions(defaults, varargin{:});

[audioFile, t0, t1, label] = lookupSegment(source, id);
info = audioinfo(audioFile);
fs = info.SampleRate;
s0 = max(1, floor((t0 - opts.Padding) * fs) + 1);
s1 = min(info.TotalSamples, ceil((t1 + opts.Padding) * fs));
y = audioread(audioFile, [s0 s1]);
fprintf('Segment %d [%s]  %s - %s  (%.2f s, kenar payı %.2f s)\n', id, label, ...
    sec2hms(t0), sec2hms(t1), t1 - t0, opts.Padding);
p = audioplayer(y, fs);
if nargout == 0
    playblocking(p);
else
    play(p);
    player = p;
end
end

function [audioFile, t0, t1, label] = lookupSegment(source, id)
if ischar(source) || isstring(source)
    T = readReviewTable(char(source));
elseif istable(source)
    T = source;
    if ~ismember('final_start_s', T.Properties.VariableNames)
        T.final_start_s = T.start_s;
        T.final_end_s = T.end_s;
        T.final_label = T.label;
    end
elseif isstruct(source) && isfield(source, 'segments')
    k = find([source.segments.id] == id, 1);
    if isempty(k)
        error('playSegment:id', 'Segment bulunamadı: %d', id);
    end
    s = source.segments(k);
    audioFile = source.audioFile;
    t0 = s.start_s;
    t1 = s.end_s;
    label = s.label;
    return
else
    error('playSegment:source', 'Kaynak: tablo dosyası, table ya da analyzeRecording sonucu olmalı.');
end
k = find(T.id == id, 1);
if isempty(k)
    error('playSegment:id', 'Segment bulunamadı: %d', id);
end
audioFile = T.audio_file{k};
t0 = T.final_start_s(k);
t1 = T.final_end_s(k);
label = T.final_label{k};
end
