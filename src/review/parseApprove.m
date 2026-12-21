function a = parseApprove(v)
%PARSEAPPROVE Tablodaki approve değerlerini 1 / 0 / NaN'a çevirir.
%
%   a = parseApprove({'E'; 'h'; ''; 'evet'; 'x'; '0'})   % [1; 0; NaN; 1; 1; 0]
%   a = parseApprove([1; NaN; 0])
%
%   1   : 1, E, evet, Y, yes, x, true, onay, ok
%   0   : 0, H, hayır, N, no, false, -
%   NaN : boş (karar verilmedi)
%   Tanınmayan değer uyarı verir ve NaN sayılır.

if islogical(v)
    a = double(v);
    return
end
if isnumeric(v)
    a = double(v);
    a(~isnan(a) & a ~= 0) = 1;
    return
end
if ~iscell(v)
    v = cellstr(v);
end
a = nan(size(v));
for k = 1:numel(v)
    s = v{k};
    if isnumeric(s) || islogical(s)
        if ~isempty(s) && ~isnan(s)
            a(k) = double(s ~= 0);
        end
        continue
    end
    s = lower(strtrim(char(s)));
    if isempty(s)
        continue
    end
    c = s(1);
    if any(c == 'eyxt1o')
        a(k) = 1;
    elseif any(c == 'hnf0-')
        a(k) = 0;
    else
        warning('parseApprove:unknown', 'approve değeri anlaşılamadı: "%s" (satır %d)', s, k);
    end
end
end
