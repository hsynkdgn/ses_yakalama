function F = computeFrameFeatures(x, fs, cfg)
%COMPUTEFRAMEFEATURES Çerçeve başına seviye ve spektral özellikler.
%
%   F = computeFrameFeatures(x, fs, cfg)
%
%   x  : mono analiz sinyali (sütun)
%   F alanları (hepsi nFrames x 1):
%     t          çerçeve merkez zamanı (s)
%     level_dB   RMS seviyesi (dBFS)
%     low_dB     cfg.bands.low_hz bandı enerjisi (dB, göreli)
%     voice_dB   cfg.bands.voice_hz bandı enerjisi
%     high_dB    cfg.bands.high_hz bandı enerjisi
%     flatness   spektral düzlük (0 = tonal/konuşma, 1 = beyaz gürültü)
%     rolloff_hz enerjinin cfg.bands.rolloffPercent'inin altında kaldığı frekans
%     flux       ardışık çerçeveler arası log-spektrum değişimi
%   Ayrıca skaler alanlar: fs, hop_s, frameLength_s, nFrames
%
%   Yalnızca temel MATLAB fonksiyonları kullanılır (Octave uyumlu).

x = double(x(:));
N = round(cfg.analysis.frameLength_s * fs);
H = round(cfg.analysis.hop_s * fs);
if numel(x) < N
    x = [x; zeros(N - numel(x), 1)];
end
nF = floor((numel(x) - N) / H) + 1;
nfft = 2 ^ nextpow2(N);
win = 0.5 - 0.5 * cos(2 * pi * (0:N - 1)' / N);   % periyodik Hann
winPow = sum(win .^ 2);
f = (0:nfft / 2)' * fs / nfft;

nyq = fs / 2;
mLow   = bandMask(f, cfg.bands.low_hz, nyq);
mVoice = bandMask(f, cfg.bands.voice_hz, nyq);
mHigh  = bandMask(f, cfg.bands.high_hz, nyq);
mFlat  = bandMask(f, cfg.bands.flatness_hz, nyq);
mRoll  = bandMask(f, [50 nyq], nyq);
fRoll = f(mRoll);

F.level_dB = zeros(nF, 1);
F.low_dB = zeros(nF, 1);
F.voice_dB = zeros(nF, 1);
F.high_dB = zeros(nF, 1);
F.flatness = zeros(nF, 1);
F.rolloff_hz = zeros(nF, 1);
F.flux = zeros(nF, 1);

tiny = 1e-12;
chunk = cfg.analysis.framesPerChunk;
prevL = [];
for c0 = 1:chunk:nF
    idx = c0:min(nF, c0 + chunk - 1);
    I = (1:N)' + (idx - 1) * H;
    frames = x(I);
    if size(frames, 1) ~= N        % tek çerçevede x(I) satır dönebilir
        frames = reshape(frames, N, []);
    end
    F.level_dB(idx) = 10 * log10(mean(frames .^ 2, 1) + tiny);

    S = fft(frames .* win, nfft);
    P = abs(S(1:nfft / 2 + 1, :)) .^ 2 / winPow;

    F.low_dB(idx)   = 10 * log10(sum(P(mLow, :), 1) + tiny);
    F.voice_dB(idx) = 10 * log10(sum(P(mVoice, :), 1) + tiny);
    F.high_dB(idx)  = 10 * log10(sum(P(mHigh, :), 1) + tiny);

    Pf = P(mFlat, :) + tiny;
    F.flatness(idx) = exp(mean(log(Pf), 1)) ./ mean(Pf, 1);

    C = cumsum(P(mRoll, :), 1);
    above = C >= cfg.bands.rolloffPercent * C(end, :);
    [~, k] = max(above, [], 1);
    F.rolloff_hz(idx) = fRoll(k);

    L = log10(P + tiny);
    if isempty(prevL)
        Lprev = [L(:, 1), L(:, 1:end - 1)];
    else
        Lprev = [prevL, L(:, 1:end - 1)];
    end
    F.flux(idx) = mean(abs(L - Lprev), 1);
    prevL = L(:, end);
end

F.t = ((0:nF - 1)' * H + N / 2) / fs;
F.fs = fs;
F.hop_s = H / fs;
F.frameLength_s = N / fs;
F.nFrames = nF;
end

function m = bandMask(f, band, nyq)
lo = band(1);
hi = min(band(2), nyq);
m = f >= lo & f <= hi;
if ~any(m)
    [~, k] = min(abs(f - lo));
    m(k) = true;
end
end
