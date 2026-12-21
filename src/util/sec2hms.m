function out = sec2hms(s, style)
%SEC2HMS Saniyeyi saat:dakika:saniye metnine çevirir.
%
%   txt = sec2hms(75.5)              % '00:01:15.500'
%   txt = sec2hms(75.5, 'compact')   % '000115'   (dosya adları için)
%   c   = sec2hms([1 2 3])           % hücre dizisi
%
%   Bkz. hms2sec

if nargin < 2
    style = 'full';
end
s = double(s);
out = cell(size(s));
for k = 1:numel(s)
    v = max(0, s(k));
    h = floor(v / 3600);
    m = floor((v - 3600 * h) / 60);
    sec = v - 3600 * h - 60 * m;
    if strcmp(style, 'compact')
        out{k} = sprintf('%02d%02d%02d', h, m, floor(sec));
    else
        % Yuvarlamada 60.000 çıkmasın diye milisaniyeye kırp.
        ms = floor(sec * 1000 + 1e-6);
        out{k} = sprintf('%02d:%02d:%02d.%03d', h, m, floor(ms / 1000), mod(ms, 1000));
    end
end
if numel(s) == 1
    out = out{1};
end
end
