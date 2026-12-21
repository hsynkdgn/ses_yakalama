function s = hms2sec(v)
%HMS2SEC 'hh:mm:ss.sss', 'mm:ss' ya da sayıyı saniyeye çevirir.
%
%   hms2sec('00:01:15.5')   % 75.5
%   hms2sec('1:15')         % 75
%   hms2sec(12.3)           % 12.3
%   hms2sec('12,3')         % 12.3 (Türkçe ondalık virgül)
%
%   Boş ya da çözülemeyen girdi NaN döner. Bkz. sec2hms

if isnumeric(v) || islogical(v)
    s = double(v);
    return
end
if iscell(v)
    s = cellfun(@hms2sec, v);
    return
end
txt = strtrim(char(v));
if isempty(txt)
    s = NaN;
    return
end
txt = strrep(txt, ',', '.');
parts = strsplit(txt, ':');
vals = str2double(parts);
if any(isnan(vals))
    s = NaN;
    return
end
weights = 60 .^ (numel(vals) - 1:-1:0);
s = sum(vals .* weights);
end
