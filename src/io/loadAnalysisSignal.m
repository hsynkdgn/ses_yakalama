function [x, fsA, info] = loadAnalysisSignal(wavFile, cfg)
%LOADANALYSISSIGNAL Uzun WAV'ı bloklar halinde okuyup mono analiz kopyası üretir.
%
%   [x, fsA, info] = loadAnalysisSignal('kayit.wav', defaultConfig())
%
%   - Kanallar ortalanır, cfg.analysis.fs hızına (varsayılan 16 kHz) indirilir.
%   - Saatlik dosyalar belleği doldurmasın diye cfg.analysis.blockLength_s
%     uzunluğunda bloklarla okunur; blok sınırında resample kenar etkisi
%     olmasın diye her blok kenar payıyla okunup kırpılır.
%   - Sonuç single (1 saat @16 kHz ~ 230 MB).
%   Bu kopya yalnızca tespit içindir; kesim her zaman orijinal dosyadan yapılır.

if nargin < 2 || isempty(cfg)
    cfg = defaultConfig();
end
info = audioinfo(wavFile);
fsIn = info.SampleRate;
nTot = info.TotalSamples;
fsA = cfg.analysis.fs;
if fsIn < fsA
    fsA = fsIn;
end
[p, q] = rat(fsA / fsIn);

blk = max(q, q * round(cfg.analysis.blockLength_s * fsIn / q));
margin = q * ceil(0.05 * fsIn / q);
nBlocks = ceil(nTot / blk);
parts = cell(nBlocks, 1);
for b = 1:nBlocks
    s = (b - 1) * blk + 1;
    e = min(nTot, s + blk - 1);
    s0 = max(1, s - margin);
    e0 = min(nTot, e + margin);
    y = audioread(wavFile, [s0 e0]);
    y = mean(double(y), 2);
    if p ~= q
        y = resample(y, p, q);
    end
    front = (s - s0) * p / q;
    nKeep = ceil((e - s + 1) * p / q);
    y = y(front + 1 : min(numel(y), front + nKeep));
    parts{b} = single(y);
end
x = vertcat(parts{:});
end
