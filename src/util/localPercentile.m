function q = localPercentile(v, p)
%LOCALPERCENTILE Toolbox gerektirmeyen basit yüzdelik (en yakın sıra).
%
%   q = localPercentile(v, 10)
%
%   NaN değerler atılır. Boş girdi NaN döner.
v = v(:);
v = v(~isnan(v));
n = numel(v);
if n == 0
    q = NaN;
    return
end
v = sort(v);
idx = min(n, max(1, round(p / 100 * (n - 1)) + 1));
q = v(idx);
end
